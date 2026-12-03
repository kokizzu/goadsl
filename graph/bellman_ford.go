package graph

import (
	"errors"
	"math"
)

// ErrNegativeCycle is returned when a negative-weight cycle is reachable from
// the requested source.
var ErrNegativeCycle = errors.New("graph: reachable negative-weight cycle")

// ErrDistanceOverflow is returned when an attempted relaxation overflows int64
// or collides with math.MaxInt64, which marks unreachable vertices.
var ErrDistanceOverflow = errors.New("graph: path distance is outside the supported int64 range")

// BellmanFord returns shortest distances and predecessors from source. It
// supports negative edge weights and reports a reachable negative cycle.
// Unreachable distances are math.MaxInt64 and their predecessor is -1. That
// sentinel is reserved, so a path whose exact distance is math.MaxInt64 returns
// ErrDistanceOverflow. An attempted relaxation outside the supported int64
// range also returns ErrDistanceOverflow. Input is validated before searching;
// on any error, the distance and predecessor results are nil. The algorithm
// runs in O(VE) time and O(V) auxiliary space.
func BellmanFord(adjacency [][]Edge, source int) (distance []int64, previous []int, err error) {
	n := len(adjacency)
	if source < 0 || source >= n {
		return nil, nil, ErrInvalidSource
	}
	for _, edges := range adjacency {
		for _, edge := range edges {
			if edge.To < 0 || edge.To >= n {
				return nil, nil, ErrInvalidEdge
			}
		}
	}

	distance = make([]int64, n)
	previous = make([]int, n)
	for vertex := range distance {
		distance[vertex], previous[vertex] = math.MaxInt64, -1
	}
	distance[source] = 0

	for pass := 0; pass < n-1; pass++ {
		changed := false
		for from, edges := range adjacency {
			if distance[from] == math.MaxInt64 {
				continue
			}
			for _, edge := range edges {
				candidate, ok := addDistance(distance[from], edge.Weight)
				if !ok || candidate == math.MaxInt64 {
					return nil, nil, ErrDistanceOverflow
				}
				if candidate >= distance[edge.To] {
					continue
				}
				distance[edge.To] = candidate
				previous[edge.To] = from
				changed = true
			}
		}
		if !changed {
			break
		}
	}

	for from, edges := range adjacency {
		if distance[from] == math.MaxInt64 {
			continue
		}
		for _, edge := range edges {
			candidate, ok := addDistance(distance[from], edge.Weight)
			if !ok || candidate == math.MaxInt64 {
				return nil, nil, ErrDistanceOverflow
			}
			if candidate < distance[edge.To] {
				return nil, nil, ErrNegativeCycle
			}
		}
	}
	return distance, previous, nil
}

func addDistance(distance, weight int64) (int64, bool) {
	if weight > 0 && distance > math.MaxInt64-weight {
		return 0, false
	}
	if weight < 0 && distance < math.MinInt64-weight {
		return 0, false
	}
	return distance + weight, true
}
