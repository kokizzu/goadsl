package collections

import (
	"errors"
	"math/bits"
)

var (
	ErrDisjointSparseTableOperation = errors.New("collections: disjoint sparse table combine function is required")
	ErrDisjointSparseTableLength    = errors.New("collections: disjoint sparse table length overflows its backing table")
)

// DisjointSparseTable is an immutable static range-fold index. combine must
// be associative; unlike an overlapping sparse table, it need not be
// commutative or idempotent. Construction takes O(n log n) time and space,
// and non-empty queries take O(1) time.
type DisjointSparseTable[T any] struct {
	values   []T
	levels   [][]T
	identity T
	combine  func(T, T) T
}

// NewDisjointSparseTable copies values and builds an O(1) range-fold index.
// combine must be associative, and identity must be its identity element for
// empty-range queries.
func NewDisjointSparseTable[T any](values []T, identity T, combine func(T, T) T) (*DisjointSparseTable[T], error) {
	if combine == nil {
		return nil, ErrDisjointSparseTableOperation
	}
	length := len(values)
	levelCount := 0
	if length > 1 {
		levelCount = bits.Len(uint(length - 1))
	}
	maxInt := int(^uint(0) >> 1)
	if levelCount > 0 && length > maxInt/levelCount {
		return nil, ErrDisjointSparseTableLength
	}

	data := append([]T(nil), values...)
	levels := make([][]T, levelCount)
	for level := 0; level < levelCount; level++ {
		levels[level] = make([]T, length)
		half := 1 << level
		blockSize := half << 1
		for blockStart := 0; blockStart < length; blockStart += blockSize {
			middle := blockStart + half
			if middle > length {
				middle = length
			}
			end := blockStart + blockSize
			if end > length {
				end = length
			}
			if middle > blockStart {
				levels[level][middle-1] = data[middle-1]
				for index := middle - 2; index >= blockStart; index-- {
					levels[level][index] = combine(data[index], levels[level][index+1])
				}
			}
			if middle < end {
				levels[level][middle] = data[middle]
				for index := middle + 1; index < end; index++ {
					levels[level][index] = combine(levels[level][index-1], data[index])
				}
			}
		}
	}
	return &DisjointSparseTable[T]{values: data, levels: levels, identity: identity, combine: combine}, nil
}

// Len returns the number of indexed values.
func (table *DisjointSparseTable[T]) Len() int {
	if table == nil {
		return 0
	}
	return len(table.values)
}

// Query returns the ordered fold over [start, end). Empty ranges return the
// configured identity. Invalid bounds or a nil table return false.
func (table *DisjointSparseTable[T]) Query(start, end int) (T, bool) {
	var zero T
	if table == nil || table.combine == nil || start < 0 || start > end || end > len(table.values) {
		return zero, false
	}
	if start == end {
		return table.identity, true
	}
	if end-start == 1 {
		return table.values[start], true
	}
	level := bits.Len(uint(start^(end-1))) - 1
	return table.combine(table.levels[level][start], table.levels[level][end-1]), true
}
