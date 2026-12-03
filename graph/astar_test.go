package graph

import (
	"errors"
	"math"
	"math/rand"
	"testing"
)

func TestAStarReopensNodesWithInconsistentAdmissibleHeuristic(t *testing.T) {
	adjacency := [][]Edge{
		{{To: 1, Weight: 2}, {To: 2, Weight: 1}},
		{{To: 3, Weight: 2}},
		{{To: 1, Weight: 0}, {To: 3, Weight: 100}},
		{},
	}
	heuristic := []int64{0, 0, 2, 0}
	path, cost, err := AStar(adjacency, 0, 3, heuristic)
	if err != nil || cost != 3 || !equalAStarPath(path, []int{0, 2, 1, 3}) {
		t.Fatalf("A* path = %v, cost %d, err %v", path, cost, err)
	}
}

func TestAStarZeroHeuristicAgainstDijkstra(t *testing.T) {
	rng := rand.New(rand.NewSource(70021))
	for trial := 0; trial < 300; trial++ {
		vertexCount := rng.Intn(8) + 2
		adjacency := make([][]Edge, vertexCount)
		for from := range adjacency {
			for to := range adjacency {
				if rng.Intn(4) == 0 {
					adjacency[from] = append(adjacency[from], Edge{To: to, Weight: int64(rng.Intn(30))})
				}
			}
		}
		source, target := rng.Intn(vertexCount), rng.Intn(vertexCount)
		distance, _, err := Dijkstra(adjacency, source)
		if err != nil {
			t.Fatalf("trial %d Dijkstra: %v", trial, err)
		}
		heuristic := make([]int64, vertexCount)
		path, cost, err := AStar(adjacency, source, target, heuristic)
		if distance[target] == math.MaxInt64 {
			if !errors.Is(err, ErrNoPath) || path != nil || cost != 0 {
				t.Fatalf("trial %d unreachable A* = %v, cost %d, err %v", trial, path, cost, err)
			}
			continue
		}
		if err != nil || cost != distance[target] || len(path) == 0 || path[0] != source || path[len(path)-1] != target {
			t.Fatalf("trial %d A* = %v, cost %d, err %v; Dijkstra distance %d", trial, path, cost, err, distance[target])
		}
		pathCost := int64(0)
		for index := 1; index < len(path); index++ {
			edgeFound := false
			var edgeWeight int64
			for _, edge := range adjacency[path[index-1]] {
				if edge.To == path[index] && (!edgeFound || edge.Weight < edgeWeight) {
					edgeFound = true
					edgeWeight = edge.Weight
				}
			}
			if !edgeFound {
				t.Fatalf("trial %d path %v contains a missing edge", trial, path)
			}
			pathCost += edgeWeight
		}
		if pathCost != cost {
			t.Fatalf("trial %d path %v weighs %d, returned %d", trial, path, pathCost, cost)
		}
	}
}

func TestAStarRejectsInvalidInputAndUnreachableTargets(t *testing.T) {
	graph := [][]Edge{{}}
	if path, cost, err := AStar(graph, -1, 0, []int64{0}); !errors.Is(err, ErrInvalidSource) || path != nil || cost != 0 {
		t.Fatalf("invalid source = %v, %d, %v", path, cost, err)
	}
	if path, cost, err := AStar(graph, 0, 1, []int64{0}); !errors.Is(err, ErrInvalidTarget) || path != nil || cost != 0 {
		t.Fatalf("invalid target = %v, %d, %v", path, cost, err)
	}
	for _, heuristic := range [][]int64{nil, {-1}, {1}} {
		if path, cost, err := AStar(graph, 0, 0, heuristic); !errors.Is(err, ErrInvalidHeuristic) || path != nil || cost != 0 {
			t.Fatalf("invalid heuristic %v = %v, %d, %v", heuristic, path, cost, err)
		}
	}
	if path, cost, err := AStar([][]Edge{{{To: 1, Weight: -1}}, {}}, 0, 1, []int64{1, 0}); !errors.Is(err, ErrNegativeWeight) || path != nil || cost != 0 {
		t.Fatalf("negative edge = %v, %d, %v", path, cost, err)
	}
	if path, cost, err := AStar([][]Edge{{}}, 0, 0, []int64{0}); err != nil || cost != 0 || !equalAStarPath(path, []int{0}) {
		t.Fatalf("source equals target = %v, %d, %v", path, cost, err)
	}
	if path, cost, err := AStar([][]Edge{{}, {}}, 0, 1, []int64{1, 0}); !errors.Is(err, ErrNoPath) || path != nil || cost != 0 {
		t.Fatalf("unreachable target = %v, %d, %v", path, cost, err)
	}
	if path, cost, err := AStar([][]Edge{{{To: 1, Weight: math.MaxInt64}}, {}}, 0, 1, []int64{0, 0}); !errors.Is(err, ErrNoPath) || path != nil || cost != 0 {
		t.Fatalf("sentinel-distance target = %v, %d, %v", path, cost, err)
	}
}

func equalAStarPath(a, b []int) bool {
	if len(a) != len(b) {
		return false
	}
	for index := range a {
		if a[index] != b[index] {
			return false
		}
	}
	return true
}
