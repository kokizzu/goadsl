package graph

import (
	"errors"
	"math"
	"math/bits"
)

var (
	ErrGomoryHuVertexCount    = errors.New("graph: Gomory-Hu tree needs at least two vertices")
	ErrGomoryHuNegativeWeight = errors.New("graph: Gomory-Hu tree requires nonnegative edge weights")
)

type gomoryHuIncidence struct {
	to     int
	weight int64
}

// GomoryHuTree stores an undirected weighted graph's pairwise minimum-cut
// values in a tree. Construction uses V-1 maximum-flow computations; MinCut
// queries take O(log V) time after O(V log V) preprocessing.
type GomoryHuTree struct {
	edges     []WeightedEdge
	depth     []int
	ancestors [][]int
	minimum   [][]int64
}

// NewGomoryHuTree builds a Gomory-Hu tree for a nonnegative undirected graph.
// Parallel edges contribute separately and self-loops do not affect cuts. It
// returns an error if a pairwise minimum cut cannot fit in int64.
func NewGomoryHuTree(vertexCount int, edges []WeightedEdge) (*GomoryHuTree, error) {
	if vertexCount < 2 {
		return nil, ErrGomoryHuVertexCount
	}
	for _, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return nil, ErrInvalidEdge
		}
		if edge.Weight < 0 {
			return nil, ErrGomoryHuNegativeWeight
		}
	}

	flowEdges := make([]FlowEdge, 0, 2*len(edges))
	for _, edge := range edges {
		if edge.From == edge.To {
			continue
		}
		flowEdges = append(flowEdges,
			FlowEdge{From: edge.From, To: edge.To, Capacity: edge.Weight},
			FlowEdge{From: edge.To, To: edge.From, Capacity: edge.Weight},
		)
	}

	parent := make([]int, vertexCount)
	cutValue := make([]int64, vertexCount)
	for source := 1; source < vertexCount; source++ {
		sink := parent[source]
		flow, sourceSide, err := dinicWithCut(vertexCount, flowEdges, source, sink)
		if err != nil {
			return nil, err
		}
		for vertex := source + 1; vertex < vertexCount; vertex++ {
			if parent[vertex] == sink && sourceSide[vertex] {
				parent[vertex] = source
			}
		}
		if sink != 0 && sourceSide[parent[sink]] {
			parent[source] = parent[sink]
			parent[sink] = source
			cutValue[source] = cutValue[sink]
			cutValue[sink] = flow
		} else {
			cutValue[source] = flow
		}
	}

	treeEdges := make([]WeightedEdge, 0, vertexCount-1)
	adjacency := make([][]gomoryHuIncidence, vertexCount)
	for vertex := 1; vertex < vertexCount; vertex++ {
		ancestor := parent[vertex]
		treeEdges = append(treeEdges, WeightedEdge{From: vertex, To: ancestor, Weight: cutValue[vertex]})
		adjacency[vertex] = append(adjacency[vertex], gomoryHuIncidence{to: ancestor, weight: cutValue[vertex]})
		adjacency[ancestor] = append(adjacency[ancestor], gomoryHuIncidence{to: vertex, weight: cutValue[vertex]})
	}

	depth := make([]int, vertexCount)
	treeParent := make([]int, vertexCount)
	parentWeight := make([]int64, vertexCount)
	for vertex := range treeParent {
		treeParent[vertex] = -1
	}
	treeParent[0] = 0
	parentWeight[0] = math.MaxInt64
	queue := []int{0}
	for head := 0; head < len(queue); head++ {
		vertex := queue[head]
		for _, edge := range adjacency[vertex] {
			if edge.to == treeParent[vertex] {
				continue
			}
			treeParent[edge.to] = vertex
			parentWeight[edge.to] = edge.weight
			depth[edge.to] = depth[vertex] + 1
			queue = append(queue, edge.to)
		}
	}

	levelCount := bits.Len(uint(vertexCount))
	ancestors := make([][]int, levelCount)
	minimum := make([][]int64, levelCount)
	ancestors[0] = treeParent
	minimum[0] = parentWeight
	for level := 1; level < levelCount; level++ {
		ancestors[level] = make([]int, vertexCount)
		minimum[level] = make([]int64, vertexCount)
		for vertex := 0; vertex < vertexCount; vertex++ {
			middle := ancestors[level-1][vertex]
			ancestors[level][vertex] = ancestors[level-1][middle]
			minimum[level][vertex] = minimum[level-1][vertex]
			if minimum[level-1][middle] < minimum[level][vertex] {
				minimum[level][vertex] = minimum[level-1][middle]
			}
		}
	}

	return &GomoryHuTree{
		edges: treeEdges, depth: depth, ancestors: ancestors, minimum: minimum,
	}, nil
}

// MinCut returns the minimum cut separating a and b. It returns false for a
// nil tree, invalid vertices, or a == b.
func (tree *GomoryHuTree) MinCut(a, b int) (int64, bool) {
	if tree == nil || a < 0 || a >= len(tree.depth) || b < 0 || b >= len(tree.depth) || a == b {
		return 0, false
	}
	best := int64(math.MaxInt64)
	if tree.depth[a] < tree.depth[b] {
		a, b = b, a
	}
	difference := tree.depth[a] - tree.depth[b]
	for level := 0; difference > 0; level++ {
		if difference&1 != 0 {
			if tree.minimum[level][a] < best {
				best = tree.minimum[level][a]
			}
			a = tree.ancestors[level][a]
		}
		difference >>= 1
	}
	if a == b {
		return best, true
	}
	for level := len(tree.ancestors) - 1; level >= 0; level-- {
		if tree.ancestors[level][a] == tree.ancestors[level][b] {
			continue
		}
		if tree.minimum[level][a] < best {
			best = tree.minimum[level][a]
		}
		if tree.minimum[level][b] < best {
			best = tree.minimum[level][b]
		}
		a = tree.ancestors[level][a]
		b = tree.ancestors[level][b]
	}
	if tree.minimum[0][a] < best {
		best = tree.minimum[0][a]
	}
	if tree.minimum[0][b] < best {
		best = tree.minimum[0][b]
	}
	return best, true
}

// TreeEdges returns a copy of the V-1 undirected weighted edges representing
// this cut tree. Each edge is stored as child-to-parent in the returned slice.
func (tree *GomoryHuTree) TreeEdges() []WeightedEdge {
	if tree == nil {
		return nil
	}
	return append([]WeightedEdge(nil), tree.edges...)
}
