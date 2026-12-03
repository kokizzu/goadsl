package graph

import "errors"

var ErrLinkCutTreeCombine = errors.New("graph: link-cut tree combine function is required")

type linkCutNode[T any] struct {
	child    [2]int
	parent   int
	value    T
	forward  T
	reverse  T
	reversed bool
}

// LinkCutTree maintains a forest under dynamic link and cut operations. It
// also folds vertex values along an oriented path using an associative combine
// operation and identity. Splaying makes operations amortized O(log n).
type LinkCutTree[T any] struct {
	identity T
	combine  func(T, T) T
	nodes    []linkCutNode[T]
}

// NewLinkCutTree creates a forest with one isolated vertex per input value.
// combine must be associative and identity must be its left and right
// identity. Values are copied into the tree.
func NewLinkCutTree[T any](values []T, identity T, combine func(T, T) T) (*LinkCutTree[T], error) {
	if combine == nil {
		return nil, ErrLinkCutTreeCombine
	}
	tree := &LinkCutTree[T]{identity: identity, combine: combine, nodes: make([]linkCutNode[T], len(values))}
	for vertex, value := range values {
		tree.nodes[vertex] = linkCutNode[T]{
			child:   [2]int{-1, -1},
			parent:  -1,
			value:   value,
			forward: value,
			reverse: value,
		}
	}
	return tree, nil
}

// Len returns the number of vertices.
func (tree *LinkCutTree[T]) Len() int {
	if tree == nil {
		return 0
	}
	return len(tree.nodes)
}

func (tree *LinkCutTree[T]) valid(vertex int) bool {
	return tree != nil && vertex >= 0 && vertex < len(tree.nodes)
}

func (tree *LinkCutTree[T]) auxiliaryRoot(vertex int) bool {
	parent := tree.nodes[vertex].parent
	return parent < 0 || tree.nodes[parent].child[0] != vertex && tree.nodes[parent].child[1] != vertex
}

func (tree *LinkCutTree[T]) pull(vertex int) {
	node := &tree.nodes[vertex]
	leftForward, rightForward := tree.identity, tree.identity
	leftReverse, rightReverse := tree.identity, tree.identity
	if node.child[0] >= 0 {
		leftForward = tree.nodes[node.child[0]].forward
		leftReverse = tree.nodes[node.child[0]].reverse
	}
	if node.child[1] >= 0 {
		rightForward = tree.nodes[node.child[1]].forward
		rightReverse = tree.nodes[node.child[1]].reverse
	}
	node.forward = tree.combine(tree.combine(leftForward, node.value), rightForward)
	node.reverse = tree.combine(tree.combine(rightReverse, node.value), leftReverse)
}

func (tree *LinkCutTree[T]) applyReverse(vertex int) {
	node := &tree.nodes[vertex]
	node.child[0], node.child[1] = node.child[1], node.child[0]
	node.forward, node.reverse = node.reverse, node.forward
	node.reversed = !node.reversed
}

func (tree *LinkCutTree[T]) push(vertex int) {
	if !tree.nodes[vertex].reversed {
		return
	}
	for _, child := range tree.nodes[vertex].child {
		if child >= 0 {
			tree.applyReverse(child)
		}
	}
	tree.nodes[vertex].reversed = false
}

func (tree *LinkCutTree[T]) rotate(vertex int) {
	parent := tree.nodes[vertex].parent
	grandparent := tree.nodes[parent].parent
	direction := 0
	if tree.nodes[parent].child[1] == vertex {
		direction = 1
	}
	middle := tree.nodes[vertex].child[direction^1]
	if !tree.auxiliaryRoot(parent) {
		if tree.nodes[grandparent].child[0] == parent {
			tree.nodes[grandparent].child[0] = vertex
		} else {
			tree.nodes[grandparent].child[1] = vertex
		}
	}
	tree.nodes[vertex].parent = grandparent
	tree.nodes[vertex].child[direction^1] = parent
	tree.nodes[parent].parent = vertex
	tree.nodes[parent].child[direction] = middle
	if middle >= 0 {
		tree.nodes[middle].parent = parent
	}
	tree.pull(parent)
	tree.pull(vertex)
}

