package collections

import "errors"

var ErrLazySegmentTreeOperations = errors.New("collections: lazy segment-tree operations are required")

// LazySegmentTree supports point replacement, range mappings, and ordered
// range folds. combine/zero define a monoid; mapping must preserve combine,
// and compose(new, old) must apply old first and new second. Construct it with
// NewLazySegmentTree.
type LazySegmentTree[S, F any] struct {
	length   int
	size     int
	zero     S
	identity F
	combine  func(S, S) S
	mapping  func(F, S) S
	compose  func(F, F) F
	values   []S
	lazy     []F
	pending  []bool
}

// NewLazySegmentTree copies values into a lazy segment tree. combine must be
// associative with zero as its identity. mapping must be a monoid endomorphism
// for each action, and compose(new, old) must represent new(old(value)).
func NewLazySegmentTree[S, F any](values []S, zero S, identity F, combine func(S, S) S, mapping func(F, S) S, compose func(F, F) F) (*LazySegmentTree[S, F], error) {
	if combine == nil || mapping == nil || compose == nil {
		return nil, ErrLazySegmentTreeOperations
	}
	size, err := segmentTreeCapacity(len(values))
	if err != nil {
		return nil, err
	}

	data := make([]S, size*2)
	for i := range data {
		data[i] = zero
	}
	copy(data[size:], values)
	lazy := make([]F, size)
	for i := range lazy {
		lazy[i] = identity
	}
	tree := &LazySegmentTree[S, F]{
		length:   len(values),
		size:     size,
		zero:     zero,
		identity: identity,
		combine:  combine,
		mapping:  mapping,
		compose:  compose,
		values:   data,
		lazy:     lazy,
		pending:  make([]bool, size),
	}
	for node := size - 1; node > 0; node-- {
		tree.values[node] = combine(tree.values[node*2], tree.values[node*2+1])
	}
	return tree, nil
}

// Len returns the number of stored values.
func (tree *LazySegmentTree[S, F]) Len() int {
	if tree == nil {
		return 0
	}
	return tree.length
}

// Set replaces the value at index and returns false when index is invalid.
func (tree *LazySegmentTree[S, F]) Set(index int, value S) bool {
	if tree == nil || tree.combine == nil || index < 0 || index >= tree.length {
		return false
	}
	tree.setAt(1, 0, tree.size, index, value)
	return true
}

func (tree *LazySegmentTree[S, F]) setAt(node, left, right, index int, value S) {
	if right-left == 1 {
		tree.values[node] = value
		return
	}
	tree.push(node)
	middle := left + (right-left)/2
	if index < middle {
		tree.setAt(node*2, left, middle, index, value)
	} else {
		tree.setAt(node*2+1, middle, right, index, value)
	}
	tree.values[node] = tree.combine(tree.values[node*2], tree.values[node*2+1])
}

// Get returns the current value at index and whether index is valid.
func (tree *LazySegmentTree[S, F]) Get(index int) (S, bool) {
	var zero S
	if tree == nil || index < 0 || index >= tree.length {
		return zero, false
	}
	return tree.getAt(1, 0, tree.size, index), true
}

func (tree *LazySegmentTree[S, F]) getAt(node, left, right, index int) S {
	if right-left == 1 {
		return tree.values[node]
	}
	tree.push(node)
	middle := left + (right-left)/2
	if index < middle {
		return tree.getAt(node*2, left, middle, index)
	}
	return tree.getAt(node*2+1, middle, right, index)
}

// Apply maps action over [start, end) and returns false for invalid bounds.
func (tree *LazySegmentTree[S, F]) Apply(start, end int, action F) bool {
	if tree == nil || tree.mapping == nil || start < 0 || start > end || end > tree.length {
		return false
	}
	if start == end {
		return true
	}
	tree.applyRange(1, 0, tree.size, start, end, action)
	return true
}

func (tree *LazySegmentTree[S, F]) applyRange(node, left, right, start, end int, action F) {
	if start <= left && right <= end {
		tree.applyNode(node, action)
		return
	}
	tree.push(node)
	middle := left + (right-left)/2
	if start < middle {
		tree.applyRange(node*2, left, middle, start, end, action)
	}
	if end > middle {
		tree.applyRange(node*2+1, middle, right, start, end, action)
	}
	tree.values[node] = tree.combine(tree.values[node*2], tree.values[node*2+1])
}

func (tree *LazySegmentTree[S, F]) applyNode(node int, action F) {
	tree.values[node] = tree.mapping(action, tree.values[node])
	if node < tree.size {
		if tree.pending[node] {
			tree.lazy[node] = tree.compose(action, tree.lazy[node])
		} else {
			tree.lazy[node] = action
			tree.pending[node] = true
		}
	}
}

func (tree *LazySegmentTree[S, F]) push(node int) {
	if node >= tree.size || !tree.pending[node] {
		return
	}
	action := tree.lazy[node]
	tree.applyNode(node*2, action)
	tree.applyNode(node*2+1, action)
	tree.lazy[node] = tree.identity
	tree.pending[node] = false
}

// Prod returns the ordered fold over [start, end). Empty ranges return the
// identity; invalid bounds return false.
func (tree *LazySegmentTree[S, F]) Prod(start, end int) (S, bool) {
	if tree == nil || tree.combine == nil || start < 0 || start > end || end > tree.length {
		var zero S
		return zero, false
	}
	if start == end {
		return tree.zero, true
	}
	return tree.prodRange(1, 0, tree.size, start, end), true
}

func (tree *LazySegmentTree[S, F]) prodRange(node, left, right, start, end int) S {
	if start <= left && right <= end {
		return tree.values[node]
	}
	tree.push(node)
	middle := left + (right-left)/2
	if end <= middle {
		return tree.prodRange(node*2, left, middle, start, end)
	}
	if start >= middle {
		return tree.prodRange(node*2+1, middle, right, start, end)
	}
	first := tree.prodRange(node*2, left, middle, start, end)
	second := tree.prodRange(node*2+1, middle, right, start, end)
	return tree.combine(first, second)
}

// AllProd returns the fold over the whole tree, or the identity for an empty
// tree.
func (tree *LazySegmentTree[S, F]) AllProd() S {
	if tree == nil || len(tree.values) < 2 {
		var zero S
		return zero
	}
	return tree.values[1]
}
