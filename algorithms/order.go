// Package algorithms contains generic, allocation-conscious algorithms.
package algorithms

// Less reports whether a is ordered before b. It must define a strict weak
// ordering; in particular, less(a, a) must be false.
type Less[T any] func(a, b T) bool

// Ordered is the set of built-in ordered scalar types, including named types.
type Ordered interface {
	~int | ~int8 | ~int16 | ~int32 | ~int64 |
		~uint | ~uint8 | ~uint16 | ~uint32 | ~uint64 | ~uintptr |
		~float32 | ~float64 | ~string
}

func orderedLess[T Ordered](a, b T) bool { return a < b }