func (tree *LinkCutTree[T]) splay(vertex int) {
	ancestors := []int{vertex}
	for current := vertex; !tree.auxiliaryRoot(current); {
		current = tree.nodes[current].parent
		ancestors = append(ancestors, current)
	}
	for index := len(ancestors) - 1; index >= 0; index-- {
		tree.push(ancestors[index])
	}
	for !tree.auxiliaryRoot(vertex) {
		parent := tree.nodes[vertex].parent
		if !tree.auxiliaryRoot(parent) {
			grandparent := tree.nodes[parent].parent
			zigZig := (tree.nodes[parent].child[0] == vertex) == (tree.nodes[grandparent].child[0] == parent)
			if zigZig {
				tree.rotate(parent)
			} else {
				tree.rotate(vertex)
			}
		}
		tree.rotate(vertex)
	}
}

func (tree *LinkCutTree[T]) access(vertex int) {
	last := -1
	for current := vertex; current >= 0; current = tree.nodes[current].parent {
		tree.splay(current)
		tree.nodes[current].child[1] = last
		if last >= 0 {
			tree.nodes[last].parent = current
		}
		tree.pull(current)
		last = current
	}
	tree.splay(vertex)
}

func (tree *LinkCutTree[T]) makeRoot(vertex int) {
	tree.access(vertex)
	tree.applyReverse(vertex)
}

func (tree *LinkCutTree[T]) findRoot(vertex int) int {
	tree.access(vertex)
	tree.push(vertex)
	for tree.nodes[vertex].child[0] >= 0 {
		vertex = tree.nodes[vertex].child[0]
		tree.push(vertex)
	}
	tree.splay(vertex)
	return vertex
}

// Link joins two previously disconnected vertices with an edge. It returns
// false for invalid vertices, a self-link, or a link that would create a cycle.
func (tree *LinkCutTree[T]) Link(first, second int) bool {
	if !tree.valid(first) || !tree.valid(second) || first == second {
		return false
	}
	tree.makeRoot(first)
	if tree.findRoot(second) == first {
		return false
	}
	tree.nodes[first].parent = second
	return true
}

// Cut removes the edge directly joining first and second. It returns false
// for invalid vertices or when the vertices are not adjacent in the forest.
func (tree *LinkCutTree[T]) Cut(first, second int) bool {
	if !tree.valid(first) || !tree.valid(second) || first == second {
		return false
	}
	tree.makeRoot(first)
	tree.access(second)
	tree.push(second)
	if tree.nodes[second].child[0] != first {
		return false
	}
	tree.push(first)
	if tree.nodes[first].child[1] >= 0 {
		return false
	}
	tree.nodes[second].child[0] = -1
	tree.nodes[first].parent = -1
	tree.pull(second)
	return true
}

// Connected reports whether two valid vertices belong to the same tree.
func (tree *LinkCutTree[T]) Connected(first, second int) bool {
	if !tree.valid(first) || !tree.valid(second) {
		return false
	}
	if first == second {
		return true
	}
	tree.makeRoot(first)
	return tree.findRoot(second) == first
}

// SetValue replaces one vertex's value while preserving all older forest
// edges. It returns false for an invalid vertex.
func (tree *LinkCutTree[T]) SetValue(vertex int, value T) bool {
	if !tree.valid(vertex) {
		return false
	}
	tree.access(vertex)
	tree.nodes[vertex].value = value
	tree.pull(vertex)
	return true
}

// Value returns a vertex value and whether the vertex is valid.
func (tree *LinkCutTree[T]) Value(vertex int) (T, bool) {
	if !tree.valid(vertex) {
		var zero T
		return zero, false
	}
	tree.access(vertex)
	return tree.nodes[vertex].value, true
}

// PathFold returns the ordered fold of vertex values from first through
// second. It returns false for invalid or disconnected vertices.
func (tree *LinkCutTree[T]) PathFold(first, second int) (T, bool) {
	if !tree.valid(first) || !tree.valid(second) {
		var zero T
		return zero, false
	}
	tree.makeRoot(first)
	if tree.findRoot(second) != first {
		var zero T
		return zero, false
	}
	tree.access(second)
	return tree.nodes[second].forward, true
}
