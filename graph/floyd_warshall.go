package graph

import "math"

// FloydWarshall computes all-pairs shortest distances in a dense directed
// graph. It supports negative edge weights and returns ErrNegativeCycle if any
// negative cycle exists, including one disconnected from every other vertex.
// Unreachable pairs use math.MaxInt64. Parallel edges keep their minimum
// weight. The sentinel is reserved, so an edge or candidate path whose exact
// distance is math.MaxInt64 returns ErrDistanceOverflow; checked additions
// outside the int64 range do too. Invalid input and errors return a nil matrix.
// It uses O(V³+E) time and O(V²) space.
func FloydWarshall(vertexCount int, edges []WeightedEdge) ([][]int64, error) {
	if vertexCount < 0 {
		return nil, ErrInvalidVertexCount
	}
	if vertexCount == 0 {
		if len(edges) != 0 {
			return nil, ErrInvalidEdge
		}
		return [][]int64{}, nil
	}
	for _, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return nil, ErrInvalidEdge
		}
		if edge.Weight == math.MaxInt64 {
			return nil, ErrDistanceOverflow
		}
	}

	distance := make([][]int64, vertexCount)
	for from := range distance {
		distance[from] = make([]int64, vertexCount)
		for to := range distance[from] {
			distance[from][to] = math.MaxInt64
		}
		distance[from][from] = 0
	}
	for _, edge := range edges {
		if edge.Weight < distance[edge.From][edge.To] {
			distance[edge.From][edge.To] = edge.Weight
		}
	}
	for vertex := range distance {
		if distance[vertex][vertex] < 0 {
			return nil, ErrNegativeCycle
		}
	}

	for via := 0; via < vertexCount; via++ {
		for from := 0; from < vertexCount; from++ {
			first := distance[from][via]
			if first == math.MaxInt64 {
				continue
			}
			for to := 0; to < vertexCount; to++ {
				second := distance[via][to]
				if second == math.MaxInt64 {
					continue
				}
				candidate, ok := addDistance(first, second)
				if !ok || candidate == math.MaxInt64 {
					return nil, ErrDistanceOverflow
				}
				if candidate < distance[from][to] {
					distance[from][to] = candidate
				}
			}
		}
		for vertex := range distance {
			if distance[vertex][vertex] < 0 {
				return nil, ErrNegativeCycle
			}
		}
	}
	return distance, nil
}
