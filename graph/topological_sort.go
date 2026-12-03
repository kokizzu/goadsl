package graph

import "errors"

// ErrDirectedCycle is returned when a directed graph has no topological order.
var ErrDirectedCycle = errors.New("graph: directed graph contains a cycle")

// TopologicalSort returns a deterministic topological ordering of a directed
// graph whose vertices are the adjacency-list indices. Initial zero-indegree
// vertices and each vertex's outgoing edges are processed in input order. It
// returns ErrInvalidEdge for an out-of-range endpoint and ErrDirectedCycle if
// the graph is cyclic. The algorithm runs in O(V+E) time with O(V) auxiliary
// space.
func TopologicalSort(adjacency [][]int) ([]int, error) {
	vertexCount := len(adjacency)
	indegree := make([]int, vertexCount)
	for _, neighbors := range adjacency {
		for _, neighbor := range neighbors {
			if neighbor < 0 || neighbor >= vertexCount {
				return nil, ErrInvalidEdge
			}
			indegree[neighbor]++
		}
	}

	queue := make([]int, 0, vertexCount)
	for vertex, degree := range indegree {
		if degree == 0 {
			queue = append(queue, vertex)
		}
	}
	order := make([]int, 0, vertexCount)
	for head := 0; head < len(queue); head++ {
		vertex := queue[head]
		order = append(order, vertex)
		for _, neighbor := range adjacency[vertex] {
			indegree[neighbor]--
			if indegree[neighbor] == 0 {
				queue = append(queue, neighbor)
			}
		}
	}
	if len(order) != vertexCount {
		return nil, ErrDirectedCycle
	}
	return order, nil
}
