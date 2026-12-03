package graph

import (
	"errors"
	"math"
)

// WeightedEdge is a directed edge with a signed weight.
type WeightedEdge struct {
	From   int
	To     int
	Weight int64
}

// ErrInvalidVertexCount is returned when a graph has a negative vertex count.
var ErrInvalidVertexCount = errors.New("graph: vertex count must be nonnegative")

// Johnson computes all-pairs shortest distances for a sparse directed graph.
// Negative edge weights are supported when there is no negative-weight cycle.
// Unreachable pairs use math.MaxInt64. Distances whose exact value is
// math.MaxInt64 or whose required relaxation/reweighting exceeds int64 return
// ErrDistanceOverflow. It uses Bellman-Ford reweighting followed by one
// Dijkstra run per source, with O(VE + V(V+E)log V) time and O(V²+E) space.
func Johnson(vertexCount int, edges []WeightedEdge) ([][]int64, error) {
	if vertexCount < 0 {
		return nil, ErrInvalidVertexCount
	}
	if vertexCount == 0 {
		if len(edges) != 0 {
			return nil, ErrInvalidEdge
		}
		return [][]int64{}, nil
	}
	adjacency := make([][]Edge, vertexCount+1)
	for _, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return nil, ErrInvalidEdge
		}
		adjacency[edge.From] = append(adjacency[edge.From], Edge{To: edge.To, Weight: edge.Weight})
	}
	for vertex := 0; vertex < vertexCount; vertex++ {
		adjacency[vertexCount] = append(adjacency[vertexCount], Edge{To: vertex})
	}
	potential, _, err := BellmanFord(adjacency, vertexCount)
	if err != nil {
		return nil, err
	}

	reweighted := make([][]Edge, vertexCount)
	for _, edge := range edges {
		weight, ok := addDistance(edge.Weight, potential[edge.From])
		if !ok || weight == math.MaxInt64 {
			return nil, ErrDistanceOverflow
		}
		weight, ok = subtractDistance(weight, potential[edge.To])
		if !ok || weight == math.MaxInt64 {
			return nil, ErrDistanceOverflow
		}
		if weight < 0 {
			return nil, ErrInvalidReweight
		}
		reweighted[edge.From] = append(reweighted[edge.From], Edge{To: edge.To, Weight: weight})
	}

	allPairs := make([][]int64, vertexCount)
	for source := 0; source < vertexCount; source++ {
		distance, _, err := Dijkstra(reweighted, source)
		if err != nil {
			return nil, err
		}
		reachable := graphReachability(reweighted, source)
		row := make([]int64, vertexCount)
		for target := range row {
			if !reachable[target] {
				row[target] = math.MaxInt64
				continue
			}
			if distance[target] == math.MaxInt64 {
				return nil, ErrDistanceOverflow
			}
			original, ok := subtractDistance(distance[target], potential[source])
			if !ok || original == math.MaxInt64 {
				return nil, ErrDistanceOverflow
			}
			original, ok = addDistance(original, potential[target])
			if !ok || original == math.MaxInt64 {
				return nil, ErrDistanceOverflow
			}
			row[target] = original
		}
		allPairs[source] = row
	}
	return allPairs, nil
}

// ErrInvalidReweight indicates an internal violation of Johnson's
// nonnegative-edge reweighting invariant.
var ErrInvalidReweight = errors.New("graph: Johnson reweighting produced a negative edge")

func subtractDistance(distance, weight int64) (int64, bool) {
	if weight > 0 && distance < math.MinInt64+weight {
		return 0, false
	}
	if weight < 0 && distance > math.MaxInt64+weight {
		return 0, false
	}
	return distance - weight, true
}

func graphReachability(adjacency [][]Edge, source int) []bool {
	reachable := make([]bool, len(adjacency))
	reachable[source] = true
	queue := make([]int, 1, len(adjacency))
	queue[0] = source
	for head := 0; head < len(queue); head++ {
		for _, edge := range adjacency[queue[head]] {
			if reachable[edge.To] {
				continue
			}
			reachable[edge.To] = true
			queue = append(queue, edge.To)
		}
	}
	return reachable
}
