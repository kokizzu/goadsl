package sketch

import (
	"errors"
	"math"
	"slices"
)

const maxCountSketchCells = 1 << 24

var (
	errInvalidCountSketchConfig = errors.New("CountSketch width, odd depth, and hash function must be valid")
	errIncompatibleCountSketch  = errors.New("CountSketch dimensions and hash mapping must match")
	errCountSketchOverflow      = errors.New("CountSketch counter overflow")
)

// CountSketch estimates signed item frequencies from a turnstile stream. It
// uses separately salted bucket/sign mixes per row and returns the median estimate.
type CountSketch[T any] struct {
	counters []int64
	width    int
	depth    int
	hash     func(T) uint64
}

// NewCountSketch creates an explicitly sized sketch. Depth must be odd so
// Estimate returns an unambiguous median. Storage is capped at 2^24 counters.
func NewCountSketch[T any](width, depth int, hash func(T) uint64) (*CountSketch[T], error) {
	if width < 1 || depth < 1 || depth&1 == 0 || hash == nil || width > maxCountSketchCells/depth {
		return nil, errInvalidCountSketchConfig
	}
	return &CountSketch[T]{
		counters: make([]int64, width*depth),
		width:    width,
		depth:    depth,
		hash:     hash,
	}, nil
}

// Update applies a signed frequency change. It returns false without changing
// any row if the update would overflow a signed counter.
func (sketch *CountSketch[T]) Update(value T, delta int64) bool {
	if sketch == nil || sketch.width == 0 || sketch.depth == 0 || sketch.hash == nil {
		return false
	}
	if delta == 0 {
		return true
	}
	hash := sketch.hash(value)
	for row := 0; row < sketch.depth; row++ {
		index := row*sketch.width + countSketchBucket(hash, uint64(row), sketch.width)
		adjusted, ok := countSketchSignedDelta(delta, countSketchSign(hash, uint64(row)))
		if !ok {
			return false
		}
		if _, ok := countSketchCheckedAdd(sketch.counters[index], adjusted); !ok {
			return false
		}
	}
	for row := 0; row < sketch.depth; row++ {
		index := row*sketch.width + countSketchBucket(hash, uint64(row), sketch.width)
		adjusted, _ := countSketchSignedDelta(delta, countSketchSign(hash, uint64(row)))
		sketch.counters[index] += adjusted
	}
	return true
}

// Estimate returns the median of the signed row estimates.
func (sketch *CountSketch[T]) Estimate(value T) int64 {
	if sketch == nil || sketch.width == 0 || sketch.depth == 0 || sketch.hash == nil {
		return 0
	}
	hash := sketch.hash(value)
	estimates := make([]int64, sketch.depth)
	for row := 0; row < sketch.depth; row++ {
		index := row*sketch.width + countSketchBucket(hash, uint64(row), sketch.width)
		estimate := sketch.counters[index]
		if countSketchSign(hash, uint64(row)) < 0 {
			estimate = -estimate
		}
		estimates[row] = estimate
	}
	slices.Sort(estimates)
	return estimates[sketch.depth/2]
}

// Merge adds another compatible sketch and leaves the receiver unchanged if
// dimensions differ or any signed counter would overflow.
func (sketch *CountSketch[T]) Merge(other *CountSketch[T]) error {
	if sketch == nil || other == nil || sketch.width == 0 || sketch.width != other.width || sketch.depth != other.depth {
		return errIncompatibleCountSketch
	}
	for index, value := range other.counters {
		if _, ok := countSketchCheckedAdd(sketch.counters[index], value); !ok {
			return errCountSketchOverflow
		}
	}
	for index, value := range other.counters {
		sketch.counters[index] += value
	}
	return nil
}

// Clear resets all rows and keeps the dimensions and hash function.
func (sketch *CountSketch[T]) Clear() {
	if sketch != nil {
		clear(sketch.counters)
	}
}

func (sketch *CountSketch[T]) Width() int        { return sketch.width }
func (sketch *CountSketch[T]) Depth() int        { return sketch.depth }
func (sketch *CountSketch[T]) StorageBytes() int { return len(sketch.counters) * 8 }

func countSketchBucket(hash, row uint64, width int) int {
	seeded := hash ^ (row * 0x9e3779b97f4a7c15)
	return int(countSketchMix(seeded) % uint64(width))
}

func countSketchSign(hash, row uint64) int64 {
	seeded := hash ^ (row * 0xd6e8feb86659fd93) ^ 0xa0761d6478bd642f
	if countSketchMix(seeded)&1 == 0 {
		return 1
	}
	return -1
}

func countSketchMix(value uint64) uint64 {
	value ^= value >> 30
	value *= 0xbf58476d1ce4e5b9
	value ^= value >> 27
	value *= 0x94d049bb133111eb
	return value ^ (value >> 31)
}

func countSketchSignedDelta(delta, sign int64) (int64, bool) {
	if sign >= 0 {
		return delta, true
	}
	if delta == math.MinInt64 {
		return 0, false
	}
	return -delta, true
}

func countSketchCheckedAdd(current, delta int64) (int64, bool) {
	if delta > 0 && current > math.MaxInt64-delta {
		return 0, false
	}
	if delta < 0 && current < math.MinInt64-delta {
		return 0, false
	}
	next := current + delta
	if next == math.MinInt64 {
		return 0, false
	}
	return next, true
}
