package graph

import "errors"

var (
	ErrHeavyLightCombine = errors.New("graph: heavy-light combine function is required")
	ErrHeavyLightLength  = errors.New("graph: heavy-light backing array length overflows int")
)

// HeavyLightTree indexes a static rooted tree and stores a monoid value at
// each vertex. Point updates and subtree folds take O(log n); oriented path
// folds take O(log² n). Construction is iterative and takes O(n) time and
// space. The combine function must be associative and identity must be its
// left and right identity.
type HeavyLightTree[T any] struct {
	root     int
	parent   []int
	depth    []int
	head     []int
	position []int
	subtree  []int
	vertexAt []int
	values   []T
	identity T
	combine  func(T, T) T
	baseSize int
	forward  []T
	backward []T
}

type heavyLightIncidence struct {
	vertex int
	edgeID int
}

type heavyLightChainStart struct {
	vertex int
	head   int
}

// NewHeavyLightTree validates edges as one connected undirected tree, roots
// the tree at root, and copies values into a heavy-light decomposition. It
// rejects invalid endpoints, parallel edges, self-loops, cycles, and
// disconnected inputs.
func NewHeavyLightTree[T any](values []T, edges []UndirectedEdge, root int, identity T, combine func(T, T) T) (*HeavyLightTree[T], error) {
	if combine == nil {
		return nil, ErrHeavyLightCombine
	}
	vertexCount := len(values)
	if vertexCount <= 0 {
		return nil, ErrInvalidVertexCount
	}
	if root < 0 || root >= vertexCount {
		return nil, ErrInvalidRoot
	}
	if len(edges) != vertexCount-1 {
		return nil, ErrNotTree
	}
	for _, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return nil, ErrInvalidEdge
		}
	}

	adjacency := make([][]heavyLightIncidence, vertexCount)
	for edgeID, edge := range edges {
		adjacency[edge.From] = append(adjacency[edge.From], heavyLightIncidence{vertex: edge.To, edgeID: edgeID})
		adjacency[edge.To] = append(adjacency[edge.To], heavyLightIncidence{vertex: edge.From, edgeID: edgeID})
	}
	parent := make([]int, vertexCount)
	parentEdge := make([]int, vertexCount)
	depth := make([]int, vertexCount)
	for vertex := range parent {
		parent[vertex] = -1
		parentEdge[vertex] = -1
	}
	parent[root] = root
	queue := []int{root}
	for queueHead := 0; queueHead < len(queue); queueHead++ {
		vertex := queue[queueHead]
		for _, incidence := range adjacency[vertex] {
			if incidence.edgeID == parentEdge[vertex] {
				continue
			}
			if parent[incidence.vertex] >= 0 {
				return nil, ErrNotTree
			}
			parent[incidence.vertex] = vertex
			parentEdge[incidence.vertex] = incidence.edgeID
			depth[incidence.vertex] = depth[vertex] + 1
			queue = append(queue, incidence.vertex)
		}
	}
	if len(queue) != vertexCount {
		return nil, ErrNotTree
	}

	subtree := make([]int, vertexCount)
	heavy := make([]int, vertexCount)
	for vertex := range subtree {
		subtree[vertex] = 1
		heavy[vertex] = -1
	}
	for index := len(queue) - 1; index > 0; index-- {
		vertex := queue[index]
		ancestor := parent[vertex]
		subtree[ancestor] += subtree[vertex]
		if heavy[ancestor] < 0 || subtree[vertex] > subtree[heavy[ancestor]] {
			heavy[ancestor] = vertex
		}
	}

	head := make([]int, vertexCount)
	position := make([]int, vertexCount)
	vertexAt := make([]int, vertexCount)
	orderedValues := make([]T, vertexCount)
	starts := []heavyLightChainStart{{vertex: root, head: root}}
	timer := 0
	for len(starts) > 0 {
		last := len(starts) - 1
		start := starts[last]
		starts = starts[:last]
		for vertex := start.vertex; vertex >= 0; vertex = heavy[vertex] {
			head[vertex] = start.head
			position[vertex] = timer
			vertexAt[timer] = vertex
			orderedValues[timer] = values[vertex]
			timer++
			for _, incidence := range adjacency[vertex] {
				child := incidence.vertex
				if parent[child] == vertex && child != heavy[vertex] {
					starts = append(starts, heavyLightChainStart{vertex: child, head: child})
				}
			}
		}
	}
	if timer != vertexCount {
		return nil, ErrNotTree
	}

	maxInt := int(^uint(0) >> 1)
	baseSize := 1
	for baseSize < vertexCount {
		if baseSize > maxInt/2 {
			return nil, ErrHeavyLightLength
		}
		baseSize *= 2
	}
	if baseSize > maxInt/2 {
		return nil, ErrHeavyLightLength
	}
	forward := make([]T, baseSize*2)
	backward := make([]T, baseSize*2)
	for index := range forward {
		forward[index] = identity
		backward[index] = identity
	}
	for index, value := range orderedValues {
		forward[baseSize+index] = value
		backward[baseSize+index] = value
	}
	for node := baseSize - 1; node > 0; node-- {
		forward[node] = combine(forward[node*2], forward[node*2+1])
		backward[node] = combine(backward[node*2+1], backward[node*2])
	}

	return &HeavyLightTree[T]{
		root: root, parent: parent, depth: depth, head: head,
		position: position, subtree: subtree, vertexAt: vertexAt,
		values: append([]T(nil), values...), identity: identity, combine: combine,
		baseSize: baseSize, forward: forward, backward: backward,
	}, nil
}

