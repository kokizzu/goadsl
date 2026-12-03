// Package graph provides algorithms for indexed directed and weighted graphs.
package graph

import (
	"errors"
	"math"

	"github.com/kokizzu/goadsl/collections"
)

var (
	ErrInvalidSource = errors.New("graph: source vertex is out of range")
	ErrInvalidEdge   = errors.New("graph: edge endpoint is out of range")
	ErrNegativeWeight = errors.New("graph: Dijkstra requires nonnegative edge weights")
)

// Edge is a directed edge to To. Dijkstra requires nonnegative weights;
// BellmanFord accepts negative weights.
type Edge struct {
	To     int
	Weight int64
}

type candidate struct {
	vertex   int
	distance int64
}

// Dijkstra returns shortest distances and predecessors from source. Unreachable
// distances are math.MaxInt64 and their predecessor is -1. Edge validation is
// performed before the search so malformed input cannot produce partial paths.
func Dijkstra(adjacency [][]Edge, source int) (distance []int64, previous []int, err error) {
	n := len(adjacency)
	if source < 0 || source >= n {
		return nil, nil, ErrInvalidSource
	}
	for _, edges := range adjacency {
		for _, edge := range edges {
			if edge.To < 0 || edge.To >= n {
				return nil, nil, ErrInvalidEdge
			}
			if edge.Weight < 0 {
				return nil, nil, ErrNegativeWeight
			}
		}
	}
	distance = make([]int64, n)
	previous = make([]int, n)
	for i := range distance {
		distance[i], previous[i] = math.MaxInt64, -1
	}
	distance[source] = 0
	queue := collections.NewHeap(func(a, b candidate) bool {
		if a.distance == b.distance {
			return a.vertex < b.vertex
		}
		return a.distance < b.distance
	})
	queue.Push(candidate{vertex: source})
	for !queue.Empty() {
		current, _ := queue.Pop()
		if current.distance != distance[current.vertex] {
			continue
		}
		for _, edge := range adjacency[current.vertex] {
			if current.distance > math.MaxInt64-edge.Weight {
				continue
			}
			candidateDistance := current.distance + edge.Weight
			if candidateDistance >= distance[edge.To] {
				continue
			}
			distance[edge.To] = candidateDistance
			previous[edge.To] = current.vertex
			queue.Push(candidate{vertex: edge.To, distance: candidateDistance})
		}
	}
	return distance, previous, nil
}

// Path reconstructs a source-to-target route from a shortest-path predecessor
// list returned by Dijkstra or BellmanFord. It returns false for invalid or
// unreachable targets.
func Path(distance []int64, previous []int, source, target int) ([]int, bool) {
	if len(distance) != len(previous) || source < 0 || source >= len(distance) || target < 0 || target >= len(distance) || distance[target] == math.MaxInt64 {
		return nil, false
	}
	path := make([]int, 0)
	for vertex, steps := target, 0; vertex != -1 && steps <= len(distance); vertex, steps = previous[vertex], steps+1 {
		if vertex < 0 || vertex >= len(distance) {
			return nil, false
		}
		path = append(path, vertex)
		if vertex == source {
			break
		}
	}
	if path[len(path)-1] != source {
		return nil, false
	}
	for i, j := 0, len(path)-1; i < j; i, j = i+1, j-1 {
		path[i], path[j] = path[j], path[i]
	}
	return path, true
}
