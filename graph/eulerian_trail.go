package graph

import "errors"

// ErrNoEulerianTrail is returned when a graph has no walk using every edge
// exactly once.
var ErrNoEulerianTrail = errors.New("graph: no Eulerian trail exists")

// DirectedEdge is an edge from From to To in a directed graph.
type DirectedEdge struct {
	From int
	To   int
}

type eulerArc struct {
	to     int
	edgeID int
}

// DirectedEulerianTrail returns a vertex sequence that uses every directed
// edge exactly once. It supports parallel edges, self-loops, and disconnected
// isolated vertices. An empty edge list returns an empty trail. Invalid input
// returns ErrInvalidVertexCount or ErrInvalidEdge; graphs without a trail
// return ErrNoEulerianTrail. It runs in O(V+E) time and space.
func DirectedEulerianTrail(vertexCount int, edges []DirectedEdge) ([]int, error) {
	if vertexCount < 0 {
		return nil, ErrInvalidVertexCount
	}
	adjacency := make([][]eulerArc, vertexCount)
	inDegree := make([]int, vertexCount)
	outDegree := make([]int, vertexCount)
	for edgeID, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return nil, ErrInvalidEdge
		}
		adjacency[edge.From] = append(adjacency[edge.From], eulerArc{to: edge.To, edgeID: edgeID})
		outDegree[edge.From]++
		inDegree[edge.To]++
	}
	if len(edges) == 0 {
		return []int{}, nil
	}

	start, starts, ends := -1, 0, 0
	for vertex := 0; vertex < vertexCount; vertex++ {
		difference := outDegree[vertex] - inDegree[vertex]
		switch difference {
		case 1:
			start = vertex
			starts++
		case -1:
			ends++
		case 0:
		default:
			return nil, ErrNoEulerianTrail
		}
	}
	if !((starts == 0 && ends == 0) || (starts == 1 && ends == 1)) {
		return nil, ErrNoEulerianTrail
	}
	if start < 0 {
		for vertex, degree := range outDegree {
			if degree > 0 {
				start = vertex
				break
			}
		}
	}
	trail, ok := buildEulerianTrail(adjacency, start, len(edges))
	if !ok {
		return nil, ErrNoEulerianTrail
	}
	return trail, nil
}

// UndirectedEulerianTrail returns a vertex sequence that uses every
// undirected edge exactly once. Parallel edges and self-loops count as
// distinct edges; a self-loop contributes two to its vertex's degree. An
// empty edge list returns an empty trail. Invalid input returns
// ErrInvalidVertexCount or ErrInvalidEdge; graphs without a trail return
// ErrNoEulerianTrail. It runs in O(V+E) time and space.
func UndirectedEulerianTrail(vertexCount int, edges []UndirectedEdge) ([]int, error) {
	if vertexCount < 0 {
		return nil, ErrInvalidVertexCount
	}
	adjacency := make([][]eulerArc, vertexCount)
	degree := make([]int, vertexCount)
	for edgeID, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return nil, ErrInvalidEdge
		}
		adjacency[edge.From] = append(adjacency[edge.From], eulerArc{to: edge.To, edgeID: edgeID})
		adjacency[edge.To] = append(adjacency[edge.To], eulerArc{to: edge.From, edgeID: edgeID})
		degree[edge.From]++
		degree[edge.To]++
	}
	if len(edges) == 0 {
		return []int{}, nil
	}

	start, oddCount := -1, 0
	for vertex, value := range degree {
		if value%2 != 0 {
			oddCount++
			if start < 0 {
				start = vertex
			}
		}
	}
	if oddCount != 0 && oddCount != 2 {
		return nil, ErrNoEulerianTrail
	}
	if start < 0 {
		for vertex, value := range degree {
			if value > 0 {
				start = vertex
				break
			}
		}
	}
	trail, ok := buildEulerianTrail(adjacency, start, len(edges))
	if !ok {
		return nil, ErrNoEulerianTrail
	}
	return trail, nil
}

func buildEulerianTrail(adjacency [][]eulerArc, start, edgeCount int) ([]int, bool) {
	if edgeCount == 0 {
		return []int{}, true
	}
	if start < 0 || start >= len(adjacency) {
		return nil, false
	}
	used := make([]bool, edgeCount)
	nextArc := make([]int, len(adjacency))
	stack := []int{start}
	trail := make([]int, 0, edgeCount+1)
	for len(stack) > 0 {
		vertex := stack[len(stack)-1]
		for nextArc[vertex] < len(adjacency[vertex]) && used[adjacency[vertex][nextArc[vertex]].edgeID] {
			nextArc[vertex]++
		}
		if nextArc[vertex] == len(adjacency[vertex]) {
			trail = append(trail, vertex)
			stack = stack[:len(stack)-1]
			continue
		}
		arc := adjacency[vertex][nextArc[vertex]]
		nextArc[vertex]++
		if used[arc.edgeID] {
			continue
		}
		used[arc.edgeID] = true
		stack = append(stack, arc.to)
	}
	if len(trail) != edgeCount+1 {
		return nil, false
	}
	for left, right := 0, len(trail)-1; left < right; left, right = left+1, right-1 {
		trail[left], trail[right] = trail[right], trail[left]
	}
	return trail, true
}
