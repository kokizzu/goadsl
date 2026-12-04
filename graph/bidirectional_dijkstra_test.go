package graph

import (
	"math"
	"math/rand"
	"testing"
)

func TestBidirectionalDijkstraFixtures(t *testing.T) {
	edges := []WeightedEdge{
		{From: 0, To: 1, Weight: 4},
		{From: 0, To: 2, Weight: 1},
		{From: 2, To: 1, Weight: 0},
		{From: 1, To: 3, Weight: 2},
		{From: 2, To: 3, Weight: 8},
		{From: 3, To: 4, Weight: 0},
		{From: 0, To: 1, Weight: 9},
		{From: 4, To: 4, Weight: 0},
	}
	graph, err := NewBidirectionalGraph(6, edges)
	if err != nil {
		t.Fatal(err)
	}
	assertBidirectionalDijkstraMatchesDijkstra(t, graph, 6, edges)
	if path, distance, ok := graph.Query(0, 4); !ok || distance != 3 || len(path) != 5 {
		t.Fatalf("Query(0, 4) = %v, %d, %t; want a five-vertex path at cost 3", path, distance, ok)
	}
	if path, distance, ok := graph.Query(4, 4); !ok || distance != 0 || len(path) != 1 || path[0] != 4 {
		t.Fatalf("Query(4, 4) = %v, %d, %t; want [4] at cost 0", path, distance, ok)
	}
	if _, ok := graph.Distance(0, 5); ok {
		t.Fatal("Distance reached an isolated vertex")
	}
	if _, ok := graph.Distance(-1, 0); ok {
		t.Fatal("Distance accepted an invalid source")
	}
}

func TestBidirectionalDijkstraRandomDirectedGraphs(t *testing.T) {
	rng := rand.New(rand.NewSource(20261204))
	for trial := 0; trial < 60; trial++ {
		vertexCount := rng.Intn(13) + 2
		edges := make([]WeightedEdge, 0, vertexCount*6)
		for edge := 0; edge < vertexCount*6; edge++ {
			edges = append(edges, WeightedEdge{
				From:   rng.Intn(vertexCount),
				To:     rng.Intn(vertexCount),
				Weight: int64(rng.Intn(21)),
			})
		}
		graph, err := NewBidirectionalGraph(vertexCount, edges)
		if err != nil {
			t.Fatalf("trial %d: build failed: %v", trial, err)
		}
		assertBidirectionalDijkstraMatchesDijkstra(t, graph, vertexCount, edges)
	}
}

func TestBidirectionalDijkstraValidationAndOverflow(t *testing.T) {
	if _, err := NewBidirectionalGraph(-1, nil); err != ErrInvalidVertexCount {
		t.Fatalf("negative vertex count error = %v; want %v", err, ErrInvalidVertexCount)
	}
	if _, err := NewBidirectionalGraph(2, []WeightedEdge{{From: 0, To: 2, Weight: 1}}); err != ErrInvalidEdge {
		t.Fatalf("invalid endpoint error = %v; want %v", err, ErrInvalidEdge)
	}
	if _, err := NewBidirectionalGraph(2, []WeightedEdge{{From: 0, To: 1, Weight: -1}}); err != ErrNegativeWeight {
		t.Fatalf("negative-weight error = %v; want %v", err, ErrNegativeWeight)
	}
	graph, err := NewBidirectionalGraph(3, []WeightedEdge{
		{From: 0, To: 1, Weight: math.MaxInt64},
		{From: 1, To: 2, Weight: 1},
	})
	if err != nil {
		t.Fatal(err)
	}
	if _, ok := graph.Distance(0, 1); ok {
		t.Fatal("Distance reported MaxInt64 as a representable path")
	}
}

func assertBidirectionalDijkstraMatchesDijkstra(t *testing.T, graph *BidirectionalGraph, vertexCount int, edges []WeightedEdge) {
	t.Helper()
	adjacency := make([][]Edge, vertexCount)
	minimumWeight := make(map[[2]int]int64)
	for _, edge := range edges {
		adjacency[edge.From] = append(adjacency[edge.From], Edge{To: edge.To, Weight: edge.Weight})
		key := [2]int{edge.From, edge.To}
		if previous, exists := minimumWeight[key]; !exists || edge.Weight < previous {
			minimumWeight[key] = edge.Weight
		}
	}
	for source := 0; source < vertexCount; source++ {
		distance, _, err := Dijkstra(adjacency, source)
		if err != nil {
			t.Fatal(err)
		}
		for target, want := range distance {
			got, ok := graph.Distance(source, target)
			if want == math.MaxInt64 {
				if ok {
					t.Fatalf("Distance(%d, %d) = %d; want unreachable", source, target, got)
				}
				if _, _, ok := graph.Query(source, target); ok {
					t.Fatalf("Query(%d, %d) found an unreachable path", source, target)
				}
				continue
			}
			if !ok || got != want {
				t.Fatalf("Distance(%d, %d) = %d, %t; want %d", source, target, got, ok, want)
			}
			path, pathDistance, ok := graph.Query(source, target)
			if !ok || pathDistance != want || len(path) == 0 || path[0] != source || path[len(path)-1] != target {
				t.Fatalf("Query(%d, %d) = %v, %d, %t; want cost %d", source, target, path, pathDistance, ok, want)
			}
			var pathWeight int64
			for position := 1; position < len(path); position++ {
				weight, exists := minimumWeight[[2]int{path[position-1], path[position]}]
				if !exists {
					t.Fatalf("Query(%d, %d) used non-edge %d -> %d in %v", source, target, path[position-1], path[position], path)
				}
				pathWeight += weight
			}
			if pathWeight != want {
				t.Fatalf("Query(%d, %d) path weight = %d for %v; want %d", source, target, pathWeight, path, want)
			}
		}
	}
}
