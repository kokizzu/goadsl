package graph

import "math"

// DAGShortestPaths returns single-source shortest distances and predecessors
// for a directed acyclic graph. Negative edge weights are supported. It
// rejects cycles anywhere in the input, even when they are unreachable from
// source. Unreachable distances are math.MaxInt64 and their predecessors are
// -1. The algorithm runs in O(V+E) time and O(V) additional space.
func DAGShortestPaths(adjacency [][]Edge, source int) (distance []int64, previous []int, err error) {
	vertexCount := len(adjacency)
	if source < 0 || source >= vertexCount {
		return nil, nil, ErrInvalidSource
	}
	indegree := make([]int, vertexCount)
	for _, edges := range adjacency {
		for _, edge := range edges {
			if edge.To < 0 || edge.To >= vertexCount {
				return nil, nil, ErrInvalidEdge
			}
			indegree[edge.To]++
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
		for _, edge := range adjacency[vertex] {
			indegree[edge.To]--
			if indegree[edge.To] == 0 {
				queue = append(queue, edge.To)
			}
		}
	}
	if len(order) != vertexCount {
		return nil, nil, ErrDirectedCycle
	}

	distance = make([]int64, vertexCount)
	previous = make([]int, vertexCount)
	for vertex := range distance {
		distance[vertex] = math.MaxInt64
		previous[vertex] = -1
	}
	distance[source] = 0
	for _, from := range order {
		if distance[from] == math.MaxInt64 {
			continue
		}
		for _, edge := range adjacency[from] {
			candidate, ok := addDistance(distance[from], edge.Weight)
			if !ok || candidate == math.MaxInt64 {
				return nil, nil, ErrDistanceOverflow
			}
			if candidate < distance[edge.To] {
				distance[edge.To] = candidate
				previous[edge.To] = from
			}
		}
	}
	return distance, previous, nil
}
