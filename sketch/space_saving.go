package sketch

import (
	"errors"
	"math"
	"slices"
)

const maxSpaceSavingCounters = 1 << 16

var (
	errInvalidSpaceSavingConfig = errors.New("Space-Saving capacity, hash, and equality functions must be valid")
)

// SpaceSavingEntry is a candidate with an estimated frequency and an
// uncertainty interval: Count-Error <= true frequency <= Count.
type SpaceSavingEntry[T any] struct {
	Value T
	Count uint64
	Error uint64
}

type spaceSavingCounter[T any] struct {
	Value        T
	Hash         uint64
	Count        uint64
	Error        uint64
	HeapPosition int
}

type spaceSavingSlot struct {
	Hash     uint64
	Index    int
	Distance int
	Used     bool
}

// SpaceSaving maintains at most capacity approximate top-frequency items.
// Hash and Equal must be stable and consistent: equal values must have equal
// hashes. Updates and queries take expected O(1) hash lookup plus O(log k)
// heap work, where k is capacity.
type SpaceSaving[T any] struct {
	counters []spaceSavingCounter[T]
	heap     []int
	index    []spaceSavingSlot
	capacity int
	active   int
	total    uint64
	hash     func(T) uint64
	equal    func(T, T) bool
}

type spaceSavingRanked[T any] struct {
	entry SpaceSavingEntry[T]
	index int
}

// NewSpaceSaving creates a summary with room for capacity candidate items.
// Hash and Equal must implement a consistent mapping for values in the stream.
func NewSpaceSaving[T any](capacity int, hash func(T) uint64, equal func(T, T) bool) (*SpaceSaving[T], error) {
	if capacity < 1 || capacity > maxSpaceSavingCounters || hash == nil || equal == nil {
		return nil, errInvalidSpaceSavingConfig
	}
	indexCapacity := 8
	for indexCapacity < capacity*2 {
		indexCapacity *= 2
	}
	return &SpaceSaving[T]{
		counters: make([]spaceSavingCounter[T], capacity),
		heap:     make([]int, 0, capacity),
		index:    make([]spaceSavingSlot, indexCapacity),
		capacity: capacity,
		hash:     hash,
		equal:    equal,
	}, nil
}

// Add inserts one item. It returns false for an uninitialized summary or when
// a counter or the stream total would overflow uint64.
func (sketch *SpaceSaving[T]) Add(value T) bool { return sketch.AddN(value, 1) }

// AddN inserts count copies of value. Existing candidates are incremented;
// when full, a new item replaces the minimum counter and records that minimum
// as its error bound.
func (sketch *SpaceSaving[T]) AddN(value T, count uint64) bool {
	if sketch == nil || sketch.capacity == 0 || sketch.hash == nil || sketch.equal == nil || len(sketch.index) == 0 {
		return false
	}
	if count == 0 {
		return true
	}
	if math.MaxUint64-sketch.total < count {
		return false
	}
	nextTotal := sketch.total + count
	hash := sketch.hash(value)
	if index := sketch.find(hash, value); index >= 0 {
		counter := &sketch.counters[index]
		if math.MaxUint64-counter.Count < count {
			return false
		}
		counter.Count += count
		sketch.siftDown(counter.HeapPosition)
		sketch.total = nextTotal
		return true
	}

	if sketch.active < sketch.capacity {
		index := sketch.active
		counter := spaceSavingCounter[T]{Value: value, Hash: hash, Count: count, HeapPosition: len(sketch.heap)}
		sketch.counters[index] = counter
		sketch.heap = append(sketch.heap, index)
		sketch.active++
		sketch.insert(hash, index)
		sketch.siftUp(counter.HeapPosition)
		sketch.total = nextTotal
		return true
	}

	index := sketch.heap[0]
	counter := &sketch.counters[index]
	minimum := counter.Count
	if math.MaxUint64-minimum < count {
		return false
	}
	sketch.delete(counter.Hash, counter.Value)
	counter.Value = value
	counter.Hash = hash
	counter.Count = minimum + count
	counter.Error = minimum
	sketch.insert(hash, index)
	sketch.siftDown(0)
	sketch.total = nextTotal
	return true
}

// Estimate returns the candidate's estimated frequency and error interval.
// The boolean is false when value is not currently among the candidates.
func (sketch *SpaceSaving[T]) Estimate(value T) (SpaceSavingEntry[T], bool) {
	if sketch == nil || sketch.capacity == 0 || sketch.hash == nil || sketch.equal == nil {
		return SpaceSavingEntry[T]{}, false
	}
	hash := sketch.hash(value)
	index := sketch.find(hash, value)
	if index < 0 {
		return SpaceSavingEntry[T]{}, false
	}
	counter := sketch.counters[index]
	return SpaceSavingEntry[T]{Value: counter.Value, Count: counter.Count, Error: counter.Error}, true
}

