package graph

import (
	"errors"
	"math/bits"
)

var (
	ErrInvalidRoot = errors.New("graph: root vertex is out of range")
	ErrNotTree     = errors.New("graph: input is not a connected tree")
)

// LCAIndex preprocesses a static undirected tree for ancestor queries. The
// binary-lifting table uses O(V log V) preprocessing time and space; queries
// take O(log V) time.
type LCAIndex struct {
	depth     []int
	ancestors [][]int
}

// NewLCAIndex validates and preprocesses a tree rooted at root. Parallel edges,
// self-loops, disconnected graphs, and cycles are rejected. A one-vertex tree
// with no edges is valid.
func NewLCAIndex(vertexCount int, edges []UndirectedEdge, root int) (*LCAIndex, error) {
	if vertexCount <= 0 {
		return nil, ErrInvalidVertexCount
	}
	if root < 0 || root >= vertexCount {
		return nil, ErrInvalidRoot
	}
	for _, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return nil, ErrInvalidEdge
		}
	}
	if len(edges) != vertexCount-1 {
		return nil, ErrNotTree
	}

	adjacency := make([][]undirectedIncidence, vertexCount)
	for edgeID, edge := range edges {
		adjacency[edge.From] = append(adjacency[edge.From], undirectedIncidence{to: edge.To, edgeID: edgeID})
		adjacency[edge.To] = append(adjacency[edge.To], undirectedIncidence{to: edge.From, edgeID: edgeID})
	}
	parent := make([]int, vertexCount)
	parentEdge := make([]int, vertexCount)
	depth := make([]int, vertexCount)
	visited := make([]bool, vertexCount)
	for vertex := range parent {
		parent[vertex] = -1
		parentEdge[vertex] = -1
	}
	parent[root] = root
	visited[root] = true
	queue := []int{root}
	for head := 0; head < len(queue); head++ {
		vertex := queue[head]
		for _, incidence := range adjacency[vertex] {
			if incidence.edgeID == parentEdge[vertex] {
				continue
			}
			if visited[incidence.to] {
				return nil, ErrNotTree
			}
			visited[incidence.to] = true
			parent[incidence.to] = vertex
			parentEdge[incidence.to] = incidence.edgeID
			depth[incidence.to] = depth[vertex] + 1
			queue = append(queue, incidence.to)
		}
	}
	if len(queue) != vertexCount {
		return nil, ErrNotTree
	}

	levelCount := bits.Len(uint(vertexCount))
	ancestors := make([][]int, levelCount)
	ancestors[0] = parent
	for level := 1; level < levelCount; level++ {
		ancestors[level] = make([]int, vertexCount)
		for vertex := range ancestors[level] {
			ancestors[level][vertex] = ancestors[level-1][ancestors[level-1][vertex]]
		}
	}
	return &LCAIndex{depth: depth, ancestors: ancestors}, nil
}

// LowestCommonAncestor returns the deepest shared ancestor of a and b. It
// returns false for a nil index or a vertex outside the indexed tree.
func (index *LCAIndex) LowestCommonAncestor(a, b int) (int, bool) {
	if index == nil || a < 0 || a >= len(index.depth) || b < 0 || b >= len(index.depth) {
		return 0, false
	}
	if index.depth[a] < index.depth[b] {
		a, b = b, a
	}
	difference := index.depth[a] - index.depth[b]
	for level := 0; difference > 0; level++ {
		if difference&1 != 0 {
			a = index.ancestors[level][a]
		}
		difference >>= 1
	}
	if a == b {
		return a, true
	}
	for level := len(index.ancestors) - 1; level >= 0; level-- {
		if index.ancestors[level][a] != index.ancestors[level][b] {
			a = index.ancestors[level][a]
			b = index.ancestors[level][b]
		}
	}
	return index.ancestors[0][a], true
}

// KthAncestor returns the vertex k edges above vertex. It returns false for a
// negative k, an invalid vertex, or a k that would move above the root.
func (index *LCAIndex) KthAncestor(vertex, k int) (int, bool) {
	if index == nil || vertex < 0 || vertex >= len(index.depth) || k < 0 || k > index.depth[vertex] {
		return 0, false
	}
	for level := 0; k > 0; level++ {
		if k&1 != 0 {
			vertex = index.ancestors[level][vertex]
		}
		k >>= 1
	}
	return vertex, true
}

// Distance returns the number of edges on the unique path between a and b. It
// returns false for a nil index or a vertex outside the indexed tree.
func (index *LCAIndex) Distance(a, b int) (int, bool) {
	ancestor, ok := index.LowestCommonAncestor(a, b)
	if !ok {
		return 0, false
	}
	return index.depth[a] + index.depth[b] - 2*index.depth[ancestor], true
}
