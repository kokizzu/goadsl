package collections

import "errors"

var (
	ErrPersistentSegmentTreeCombine = errors.New("collections: persistent segment-tree combine function is required")
	ErrPersistentSegmentTreeLength  = errors.New("collections: persistent segment-tree length overflows its node index")
)

type persistentSegmentNode[T any] struct {
	left  int
	right int
	value T
}

// PersistentSegmentTreeVersion identifies an immutable root retained by a
// PersistentSegmentTree. Versions are local to their tree.
type PersistentSegmentTreeVersion int

// PersistentSegmentTree is a fully persistent point-update monoid tree. A
// Set from any existing version appends a new version and shares untouched
// nodes with its parent; prior versions remain queryable. Construct it with
// NewPersistentSegmentTree.
type PersistentSegmentTree[T any] struct {
	length   int
	identity T
	combine  func(T, T) T
	nodes    []persistentSegmentNode[T]
	roots    []int
}

// NewPersistentSegmentTree copies the input values into an immutable initial
// version. combine must be associative and identity must be its left and
// right identity. Construction uses O(n) nodes; each update uses O(log n)
// additional nodes, and each range query takes O(log n) time.
func NewPersistentSegmentTree[T any](values []T, identity T, combine func(T, T) T) (*PersistentSegmentTree[T], error) {
	if combine == nil {
		return nil, ErrPersistentSegmentTreeCombine
	}
	maxInt := int(^uint(0) >> 1)
	if len(values) > maxInt/2+1 {
		return nil, ErrPersistentSegmentTreeLength
	}
	tree := &PersistentSegmentTree[T]{length: len(values), identity: identity, combine: combine}
	root := -1
	if len(values) > 0 {
		tree.nodes = make([]persistentSegmentNode[T], 0, 2*len(values)-1)
		root = tree.build(values, 0, len(values))
	}
	tree.roots = []int{root}
	return tree, nil
}

func (tree *PersistentSegmentTree[T]) build(values []T, start, end int) int {
	if end-start == 1 {
		id := len(tree.nodes)
		tree.nodes = append(tree.nodes, persistentSegmentNode[T]{left: -1, right: -1, value: values[start]})
		return id
	}
	middle := start + (end-start)/2
	left := tree.build(values, start, middle)
	right := tree.build(values, middle, end)
	id := len(tree.nodes)
	tree.nodes = append(tree.nodes, persistentSegmentNode[T]{
		left:  left,
		right: right,
		value: tree.combine(tree.nodes[left].value, tree.nodes[right].value),
	})
	return id
}

// Len returns the number of values in every version.
func (tree *PersistentSegmentTree[T]) Len() int {
	if tree == nil {
		return 0
	}
	return tree.length
}

// VersionCount returns how many versions have been created, including the
// initial version at index zero.
func (tree *PersistentSegmentTree[T]) VersionCount() int {
	if tree == nil {
		return 0
	}
	return len(tree.roots)
}

// Set creates a new version with index replaced by value. It can branch from
// any existing version; invalid versions or indices do not change the tree.
func (tree *PersistentSegmentTree[T]) Set(version PersistentSegmentTreeVersion, index int, value T) (PersistentSegmentTreeVersion, bool) {
	if tree == nil || tree.combine == nil || int(version) < 0 || int(version) >= len(tree.roots) || index < 0 || index >= tree.length {
		return 0, false
	}
	root := tree.setNode(tree.roots[version], 0, tree.length, index, value)
	tree.roots = append(tree.roots, root)
	return PersistentSegmentTreeVersion(len(tree.roots) - 1), true
}

func (tree *PersistentSegmentTree[T]) setNode(nodeID, start, end, index int, value T) int {
	node := tree.nodes[nodeID]
	if end-start == 1 {
		node.value = value
		id := len(tree.nodes)
		tree.nodes = append(tree.nodes, node)
		return id
	}
	middle := start + (end-start)/2
	if index < middle {
		node.left = tree.setNode(node.left, start, middle, index, value)
	} else {
		node.right = tree.setNode(node.right, middle, end, index, value)
	}
	node.value = tree.combine(tree.nodes[node.left].value, tree.nodes[node.right].value)
	id := len(tree.nodes)
	tree.nodes = append(tree.nodes, node)
	return id
}

// Get returns the value at index in version. The boolean is false for an
// invalid version or index.
func (tree *PersistentSegmentTree[T]) Get(version PersistentSegmentTreeVersion, index int) (T, bool) {
	var zero T
	if tree == nil || int(version) < 0 || int(version) >= len(tree.roots) || index < 0 || index >= tree.length {
		return zero, false
	}
	return tree.prodNode(tree.roots[version], 0, tree.length, index, index+1), true
}

// Prod returns the ordered fold over [start, end) in version. Empty valid
// ranges return the identity; invalid bounds or versions return false.
func (tree *PersistentSegmentTree[T]) Prod(version PersistentSegmentTreeVersion, start, end int) (T, bool) {
	if tree == nil || tree.combine == nil || int(version) < 0 || int(version) >= len(tree.roots) || start < 0 || start > end || end > tree.length {
		var zero T
		return zero, false
	}
	if start == end {
		return tree.identity, true
	}
	return tree.prodNode(tree.roots[version], 0, tree.length, start, end), true
}

func (tree *PersistentSegmentTree[T]) prodNode(nodeID, start, end, queryStart, queryEnd int) T {
	if queryStart <= start && end <= queryEnd {
		return tree.nodes[nodeID].value
	}
	middle := start + (end-start)/2
	if queryEnd <= middle {
		return tree.prodNode(tree.nodes[nodeID].left, start, middle, queryStart, queryEnd)
	}
	if queryStart >= middle {
		return tree.prodNode(tree.nodes[nodeID].right, middle, end, queryStart, queryEnd)
	}
	left := tree.prodNode(tree.nodes[nodeID].left, start, middle, queryStart, middle)
	right := tree.prodNode(tree.nodes[nodeID].right, middle, end, middle, queryEnd)
	return tree.combine(left, right)
}
