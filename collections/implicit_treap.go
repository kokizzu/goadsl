package collections

import "errors"

var ErrImplicitTreapCombine = errors.New("collections: implicit-treap combine function is required")

type implicitTreapNode[T any] struct {
	left     *implicitTreapNode[T]
	right    *implicitTreapNode[T]
	priority uint64
	value    T
	forward  T
	backward T
	size     int
	reversed bool
}

// ImplicitTreap is a randomized dynamic sequence with ordered monoid folds.
// Insert, Delete, At, Set, Reverse, and Fold take expected O(log n) time;
// construction takes expected O(n log n) time. The caller-supplied seed makes
// the treap shape reproducible. A non-adversarial priority stream is required
// for the expected bounds.
type ImplicitTreap[T any] struct {
	root     *implicitTreapNode[T]
	identity T
	combine  func(T, T) T
	state    uint64
}

// NewImplicitTreap copies values into a dynamic sequence. combine must be an
// associative operation and identity must be its left and right identity. The
// seed controls deterministic pseudo-random priorities.
func NewImplicitTreap[T any](values []T, identity T, combine func(T, T) T, seed uint64) (*ImplicitTreap[T], error) {
	if combine == nil {
		return nil, ErrImplicitTreapCombine
	}
	tree := &ImplicitTreap[T]{identity: identity, combine: combine, state: seed}
	if tree.state == 0 {
		tree.state = 0x9e3779b97f4a7c15
	}
	for _, value := range values {
		node := &implicitTreapNode[T]{
			priority: tree.nextPriority(),
			value:    value,
			forward:  value,
			backward: value,
			size:     1,
		}
		tree.root = tree.merge(tree.root, node)
	}
	return tree, nil
}

func (tree *ImplicitTreap[T]) nextPriority() uint64 {
	state := tree.state
	state ^= state << 13
	state ^= state >> 7
	state ^= state << 17
	tree.state = state
	return state
}

func implicitTreapSize[T any](node *implicitTreapNode[T]) int {
	if node == nil {
		return 0
	}
	return node.size
}

func (tree *ImplicitTreap[T]) aggregate(node *implicitTreapNode[T]) T {
	if node == nil {
		return tree.identity
	}
	return node.forward
}

func (tree *ImplicitTreap[T]) reverseNode(node *implicitTreapNode[T]) {
	if node == nil {
		return
	}
	node.left, node.right = node.right, node.left
	node.forward, node.backward = node.backward, node.forward
	node.reversed = !node.reversed
}

func (tree *ImplicitTreap[T]) push(node *implicitTreapNode[T]) {
	if node == nil || !node.reversed {
		return
	}
	tree.reverseNode(node.left)
	tree.reverseNode(node.right)
	node.reversed = false
}

func (tree *ImplicitTreap[T]) update(node *implicitTreapNode[T]) {
	if node == nil {
		return
	}
	node.size = 1 + implicitTreapSize(node.left) + implicitTreapSize(node.right)
	node.forward = tree.combine(tree.combine(tree.aggregate(node.left), node.value), tree.aggregate(node.right))
	leftBackward, rightBackward := tree.identity, tree.identity
	if node.left != nil {
		leftBackward = node.left.backward
	}
	if node.right != nil {
		rightBackward = node.right.backward
	}
	node.backward = tree.combine(tree.combine(rightBackward, node.value), leftBackward)
}

func (tree *ImplicitTreap[T]) split(root *implicitTreapNode[T], count int) (*implicitTreapNode[T], *implicitTreapNode[T]) {
	if root == nil {
		return nil, nil
	}
	tree.push(root)
	leftSize := implicitTreapSize(root.left)
	if count <= leftSize {
		left, right := tree.split(root.left, count)
		root.left = right
		tree.update(root)
		return left, root
	}
	left, right := tree.split(root.right, count-leftSize-1)
	root.right = left
	tree.update(root)
	return root, right
}

