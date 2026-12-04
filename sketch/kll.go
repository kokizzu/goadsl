package sketch

import (
	"errors"
	"math"
	"slices"
)

const maxKLLCapacity = 1 << 20
const maxKLLLevels = 64

var (
	errInvalidKLLConfig = errors.New("KLL capacity and ordering function must be valid")
	errIncompatibleKLL  = errors.New("KLL capacities and ordering semantics must match")
	errKLLOverflow      = errors.New("KLL stream count overflow")
)

// KLL is a randomized, mergeable quantile sketch. Capacity controls the
// retained sample size; ordering must be a consistent strict weak ordering.
type KLL[T any] struct {
	levels   [][]T
	capacity int
	count    uint64
	seed     uint64
	rng      uint64
	less     func(T, T) bool
}

type kllWeightedValue[T any] struct {
	value  T
	weight uint64
}

// NewKLL creates a deterministic-seed KLL sketch. Use distinct seeds for
// independently collected streams before merging them.
func NewKLL[T any](capacity int, less func(T, T) bool, seed uint64) (*KLL[T], error) {
	if capacity < 2 || capacity > maxKLLCapacity || less == nil {
		return nil, errInvalidKLLConfig
	}
	if seed == 0 {
		seed = 0x6a09e667f3bcc909
	}
	return &KLL[T]{levels: [][]T{nil}, capacity: capacity, seed: seed, rng: seed, less: less}, nil
}

// Add inserts one stream item, returning false only for an uninitialized
// sketch or uint64 stream-count overflow.
func (sketch *KLL[T]) Add(value T) bool {
	if sketch == nil || sketch.capacity == 0 || sketch.less == nil || len(sketch.levels) == 0 || sketch.count == math.MaxUint64 {
		return false
	}
	sketch.levels[0] = append(sketch.levels[0], value)
	sketch.count++
	sketch.compact()
	return true
}

// Quantile returns an observed item at floor(q*(N-1)); q must lie in [0,1].
func (sketch *KLL[T]) Quantile(q float64) (T, bool) {
	var zero T
	if sketch == nil || sketch.count == 0 || math.IsNaN(q) || q < 0 || q > 1 {
		return zero, false
	}
	rank := uint64(q * float64(sketch.count-1))
	if rank >= sketch.count {
		rank = sketch.count - 1
	}
	return sketch.QuantileAt(rank)
}

// QuantileAt returns the item at an approximate zero-based rank. It is an
// observed item; the retained level weights determine which rank it represents.
func (sketch *KLL[T]) QuantileAt(rank uint64) (T, bool) {
	var zero T
	if sketch == nil || sketch.count == 0 || rank >= sketch.count || sketch.less == nil {
		return zero, false
	}
	values := make([]kllWeightedValue[T], 0, sketch.RetainedCount())
	for level, items := range sketch.levels {
		weight := uint64(1) << level
		for _, value := range items {
			values = append(values, kllWeightedValue[T]{value: value, weight: weight})
		}
	}
	slices.SortFunc(values, func(left, right kllWeightedValue[T]) int {
		if sketch.less(left.value, right.value) {
			return -1
		}
		if sketch.less(right.value, left.value) {
			return 1
		}
		return 0
	})
	var cumulative uint64
	for _, entry := range values {
		if rank-cumulative < entry.weight {
			return entry.value, true
		}
		cumulative += entry.weight
	}
	return zero, false
}

// Rank estimates the number of stream items less than or equal to value.
func (sketch *KLL[T]) Rank(value T) uint64 {
	if sketch == nil || sketch.count == 0 || sketch.less == nil {
		return 0
	}
	var rank uint64
	for level, items := range sketch.levels {
		weight := uint64(1) << level
		for _, item := range items {
			if !sketch.less(value, item) {
				rank += weight
			}
		}
	}
	return rank
}

