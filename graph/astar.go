package graph

import (
	"errors"
	"math"

	"github.com/kokizzu/goadsl/collections"
)

var (
	ErrInvalidTarget    = errors.New("graph: target vertex is out of range")
	ErrInvalidHeuristic = errors.New("graph: A* requires one nonnegative heuristic per vertex and zero at the target")
	ErrNoPath           = errors.New("graph: no representable path reaches the target")
)

type aStarCandidate struct {
	vertex   int
	distance int64
	estimate int64
}

// AStar returns a minimum-cost route from source to target using nonnegative
// edge weights and a nonnegative heuristic that is admissible (never greater
// than the true remaining cost) and zero at target. Admissible but inconsistent
// heuristics are supported by reopening vertices when a better route is found.
// The heuristic's admissibility is the caller's responsibility. Invalid input
// returns nil and zero; ErrNoPath means no route reaches the target with a cost
// below math.MaxInt64, which is reserved as the unreachable-distance sentinel.
func AStar(adjacency [][]Edge, source, target int, heuristic []int64) (path []int, cost int64, err error) {
	vertexCount := len(adjacency)
	if source < 0 || source >= vertexCount {
		return nil, 0, ErrInvalidSource
	}
	if target < 0 || target >= vertexCount {
		return nil, 0, ErrInvalidTarget
	}
	if len(heuristic) != vertexCount || heuristic[target] != 0 {
		return nil, 0, ErrInvalidHeuristic
	}
	for _, estimate := range heuristic {
		if estimate < 0 {
			return nil, 0, ErrInvalidHeuristic
		}
	}
	for _, edges := range adjacency {
		for _, edge := range edges {
			if edge.To < 0 || edge.To >= vertexCount {
				return nil, 0, ErrInvalidEdge
			}
			if edge.Weight < 0 {
				return nil, 0, ErrNegativeWeight
			}
		}
	}
	if source == target {
		return []int{source}, 0, nil
	}

	distance := make([]int64, vertexCount)
	previous := make([]int, vertexCount)
	for vertex := range distance {
		distance[vertex] = math.MaxInt64
		previous[vertex] = -1
	}
	distance[source] = 0
	queue := collections.NewHeap(func(a, b aStarCandidate) bool {
		if a.estimate != b.estimate {
			return a.estimate < b.estimate
		}
		if a.distance != b.distance {
			return a.distance < b.distance
		}
		return a.vertex < b.vertex
	})
	queue.Push(aStarCandidate{vertex: source, estimate: heuristic[source]})
	for !queue.Empty() {
		current, _ := queue.Pop()
		if current.distance != distance[current.vertex] {
			continue
		}
		if current.vertex == target {
			path, ok := Path(distance, previous, source, target)
			if !ok {
				return nil, 0, ErrNoPath
			}
			return path, current.distance, nil
		}
		for _, edge := range adjacency[current.vertex] {
			if current.distance > math.MaxInt64-edge.Weight {
				continue
			}
			candidateDistance := current.distance + edge.Weight
			if candidateDistance == math.MaxInt64 || candidateDistance >= distance[edge.To] {
				continue
			}
			estimate, ok := addDistance(candidateDistance, heuristic[edge.To])
			if !ok {
				continue
			}
			distance[edge.To] = candidateDistance
			previous[edge.To] = current.vertex
			queue.Push(aStarCandidate{vertex: edge.To, distance: candidateDistance, estimate: estimate})
		}
	}
	return nil, 0, ErrNoPath
}