func (tree *ImplicitTreap[T]) merge(left, right *implicitTreapNode[T]) *implicitTreapNode[T] {
	if left == nil {
		return right
	}
	if right == nil {
		return left
	}
	if left.priority >= right.priority {
		tree.push(left)
		left.right = tree.merge(left.right, right)
		tree.update(left)
		return left
	}
	tree.push(right)
	right.left = tree.merge(left, right.left)
	tree.update(right)
	return right
}

// Len returns the number of sequence values.
func (tree *ImplicitTreap[T]) Len() int {
	if tree == nil {
		return 0
	}
	return implicitTreapSize(tree.root)
}

// Insert inserts value before index. Valid indices are in [0, Len()].
func (tree *ImplicitTreap[T]) Insert(index int, value T) bool {
	if tree == nil || tree.combine == nil || index < 0 || index > tree.Len() {
		return false
	}
	left, right := tree.split(tree.root, index)
	priority := tree.nextPriority()
	node := &implicitTreapNode[T]{priority: priority, value: value, forward: value, backward: value, size: 1}
	tree.root = tree.merge(tree.merge(left, node), right)
	return true
}

// Delete removes and returns the value at index.
func (tree *ImplicitTreap[T]) Delete(index int) (T, bool) {
	if tree == nil || index < 0 || index >= tree.Len() {
		var zero T
		return zero, false
	}
	left, rest := tree.split(tree.root, index)
	removed, right := tree.split(rest, 1)
	value := removed.value
	removed.left, removed.right = nil, nil
	tree.root = tree.merge(left, right)
	return value, true
}

// At returns the value at index and whether index is valid.
func (tree *ImplicitTreap[T]) At(index int) (T, bool) {
	if tree == nil || index < 0 || index >= tree.Len() {
		var zero T
		return zero, false
	}
	for node := tree.root; node != nil; {
		tree.push(node)
		leftSize := implicitTreapSize(node.left)
		if index < leftSize {
			node = node.left
		} else if index == leftSize {
			return node.value, true
		} else {
			index -= leftSize + 1
			node = node.right
		}
	}
	var zero T
	return zero, false
}

// Set replaces the value at index and returns false for an invalid index.
func (tree *ImplicitTreap[T]) Set(index int, value T) bool {
	if tree == nil || tree.combine == nil || index < 0 || index >= tree.Len() {
		return false
	}
	tree.setAt(tree.root, index, value)
	return true
}

func (tree *ImplicitTreap[T]) setAt(node *implicitTreapNode[T], index int, value T) {
	tree.push(node)
	leftSize := implicitTreapSize(node.left)
	if index < leftSize {
		tree.setAt(node.left, index, value)
	} else if index == leftSize {
		node.value = value
	} else {
		tree.setAt(node.right, index-leftSize-1, value)
	}
	tree.update(node)
}

// Reverse reverses the half-open range [start, end). Empty ranges are valid.
func (tree *ImplicitTreap[T]) Reverse(start, end int) bool {
	if tree == nil || start < 0 || start > end || end > tree.Len() {
		return false
	}
	if start == end {
		return true
	}
	left, rest := tree.split(tree.root, start)
	middle, right := tree.split(rest, end-start)
	tree.reverseNode(middle)
	tree.root = tree.merge(left, tree.merge(middle, right))
	return true
}

// Fold returns the ordered monoid fold over [start, end). An empty range
// returns the identity; invalid bounds return false.
func (tree *ImplicitTreap[T]) Fold(start, end int) (T, bool) {
	if tree == nil || tree.combine == nil || start < 0 || start > end || end > tree.Len() {
		var zero T
		return zero, false
	}
	if start == end {
		return tree.identity, true
	}
	left, rest := tree.split(tree.root, start)
	middle, right := tree.split(rest, end-start)
	value := middle.forward
	tree.root = tree.merge(left, tree.merge(middle, right))
	return value, true
}

// AllFold returns the ordered fold of the entire sequence, or identity when
// the sequence is empty.
func (tree *ImplicitTreap[T]) AllFold() T {
	if tree == nil || tree.root == nil {
		if tree == nil {
			var zero T
			return zero
		}
		return tree.identity
	}
	return tree.root.forward
}
