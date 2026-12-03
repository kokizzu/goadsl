package collections

import "errors"

var (
	ErrFenwickLength     = errors.New("collections: Fenwick length must be non-negative")
	ErrFenwickOperations = errors.New("collections: Fenwick combine and subtract functions are required")
)

// Fenwick is a generic point-delta, prefix-aggregate tree. Its combine
// operation must be associative and commutative with zero as its identity;
// subtract must recover a range aggregate from two prefixes. Construct it
// with NewFenwick so these operations and the identity are explicit.
type Fenwick[T any] struct {
	tree     []T
	zero     T
	combine  func(T, T) T
	subtract func(T, T) T
}

// NewFenwick creates a tree for length zero-based positions. combine is the
// aggregate operation, zero is its identity, and subtract computes the
// difference between two prefix aggregates.
func NewFenwick[T any](length int, zero T, combine, subtract func(T, T) T) (*Fenwick[T], error) {
	if length < 0 {
		return nil, ErrFenwickLength
	}
	if combine == nil || subtract == nil {
		return nil, ErrFenwickOperations
	}
	tree := make([]T, length+1)
	for i := range tree {
		tree[i] = zero
	}
	return &Fenwick[T]{tree: tree, zero: zero, combine: combine, subtract: subtract}, nil
}

// Len returns the number of addressable positions.
func (f *Fenwick[T]) Len() int {
	if f == nil {
		return 0
	}
	return len(f.tree) - 1
}

// Add adds delta at index and returns false for an invalid index.
func (f *Fenwick[T]) Add(index int, delta T) bool {
	if f == nil || f.combine == nil || index < 0 || index >= len(f.tree)-1 {
		return false
	}
	for i := index + 1; i < len(f.tree); i += i & -i {
		f.tree[i] = f.combine(f.tree[i], delta)
	}
	return true
}

// Prefix returns the aggregate over [0, end), or false when end is outside
// [0, Len()].
func (f *Fenwick[T]) Prefix(end int) (T, bool) {
	if f == nil || f.combine == nil || end < 0 || end >= len(f.tree) {
		var zero T
		return zero, false
	}
	result := f.zero
	for i := end; i > 0; i -= i & -i {
		result = f.combine(result, f.tree[i])
	}
	return result, true
}

// Range returns the aggregate over [start, end), or false for invalid bounds.
func (f *Fenwick[T]) Range(start, end int) (T, bool) {
	if f == nil || f.combine == nil || f.subtract == nil || start < 0 || start > end || end >= len(f.tree) {
		var zero T
		return zero, false
	}
	toEnd, _ := f.Prefix(end)
	toStart, _ := f.Prefix(start)
	return f.subtract(toEnd, toStart), true
}
