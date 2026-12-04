package graph

import "errors"

var ErrEulerTourVertexCount = errors.New("graph: Euler-tour tree vertex count must be nonnegative")

type eulerTourNode struct {
	left     int
	right    int
	parent   int
	priority uint64
	size     int
	vertices int
	isVertex bool
}

type eulerTourEdge struct {
	from     int
	to       int
	forward  int
	backward int
	active   bool
}

// EulerTourTree maintains an undirected forest with expected O(log V) link,
// cut, connectivity, and component-size operations. Each tree is represented
// by its Euler tour in a randomized implicit treap; vertex markers contribute
// one to the treap's aggregate and directed edge markers contribute zero.
// Edge IDs are caller-selected slots in [0, V), unique among active edges and
// reusable after the edge is cut. A forest has at most V-1 active edges.
type EulerTourTree struct {
	markers []int
	nodes   []eulerTourNode
	free    []int
	edges   []eulerTourEdge
	state   uint64
}

// NewEulerTourTree creates a forest containing vertexCount isolated vertices.
func NewEulerTourTree(vertexCount int) (*EulerTourTree, error) {
	if vertexCount < 0 {
		return nil, ErrEulerTourVertexCount
	}
	tree := &EulerTourTree{
		markers: make([]int, vertexCount),
		edges:   make([]eulerTourEdge, vertexCount),
		state:   0x9e3779b97f4a7c15,
	}
	for vertex := 0; vertex < vertexCount; vertex++ {
		tree.markers[vertex] = tree.newNode(true)
	}
	return tree, nil
}

// Len returns the number of vertices.
func (tree *EulerTourTree) Len() int {
	if tree == nil {
		return 0
	}
	return len(tree.markers)
}

// Link joins two disconnected vertices and associates the edge with edgeID.
// It returns false for invalid vertices or IDs, an active ID, a self-link, or
// a link that would create a cycle.
func (tree *EulerTourTree) Link(first, second, edgeID int) bool {
	if !tree.valid(first) || !tree.valid(second) || first == second || edgeID < 0 || edgeID >= len(tree.edges) || tree.edges[edgeID].active {
		return false
	}
	if tree.root(tree.markers[first]) == tree.root(tree.markers[second]) {
		return false
	}
	firstTour := tree.reroot(tree.markers[first])
	secondTour := tree.reroot(tree.markers[second])
	forward := tree.newNode(false)
	backward := tree.newNode(false)
	root := tree.merge(firstTour, forward)
	root = tree.merge(root, secondTour)
	tree.merge(root, backward)
	tree.edges[edgeID] = eulerTourEdge{from: first, to: second, forward: forward, backward: backward, active: true}
	return true
}

// Cut removes the active edge stored in edgeID. The ID becomes available for
// reuse; invalid and inactive IDs return false without changing the forest.
func (tree *EulerTourTree) Cut(edgeID int) bool {
	if tree == nil || edgeID < 0 || edgeID >= len(tree.edges) || !tree.edges[edgeID].active {
		return false
	}
	edge := tree.edges[edgeID]
	root := tree.reroot(edge.forward)
	backwardIndex := tree.index(edge.backward)
	if backwardIndex <= 0 {
		return false
	}
	_, remainder := tree.split(root, 1)
	firstTour, remainder := tree.split(remainder, backwardIndex-1)
	_, secondTour := tree.split(remainder, 1)
	if firstTour >= 0 {
		tree.nodes[firstTour].parent = -1
	}
	if secondTour >= 0 {
		tree.nodes[secondTour].parent = -1
	}
	tree.releaseNode(edge.forward)
	tree.releaseNode(edge.backward)
	tree.edges[edgeID] = eulerTourEdge{}
	return true
}

// Connected reports whether two valid vertices belong to the same tree.
func (tree *EulerTourTree) Connected(first, second int) bool {
	if !tree.valid(first) || !tree.valid(second) {
		return false
	}
	return tree.root(tree.markers[first]) == tree.root(tree.markers[second])
}

// ComponentSize returns the number of vertices in vertex's tree.
func (tree *EulerTourTree) ComponentSize(vertex int) (int, bool) {
	if !tree.valid(vertex) {
		return 0, false
	}
	root := tree.root(tree.markers[vertex])
	return tree.nodes[root].vertices, true
}

