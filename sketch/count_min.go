package sketch

import (
	"errors"
	"math"
)

const maxCountMinCells = 1 << 24

var (
	errInvalidCountMinConfig = errors.New("Count-Min Sketch epsilon, delta, and hash function must be valid")
	errIncompatibleCountMin  = errors.New("Count-Min Sketch dimensions and hash mapping must match")
	errCountMinOverflow      = errors.New("Count-Min Sketch counter overflow")
)

// CountMinSketch estimates nonnegative item frequencies. Queries never
// underestimate unless counters are not updated with the same hash mapping.
type CountMinSketch[T any] struct {
	counters []uint64
	width    int
	depth    int
	total    uint64
	epsilon  float64
	delta    float64
	hash     func(T) uint64
}

// NewCountMinSketch sizes the counter table using width=ceil(e/epsilon) and
// depth=ceil(ln(1/delta)). It caps storage at 2^24 uint64 counters.
func NewCountMinSketch[T any](epsilon, delta float64, hash func(T) uint64) (*CountMinSketch[T], error) {
	if !(epsilon > 0 && epsilon < 1) || !(delta > 0 && delta < 1) || hash == nil {
		return nil, errInvalidCountMinConfig
	}
	widthFloat := math.Ceil(math.E / epsilon)
	depthFloat := math.Ceil(math.Log(1 / delta))
	if math.IsInf(widthFloat, 0) || math.IsNaN(widthFloat) || widthFloat < 1 || widthFloat > maxCountMinCells {
		return nil, errInvalidCountMinConfig
	}
	if math.IsInf(depthFloat, 0) || math.IsNaN(depthFloat) || depthFloat < 1 || depthFloat > maxCountMinCells {
		return nil, errInvalidCountMinConfig
	}
	width := int(widthFloat)
	depth := int(depthFloat)
	if width > maxCountMinCells/depth {
		return nil, errInvalidCountMinConfig
	}
	return &CountMinSketch[T]{
		counters: make([]uint64, width*depth),
		width:    width,
		depth:    depth,
		epsilon:  epsilon,
		delta:    delta,
		hash:     hash,
	}, nil
}

// Add increments value's estimated frequency by one.
func (sketch *CountMinSketch[T]) Add(value T) bool { return sketch.AddN(value, 1) }

// AddN increments value by count. It returns false without changing any cell
// if the sketch is uninitialized or an update would overflow a counter.
func (sketch *CountMinSketch[T]) AddN(value T, count uint64) bool {
	if sketch == nil || sketch.width == 0 || sketch.depth == 0 || sketch.hash == nil {
		return false
	}
	if count == 0 {
		return true
	}
	if math.MaxUint64-sketch.total < count {
		return false
	}
	hash := sketch.hash(value)
	for row := 0; row < sketch.depth; row++ {
		index := countMinCell(hash, uint64(row), sketch.width) + row*sketch.width
		if math.MaxUint64-sketch.counters[index] < count {
			return false
		}
	}
	for row := 0; row < sketch.depth; row++ {
		index := countMinCell(hash, uint64(row), sketch.width) + row*sketch.width
		sketch.counters[index] += count
	}
	sketch.total += count
	return true
}

// Estimate returns the minimum counter across the item's rows.
func (sketch *CountMinSketch[T]) Estimate(value T) uint64 {
	if sketch == nil || sketch.width == 0 || sketch.depth == 0 || sketch.hash == nil {
		return 0
	}
	hash := sketch.hash(value)
	estimate := uint64(math.MaxUint64)
	for row := 0; row < sketch.depth; row++ {
		index := countMinCell(hash, uint64(row), sketch.width) + row*sketch.width
		if sketch.counters[index] < estimate {
			estimate = sketch.counters[index]
		}
	}
	return estimate
}

// Merge adds another compatible sketch, leaving the receiver unchanged on
// dimension mismatch or counter overflow.
func (sketch *CountMinSketch[T]) Merge(other *CountMinSketch[T]) error {
	if sketch == nil || other == nil || sketch.width == 0 || sketch.depth == 0 || sketch.width != other.width || sketch.depth != other.depth {
		return errIncompatibleCountMin
	}
	if math.MaxUint64-sketch.total < other.total {
		return errCountMinOverflow
	}
	for index, value := range other.counters {
		if math.MaxUint64-sketch.counters[index] < value {
			return errCountMinOverflow
		}
	}
	for index, value := range other.counters {
		sketch.counters[index] += value
	}
	sketch.total += other.total
	return nil
}

// Clear resets counters while retaining dimensions and hash function.
func (sketch *CountMinSketch[T]) Clear() {
	if sketch != nil {
		clear(sketch.counters)
		sketch.total = 0
	}
}

func (sketch *CountMinSketch[T]) Width() int       { return sketch.width }
func (sketch *CountMinSketch[T]) Depth() int       { return sketch.depth }
func (sketch *CountMinSketch[T]) Epsilon() float64 { return sketch.epsilon }
func (sketch *CountMinSketch[T]) Delta() float64   { return sketch.delta }
func (sketch *CountMinSketch[T]) TotalCount() uint64 {
	return sketch.total
}

// ErrorBound returns epsilon times the total inserted weight.
func (sketch *CountMinSketch[T]) ErrorBound() float64 {
	return sketch.epsilon * float64(sketch.total)
}

// StorageBytes excludes slice metadata.
func (sketch *CountMinSketch[T]) StorageBytes() int { return len(sketch.counters) * 8 }

func countMinCell(hash, row uint64, width int) int {
	seeded := hash ^ (row * 0x9e3779b97f4a7c15)
	return int(countMinMix(seeded) % uint64(width))
}

func countMinMix(value uint64) uint64 {
	value ^= value >> 30
	value *= 0xbf58476d1ce4e5b9
	value ^= value >> 27
	value *= 0x94d049bb133111eb
	return value ^ (value >> 31)
}