// Merge combines sketches with the same capacity and ordering semantics.
// The receiver changes only after the combined hierarchy has been compacted.
func (sketch *KLL[T]) Merge(other *KLL[T]) error {
	if sketch == nil || other == nil || sketch.capacity == 0 || sketch.capacity != other.capacity || sketch.less == nil || other.less == nil {
		return errIncompatibleKLL
	}
	if math.MaxUint64-sketch.count < other.count {
		return errKLLOverflow
	}
	levelCount := max(len(sketch.levels), len(other.levels))
	if levelCount > maxKLLLevels {
		return errKLLOverflow
	}
	merged := &KLL[T]{
		levels:   make([][]T, levelCount),
		capacity: sketch.capacity,
		count:    sketch.count + other.count,
		seed:     sketch.seed,
		rng:      sketch.rng,
		less:     sketch.less,
	}
	for level := 0; level < levelCount; level++ {
		leftCount, rightCount := 0, 0
		if level < len(sketch.levels) {
			leftCount = len(sketch.levels[level])
		}
		if level < len(other.levels) {
			rightCount = len(other.levels[level])
		}
		merged.levels[level] = make([]T, 0, leftCount+rightCount)
		if level < len(sketch.levels) {
			merged.levels[level] = append(merged.levels[level], sketch.levels[level]...)
		}
		if level < len(other.levels) {
			merged.levels[level] = append(merged.levels[level], other.levels[level]...)
		}
	}
	merged.compact()
	sketch.levels = merged.levels
	sketch.count = merged.count
	sketch.rng = merged.rng
	return nil
}

// Clear discards items and restarts the sketch's deterministic random stream.
func (sketch *KLL[T]) Clear() {
	if sketch == nil {
		return
	}
	sketch.levels = [][]T{nil}
	sketch.count = 0
	sketch.rng = sketch.seed
}

func (sketch *KLL[T]) Capacity() int {
	if sketch == nil {
		return 0
	}
	return sketch.capacity
}

func (sketch *KLL[T]) TotalCount() uint64 {
	if sketch == nil {
		return 0
	}
	return sketch.count
}

func (sketch *KLL[T]) RetainedCount() int {
	if sketch == nil {
		return 0
	}
	count := 0
	for _, level := range sketch.levels {
		count += len(level)
	}
	return count
}

func (sketch *KLL[T]) compact() {
	for {
		compacted := false
		levelCount := len(sketch.levels)
		for level := 0; level < levelCount; level++ {
			if level+1 == maxKLLLevels {
				continue
			}
			if len(sketch.levels[level]) > kllLevelCapacity(sketch.capacity, level, levelCount) {
				sketch.compactLevel(level)
				compacted = true
				break
			}
		}
		if !compacted {
			return
		}
	}
}

func (sketch *KLL[T]) compactLevel(level int) {
	items := sketch.levels[level]
	slices.SortFunc(items, func(left, right T) int {
		if sketch.less(left, right) {
			return -1
		}
		if sketch.less(right, left) {
			return 1
		}
		return 0
	})
	start, end := 0, len(items)
	retained := make([]T, 0, 1)
	if len(items)&1 == 1 {
		if sketch.nextRandom()&1 == 0 {
			retained = append(retained, items[0])
			start++
		} else {
			retained = append(retained, items[end-1])
			end--
		}
	}
	parity := int(sketch.nextRandom() & 1)
	promoted := make([]T, 0, (end-start)/2)
	for index := start + parity; index < end; index += 2 {
		promoted = append(promoted, items[index])
	}
	sketch.levels[level] = retained
	if level+1 == len(sketch.levels) {
		sketch.levels = append(sketch.levels, nil)
	}
	sketch.levels[level+1] = append(sketch.levels[level+1], promoted...)
}

func kllLevelCapacity(capacity, level, levelCount int) int {
	distance := levelCount - level - 1
	levelCapacity := int(math.Ceil(float64(capacity)*math.Pow(2.0/3.0, float64(distance)))) + 1
	return max(levelCapacity, 2)
}

func (sketch *KLL[T]) nextRandom() uint64 {
	sketch.rng += 0x9e3779b97f4a7c15
	value := sketch.rng
	value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
	value = (value ^ (value >> 27)) * 0x94d049bb133111eb
	return value ^ (value >> 31)
}