// Top returns up to limit candidates in descending estimated-frequency order.
// Ties are ordered by the candidate's stable counter slot.
func (sketch *SpaceSaving[T]) Top(limit int) []SpaceSavingEntry[T] {
	if sketch == nil || limit <= 0 || sketch.active == 0 {
		return nil
	}
	ranked := make([]spaceSavingRanked[T], 0, sketch.active)
	for index := 0; index < sketch.active; index++ {
		counter := sketch.counters[index]
		ranked = append(ranked, spaceSavingRanked[T]{
			entry: SpaceSavingEntry[T]{Value: counter.Value, Count: counter.Count, Error: counter.Error},
			index: index,
		})
	}
	slices.SortFunc(ranked, func(left, right spaceSavingRanked[T]) int {
		if left.entry.Count > right.entry.Count {
			return -1
		}
		if left.entry.Count < right.entry.Count {
			return 1
		}
		if left.index < right.index {
			return -1
		}
		if left.index > right.index {
			return 1
		}
		return 0
	})
	if limit > len(ranked) {
		limit = len(ranked)
	}
	top := make([]SpaceSavingEntry[T], limit)
	for index := range top {
		top[index] = ranked[index].entry
	}
	return top
}

// Clear discards candidates while retaining the configured capacity and
// reusable storage.
func (sketch *SpaceSaving[T]) Clear() {
	if sketch == nil {
		return
	}
	var zero spaceSavingCounter[T]
	for index := 0; index < sketch.active; index++ {
		sketch.counters[index] = zero
	}
	for index := range sketch.index {
		sketch.index[index] = spaceSavingSlot{}
	}
	sketch.heap = sketch.heap[:0]
	sketch.active = 0
	sketch.total = 0
}

func (sketch *SpaceSaving[T]) Capacity() int {
	if sketch == nil {
		return 0
	}
	return sketch.capacity
}

func (sketch *SpaceSaving[T]) CandidateCount() int {
	if sketch == nil {
		return 0
	}
	return sketch.active
}

func (sketch *SpaceSaving[T]) TotalCount() uint64 {
	if sketch == nil {
		return 0
	}
	return sketch.total
}

func (sketch *SpaceSaving[T]) find(hash uint64, value T) int {
	mask := len(sketch.index) - 1
	position := int(hash & uint64(mask))
	distance := 0
	for sketch.index[position].Used && sketch.index[position].Distance >= distance {
		slot := sketch.index[position]
		if slot.Hash == hash && sketch.equal(sketch.counters[slot.Index].Value, value) {
			return slot.Index
		}
		position = (position + 1) & mask
		distance++
	}
	return -1
}

func (sketch *SpaceSaving[T]) findSlot(hash uint64, value T) int {
	mask := len(sketch.index) - 1
	position := int(hash & uint64(mask))
	distance := 0
	for sketch.index[position].Used && sketch.index[position].Distance >= distance {
		slot := sketch.index[position]
		if slot.Hash == hash && sketch.equal(sketch.counters[slot.Index].Value, value) {
			return position
		}
		position = (position + 1) & mask
		distance++
	}
	return -1
}

func (sketch *SpaceSaving[T]) insert(hash uint64, index int) {
	mask := len(sketch.index) - 1
	position := int(hash & uint64(mask))
	candidate := spaceSavingSlot{Hash: hash, Index: index, Used: true}
	for {
		if !sketch.index[position].Used {
			sketch.index[position] = candidate
			return
		}
		if sketch.index[position].Distance < candidate.Distance {
			sketch.index[position], candidate = candidate, sketch.index[position]
		}
		position = (position + 1) & mask
		candidate.Distance++
	}
}

func (sketch *SpaceSaving[T]) delete(hash uint64, value T) {
	position := sketch.findSlot(hash, value)
	if position < 0 {
		return
	}
	mask := len(sketch.index) - 1
	next := (position + 1) & mask
	for sketch.index[next].Used && sketch.index[next].Distance > 0 {
		sketch.index[position] = sketch.index[next]
		sketch.index[position].Distance--
		position = next
		next = (next + 1) & mask
	}
	sketch.index[position] = spaceSavingSlot{}
}

func (sketch *SpaceSaving[T]) less(left, right int) bool {
	leftCount := sketch.counters[left].Count
	rightCount := sketch.counters[right].Count
	if leftCount != rightCount {
		return leftCount < rightCount
	}
	return left > right
}

func (sketch *SpaceSaving[T]) swapHeap(left, right int) {
	sketch.heap[left], sketch.heap[right] = sketch.heap[right], sketch.heap[left]
	sketch.counters[sketch.heap[left]].HeapPosition = left
	sketch.counters[sketch.heap[right]].HeapPosition = right
}

func (sketch *SpaceSaving[T]) siftUp(position int) {
	for position > 0 {
		parent := (position - 1) / 2
		if !sketch.less(sketch.heap[position], sketch.heap[parent]) {
			return
		}
		sketch.swapHeap(position, parent)
		position = parent
	}
}

func (sketch *SpaceSaving[T]) siftDown(position int) {
	for {
		left := position*2 + 1
		if left >= len(sketch.heap) {
			return
		}
		smallest := left
		right := left + 1
		if right < len(sketch.heap) && sketch.less(sketch.heap[right], sketch.heap[left]) {
			smallest = right
		}
		if !sketch.less(sketch.heap[smallest], sketch.heap[position]) {
			return
		}
		sketch.swapHeap(position, smallest)
		position = smallest
	}
}
