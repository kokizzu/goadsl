package sketch

import (
	"errors"
	"math"
)

const maxMisraGriesCandidates = 1 << 20

var (
	errInvalidMisraGriesConfig = errors.New("Misra-Gries capacity and equality function must be valid")
	errIncompatibleMisraGries  = errors.New("Misra-Gries capacities and equality semantics must match")
	errMisraGriesOverflow      = errors.New("Misra-Gries stream count overflow")
)

// MisraGries stores at most Capacity candidates from an insertion-only stream.
// Estimates are lower bounds; the shared ErrorBound bounds each undercount.
type MisraGries[T any] struct {
	candidates []MisraGriesEntry[T]
	capacity   int
	total      uint64
	error      uint64
	equal      func(T, T) bool
}

// MisraGriesEntry is a candidate and its lower-bound frequency estimate.
type MisraGriesEntry[T any] struct {
	Value T
	Count uint64
}

// NewMisraGries creates a summary with room for capacity distinct candidates.
// Equal must define a consistent equivalence relation for values in the stream.
func NewMisraGries[T any](capacity int, equal func(T, T) bool) (*MisraGries[T], error) {
	if capacity < 1 || capacity > maxMisraGriesCandidates || equal == nil {
		return nil, errInvalidMisraGriesConfig
	}
	return &MisraGries[T]{
		candidates: make([]MisraGriesEntry[T], 0, capacity),
		capacity:   capacity,
		equal:      equal,
	}, nil
}

// Add inserts one item. It returns false for an uninitialized sketch or if the
// total stream weight would overflow uint64.
func (sketch *MisraGries[T]) Add(value T) bool { return sketch.AddN(value, 1) }

// AddN inserts count copies of value in O(capacity) time, including when a
// weighted update causes a counter-decrement round.
func (sketch *MisraGries[T]) AddN(value T, count uint64) bool {
	if sketch == nil || sketch.capacity == 0 || sketch.equal == nil {
		return false
	}
	if count == 0 {
		return true
	}
	if math.MaxUint64-sketch.total < count {
		return false
	}
	nextTotal := sketch.total + count
	if index := sketch.find(value); index >= 0 {
		sketch.candidates[index].Count += count
		sketch.total = nextTotal
		return true
	}
	if len(sketch.candidates) < sketch.capacity {
		sketch.candidates = append(sketch.candidates, MisraGriesEntry[T]{Value: value, Count: count})
		sketch.total = nextTotal
		return true
	}

	minimum := sketch.candidates[0].Count
	for _, candidate := range sketch.candidates[1:] {
		if candidate.Count < minimum {
			minimum = candidate.Count
		}
	}
	decrement := min(count, minimum)
	for index := range sketch.candidates {
		sketch.candidates[index].Count -= decrement
	}
	sketch.removeZeroCounters()
	sketch.error += decrement
	remaining := count - decrement
	if remaining > 0 {
		sketch.candidates = append(sketch.candidates, MisraGriesEntry[T]{Value: value, Count: remaining})
	}
	sketch.total = nextTotal
	return true
}

// Estimate returns a candidate's stored lower-bound count, or zero if absent.
func (sketch *MisraGries[T]) Estimate(value T) uint64 {
	if sketch == nil || sketch.equal == nil {
		return 0
	}
	if index := sketch.find(value); index >= 0 {
		return sketch.candidates[index].Count
	}
	return 0
}

// Merge combines compatible summaries. The equality functions must have the
// same semantics. The receiver changes only after the merged state is valid.
func (sketch *MisraGries[T]) Merge(other *MisraGries[T]) error {
	if sketch == nil || other == nil || sketch.capacity == 0 || sketch.capacity != other.capacity || sketch.equal == nil || other.equal == nil {
		return errIncompatibleMisraGries
	}
	if math.MaxUint64-sketch.total < other.total || math.MaxUint64-sketch.error < other.error {
		return errMisraGriesOverflow
	}

	combined := make([]MisraGriesEntry[T], len(sketch.candidates), len(sketch.candidates)+len(other.candidates))
	copy(combined, sketch.candidates)
	for _, candidate := range other.candidates {
		index := findMisraGriesEntry(combined, candidate.Value, sketch.equal)
		if index >= 0 {
			if math.MaxUint64-combined[index].Count < candidate.Count {
				return errMisraGriesOverflow
			}
			combined[index].Count += candidate.Count
		} else {
			combined = append(combined, candidate)
		}
	}

	errorBound := sketch.error + other.error
	for len(combined) > sketch.capacity {
		minimum := combined[0].Count
		for _, candidate := range combined[1:] {
			if candidate.Count < minimum {
				minimum = candidate.Count
			}
		}
		if math.MaxUint64-errorBound < minimum {
			return errMisraGriesOverflow
		}
		errorBound += minimum
		retained := combined[:0]
		for _, candidate := range combined {
			candidate.Count -= minimum
			if candidate.Count > 0 {
				retained = append(retained, candidate)
			}
		}
		combined = retained
	}

	sketch.candidates = combined
	sketch.total += other.total
	sketch.error = errorBound
	return nil
}

// Candidates returns a shallow copy so callers cannot mutate the summary's
// counters. Values of T are copied by assignment.
func (sketch *MisraGries[T]) Candidates() []MisraGriesEntry[T] {
	if sketch == nil {
		return nil
	}
	return append([]MisraGriesEntry[T](nil), sketch.candidates...)
}

// Clear drops candidates and resets the stream and error counts.
func (sketch *MisraGries[T]) Clear() {
	if sketch == nil {
		return
	}
	sketch.candidates = sketch.candidates[:0]
	sketch.total = 0
	sketch.error = 0
}

func (sketch *MisraGries[T]) Capacity() int {
	if sketch == nil {
		return 0
	}
	return sketch.capacity
}

func (sketch *MisraGries[T]) TotalCount() uint64 {
	if sketch == nil {
		return 0
	}
	return sketch.total
}

// ErrorBound is the maximum undercount of any item's true frequency.
func (sketch *MisraGries[T]) ErrorBound() uint64 {
	if sketch == nil {
		return 0
	}
	return sketch.error
}

func (sketch *MisraGries[T]) find(value T) int {
	return findMisraGriesEntry(sketch.candidates, value, sketch.equal)
}

func findMisraGriesEntry[T any](entries []MisraGriesEntry[T], value T, equal func(T, T) bool) int {
	for index := range entries {
		if equal(entries[index].Value, value) {
			return index
		}
	}
	return -1
}

func (sketch *MisraGries[T]) removeZeroCounters() {
	retained := sketch.candidates[:0]
	for _, candidate := range sketch.candidates {
		if candidate.Count > 0 {
			retained = append(retained, candidate)
		}
	}
	sketch.candidates = retained
}