// Len returns the number of indexed vertices.
func (tree *HeavyLightTree[T]) Len() int {
	if tree == nil {
		return 0
	}
	return len(tree.values)
}

func (tree *HeavyLightTree[T]) valid(vertex int) bool {
	return tree != nil && vertex >= 0 && vertex < len(tree.values)
}

// SetValue replaces a vertex's value and updates the ordered segment tree.
// It returns false for an invalid vertex.
func (tree *HeavyLightTree[T]) SetValue(vertex int, value T) bool {
	if !tree.valid(vertex) {
		return false
	}
	tree.values[vertex] = value
	node := tree.baseSize + tree.position[vertex]
	tree.forward[node] = value
	tree.backward[node] = value
	for node /= 2; node > 0; node /= 2 {
		tree.forward[node] = tree.combine(tree.forward[node*2], tree.forward[node*2+1])
		tree.backward[node] = tree.combine(tree.backward[node*2+1], tree.backward[node*2])
	}
	return true
}

// Value returns a vertex's current value and whether the vertex is valid.
func (tree *HeavyLightTree[T]) Value(vertex int) (T, bool) {
	if !tree.valid(vertex) {
		var zero T
		return zero, false
	}
	return tree.values[vertex], true
}

func (tree *HeavyLightTree[T]) foldRange(start, end int, reversed bool) T {
	leftAggregate, rightAggregate := tree.identity, tree.identity
	left, right := start+tree.baseSize, end+tree.baseSize
	for left < right {
		if left&1 != 0 {
			if reversed {
				leftAggregate = tree.combine(tree.backward[left], leftAggregate)
			} else {
				leftAggregate = tree.combine(leftAggregate, tree.forward[left])
			}
			left++
		}
		if right&1 != 0 {
			right--
			if reversed {
				rightAggregate = tree.combine(rightAggregate, tree.backward[right])
			} else {
				rightAggregate = tree.combine(tree.forward[right], rightAggregate)
			}
		}
		left /= 2
		right /= 2
	}
	if reversed {
		return tree.combine(rightAggregate, leftAggregate)
	}
	return tree.combine(leftAggregate, rightAggregate)
}

// PathFold returns the ordered fold of vertex values from first through
// second. It returns false for a nil tree or an invalid vertex.
func (tree *HeavyLightTree[T]) PathFold(first, second int) (T, bool) {
	if !tree.valid(first) || !tree.valid(second) {
		var zero T
		return zero, false
	}
	leftAggregate, rightAggregate := tree.identity, tree.identity
	for tree.head[first] != tree.head[second] {
		if tree.depth[tree.head[first]] >= tree.depth[tree.head[second]] {
			segment := tree.foldRange(tree.position[tree.head[first]], tree.position[first]+1, true)
			leftAggregate = tree.combine(leftAggregate, segment)
			first = tree.parent[tree.head[first]]
		} else {
			segment := tree.foldRange(tree.position[tree.head[second]], tree.position[second]+1, false)
			rightAggregate = tree.combine(segment, rightAggregate)
			second = tree.parent[tree.head[second]]
		}
	}
	if tree.depth[first] >= tree.depth[second] {
		segment := tree.foldRange(tree.position[second], tree.position[first]+1, true)
		leftAggregate = tree.combine(leftAggregate, segment)
	} else {
		segment := tree.foldRange(tree.position[first], tree.position[second]+1, false)
		rightAggregate = tree.combine(segment, rightAggregate)
	}
	return tree.combine(leftAggregate, rightAggregate), true
}

// SubtreeFold returns the fold of values in vertex's rooted subtree, in the
// decomposition's heavy-first order. It returns false for an invalid vertex.
func (tree *HeavyLightTree[T]) SubtreeFold(vertex int) (T, bool) {
	if !tree.valid(vertex) {
		var zero T
		return zero, false
	}
	start := tree.position[vertex]
	return tree.foldRange(start, start+tree.subtree[vertex], false), true
}

// LowestCommonAncestor returns the deepest shared ancestor of first and
// second, or false for invalid vertices.
func (tree *HeavyLightTree[T]) LowestCommonAncestor(first, second int) (int, bool) {
	if !tree.valid(first) || !tree.valid(second) {
		return 0, false
	}
	for tree.head[first] != tree.head[second] {
		if tree.depth[tree.head[first]] > tree.depth[tree.head[second]] {
			first = tree.parent[tree.head[first]]
		} else {
			second = tree.parent[tree.head[second]]
		}
	}
	if tree.depth[first] < tree.depth[second] {
		return first, true
	}
	return second, true
}

// KthAncestor returns the vertex k edges above vertex. It returns false for
// invalid vertices, negative k, or a distance above the root.
func (tree *HeavyLightTree[T]) KthAncestor(vertex, k int) (int, bool) {
	if !tree.valid(vertex) || k < 0 || k > tree.depth[vertex] {
		return 0, false
	}
	for k > 0 {
		chainDistance := tree.depth[vertex] - tree.depth[tree.head[vertex]]
		if k <= chainDistance {
			return tree.vertexAt[tree.position[vertex]-k], true
		}
		k -= chainDistance + 1
		vertex = tree.parent[tree.head[vertex]]
	}
	return vertex, true
}

// Distance returns the number of edges on the path between two valid
// vertices.
func (tree *HeavyLightTree[T]) Distance(first, second int) (int, bool) {
	ancestor, ok := tree.LowestCommonAncestor(first, second)
	if !ok {
		return 0, false
	}
	return tree.depth[first] + tree.depth[second] - 2*tree.depth[ancestor], true
}
