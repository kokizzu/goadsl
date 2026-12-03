package collections

import "errors"

var (
	ErrSegmentTreeOperation = errors.New("collections: segment-tree combine function is required")
	ErrSegmentTreeLength    = errors.New("collections: segment-tree length overflows its backing array")
)

// SegmentTree is a generic point-update range-fold tree over a monoid: combine
// must be associative and zero must be its identity. Unlike Fenwick, combine
// need not be commutative. Construct it with NewSegmentTree.
type SegmentTree[T any] struct {
	length  int
	size    int
	zero    T
	combine func(T, T) T
	values  []T
}

// NewSegmentTree copies values into a segment tree. combine must be an
// associative operation with zero as its left and right identity.
func NewSegmentTree[T any](values []T, zero T, combine func(T, T) T) (*SegmentTree[T], error) {
	if combine == nil {
		return nil, ErrSegmentTreeOperation
	}
	size, err := segmentTreeCapacity(len(values))
	if err != nil {
		return nil, err
	}

	data := make([]T, size*2)
	for i := range data {
		data[i] = zero
	}
	copy(data[size:], values)
	for i := size - 1; i > 0; i-- {
		data[i] = combine(data[i*2], data[i*2+1])
	}
	return &SegmentTree[T]{length: len(values), size: size, zero: zero, combine: combine, values: data}, nil
}

func segmentTreeCapacity(length int) (int, error) {
	maxInt := int(^uint(0) >> 1)
	size := 1
	for size < length {
		if size > maxInt/2 {
			return 0, ErrSegmentTreeLength
		}
		size *= 2
	}
	if size > maxInt/2 {
		return 0, ErrSegmentTreeLength
	}
	return size, nil
}

// Len returns the number of stored values.
func (tree *SegmentTree[T]) Len() int {
	if tree == nil {
		return 0
	}
	return tree.length
}

// Set replaces the value at index and returns false when index is invalid.
func (tree *SegmentTree[T]) Set(index int, value T) bool {
	if tree == nil || tree.combine == nil || index < 0 || index >= tree.length {
		return false
	}
	position := index + tree.size
	tree.values[position] = value
	for position >>= 1; position > 0; position >>= 1 {
		tree.values[position] = tree.combine(tree.values[position*2], tree.values[position*2+1])
	}
	return true
}

// Get returns the value at index and whether index is valid.
func (tree *SegmentTree[T]) Get(index int) (T, bool) {
	var zero T
	if tree == nil || index < 0 || index >= tree.length {
		return zero, false
	}
	return tree.values[index+tree.size], true
}

// Prod returns the ordered fold over [start, end). Empty ranges return the
// identity; invalid bounds return false.
func (tree *SegmentTree[T]) Prod(start, end int) (T, bool) {
	if tree == nil || tree.combine == nil || start < 0 || start > end || end > tree.length {
		var zero T
		return zero, false
	}
	leftValue, rightValue := tree.zero, tree.zero
	left, right := start+tree.size, end+tree.size
	for left < right {
		if left&1 != 0 {
			leftValue = tree.combine(leftValue, tree.values[left])
			left++
		}
		if right&1 != 0 {
			right--
			rightValue = tree.combine(tree.values[right], rightValue)
		}
		left >>= 1
		right >>= 1
	}
	return tree.combine(leftValue, rightValue), true
}

// AllProd returns the fold over the whole tree, or the identity for an empty
// tree.
func (tree *SegmentTree[T]) AllProd() T {
	if tree == nil || len(tree.values) < 2 {
		var zero T
		return zero
	}
	return tree.values[1]
}

// MaxRight returns the greatest end such that predicate(Prod(start, end)) is
// true. predicate must be pure, monotone over extending ranges, and true for
// the identity. It returns false for invalid input or a predicate that rejects
// the identity.
func (tree *SegmentTree[T]) MaxRight(start int, predicate func(T) bool) (int, bool) {
	if tree == nil || tree.combine == nil || predicate == nil || start < 0 || start > tree.length || !predicate(tree.zero) {
		return 0, false
	}
	if start == tree.length {
		return tree.length, true
	}
	position := start + tree.size
	aggregate := tree.zero
	for {
		for position&1 == 0 {
			position >>= 1
		}
		candidate := tree.combine(aggregate, tree.values[position])
		if !predicate(candidate) {
			for position < tree.size {
				position <<= 1
				candidate = tree.combine(aggregate, tree.values[position])
				if predicate(candidate) {
					aggregate = candidate
					position++
				}
			}
			return position - tree.size, true
		}
		aggregate = candidate
		position++
		if position&-position == position {
			break
		}
	}
	return tree.length, true
}

// MinLeft returns the least start such that predicate(Prod(start, end)) is
// true. predicate must be pure, monotone over extending ranges, and true for
// the identity. It returns false for invalid input or a predicate that rejects
// the identity.
func (tree *SegmentTree[T]) MinLeft(end int, predicate func(T) bool) (int, bool) {
	if tree == nil || tree.combine == nil || predicate == nil || end < 0 || end > tree.length || !predicate(tree.zero) {
		return 0, false
	}
	if end == 0 {
		return 0, true
	}
	position := end + tree.size
	aggregate := tree.zero
	for {
		position--
		for position > 1 && position&1 != 0 {
			position >>= 1
		}
		candidate := tree.combine(tree.values[position], aggregate)
		if !predicate(candidate) {
			for position < tree.size {
				position = position*2 + 1
				candidate = tree.combine(tree.values[position], aggregate)
				if predicate(candidate) {
					aggregate = candidate
					position--
				}
			}
			return position + 1 - tree.size, true
		}
		aggregate = candidate
		if position&-position == position {
			break
		}
	}
	return 0, true
}