func (tree *EulerTourTree) valid(vertex int) bool {
	return tree != nil && vertex >= 0 && vertex < len(tree.markers)
}

func (tree *EulerTourTree) nextPriority() uint64 {
	state := tree.state
	state ^= state << 13
	state ^= state >> 7
	state ^= state << 17
	tree.state = state
	return state
}

func (tree *EulerTourTree) newNode(isVertex bool) int {
	vertices := 0
	if isVertex {
		vertices = 1
	}
	node := eulerTourNode{left: -1, right: -1, parent: -1, priority: tree.nextPriority(), size: 1, vertices: vertices, isVertex: isVertex}
	if len(tree.free) > 0 {
		last := len(tree.free) - 1
		index := tree.free[last]
		tree.free = tree.free[:last]
		tree.nodes[index] = node
		return index
	}
	tree.nodes = append(tree.nodes, node)
	return len(tree.nodes) - 1
}

func (tree *EulerTourTree) releaseNode(node int) {
	tree.nodes[node] = eulerTourNode{left: -1, right: -1, parent: -1}
	tree.free = append(tree.free, node)
}

func (tree *EulerTourTree) nodeSize(node int) int {
	if node < 0 {
		return 0
	}
	return tree.nodes[node].size
}

func (tree *EulerTourTree) nodeVertices(node int) int {
	if node < 0 {
		return 0
	}
	return tree.nodes[node].vertices
}

func (tree *EulerTourTree) pull(node int) {
	tree.nodes[node].size = 1 + tree.nodeSize(tree.nodes[node].left) + tree.nodeSize(tree.nodes[node].right)
	tree.nodes[node].vertices = tree.nodeVertices(tree.nodes[node].left) + tree.nodeVertices(tree.nodes[node].right)
	if tree.nodes[node].isVertex {
		tree.nodes[node].vertices++
	}
}

func (tree *EulerTourTree) root(node int) int {
	for tree.nodes[node].parent >= 0 {
		node = tree.nodes[node].parent
	}
	return node
}

func (tree *EulerTourTree) index(node int) int {
	index := tree.nodeSize(tree.nodes[node].left)
	for tree.nodes[node].parent >= 0 {
		parent := tree.nodes[node].parent
		if tree.nodes[parent].right == node {
			index += tree.nodeSize(tree.nodes[parent].left) + 1
		}
		node = parent
	}
	return index
}

func (tree *EulerTourTree) reroot(node int) int {
	root := tree.root(node)
	left, right := tree.split(root, tree.index(node))
	return tree.merge(right, left)
}

func (tree *EulerTourTree) split(root, count int) (int, int) {
	if root < 0 {
		return -1, -1
	}
	leftChild := tree.nodes[root].left
	leftSize := tree.nodeSize(leftChild)
	if count <= leftSize {
		left, middle := tree.split(leftChild, count)
		tree.nodes[root].left = middle
		if middle >= 0 {
			tree.nodes[middle].parent = root
		}
		tree.pull(root)
		tree.nodes[root].parent = -1
		if left >= 0 {
			tree.nodes[left].parent = -1
		}
		return left, root
	}
	middle, right := tree.split(tree.nodes[root].right, count-leftSize-1)
	tree.nodes[root].right = middle
	if middle >= 0 {
		tree.nodes[middle].parent = root
	}
	tree.pull(root)
	tree.nodes[root].parent = -1
	if right >= 0 {
		tree.nodes[right].parent = -1
	}
	return root, right
}

func (tree *EulerTourTree) merge(left, right int) int {
	if left < 0 {
		if right >= 0 {
			tree.nodes[right].parent = -1
		}
		return right
	}
	if right < 0 {
		tree.nodes[left].parent = -1
		return left
	}
	if tree.nodes[left].priority >= tree.nodes[right].priority {
		child := tree.merge(tree.nodes[left].right, right)
		tree.nodes[left].right = child
		if child >= 0 {
			tree.nodes[child].parent = left
		}
		tree.pull(left)
		tree.nodes[left].parent = -1
		return left
	}
	child := tree.merge(left, tree.nodes[right].left)
	tree.nodes[right].left = child
	if child >= 0 {
		tree.nodes[child].parent = right
	}
	tree.pull(right)
	tree.nodes[right].parent = -1
	return right
}
