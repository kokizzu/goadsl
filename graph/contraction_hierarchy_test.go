package graph

import (
	"math"
	"math/rand"
	"testing"
)

func TestContractionHierarchyFixtures(t *testing.T) {
	edges := []WeightedEdge{
		{From: 0, To: 1, Weight: 1},
		{From: 1, To: 2, Weight: 1},
		{From: 2, To: 3, Weight: 1},
		{From: 0, To: 3, Weight: 10},
		{From: 3, To: 4, Weight: 2},
		{From: 4, To: 5, Weight: 2},
		{From: 1, To: 4, Weight: 10},
		{From: 2, To: 2, Weight: 0},
		{From: 0, To: 1, Weight: 4},
	}
	index, err := BuildContractionHierarchy(7, edges)
	if err != nil {
		t.Fatal(err)
	}
	assertContractionHierarchyMatchesDijkstra(t, index, 7, edges)
	if path, cost, ok := index.Query(0, 5); !ok || cost != 7 || len(path) != 6 {
		t.Fatalf("Query(0, 5) = %v, %d, %t; want six vertices at cost 7", path, cost, ok)
	}
	if path, cost, ok := index.Query(4, 4); !ok || cost != 0 || len(path) != 1 || path[0] != 4 {
		t.Fatalf("Query(4, 4) = %v, %d, %t; want [4] at cost 0", path, cost, ok)
	}
	if _, _, ok := index.Query(0, 6); ok {
		t.Fatal("Query reached an isolated vertex")
	}
	if _, ok := index.Distance(-1, 0); ok {
		t.Fatal("Distance accepted an invalid source")
	}
}

func TestContractionHierarchyRandomDirectedGraphs(t *testing.T) {
	rng := rand.New(rand.NewSource(20261204))
	for trial := 0; trial < 50; trial++ {
		vertexCount := rng.Intn(12) + 2
		edges := make([]WeightedEdge, 0, vertexCount*5)
		for edge := 0; edge < vertexCount*5; edge++ {
			edges = append(edges, WeightedEdge{
				From:   rng.Intn(vertexCount),
				To:     rng.Intn(vertexCount),
				Weight: int64(rng.Intn(31)),
			})
		}
		if trial%2 == 0 {
			for vertex := 0; vertex < vertexCount-1; vertex++ {
				edges = append(edges, WeightedEdge{From: vertex, To: vertex + 1, Weight: int64(rng.Intn(20))})
			}
		}
		index, err := BuildContractionHierarchy(vertexCount, edges)
		if err != nil {
			t.Fatalf("trial %d: build failed: %v", trial, err)
		}
		assertContractionHierarchyMatchesDijkstra(t, index, vertexCount, edges)
	}
}

func TestContractionHierarchyValidationAndOverflow(t *testing.T) {
	if _, err := BuildContractionHierarchy(-1, nil); err != ErrInvalidVertexCount {
		t.Fatalf("negative vertex count error = %v; want %v", err, ErrInvalidVertexCount)
	}
	if _, err := BuildContractionHierarchy(2, []WeightedEdge{{From: 0, To: 2, Weight: 1}}); err != ErrInvalidEdge {
		t.Fatalf("invalid endpoint error = %v; want %v", err, ErrInvalidEdge)
	}
	if _, err := BuildContractionHierarchy(2, []WeightedEdge{{From: 0, To: 1, Weight: -1}}); err != ErrNegativeWeight {
		t.Fatalf("negative-weight error = %v; want %v", err, ErrNegativeWeight)
	}
	index, err := BuildContractionHierarchy(3, []WeightedEdge{
		{From: 0, To: 1, Weight: math.MaxInt64},
		{From: 1, To: 2, Weight: 1},
	})
	if err != nil {
		t.Fatal(err)
	}
	if _, ok := index.Distance(0, 1); ok {
		t.Fatal("Distance reported MaxInt64 as a representable path")
	}
}

func assertContractionHierarchyMatchesDijkstra(t *testing.T, index *ContractionHierarchy, vertexCount int, edges []WeightedEdge) {
	t.Helper()
	adjacency := make([][]Edge, vertexCount)
	for _, edge := range edges {
		adjacency[edge.From] = append(adjacency[edge.From], Edge{To: edge.To, Weight: edge.Weight})
	}
	minimumWeight := make(map[[2]int]int64)
	for _, edge := range edges {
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
			got, ok := index.Distance(source, target)
			if want == math.MaxInt64 {
				if ok {
					t.Fatalf("Distance(%d, %d) = %d; want unreachable", source, target, got)
				}
				if _, _, ok := index.Query(source, target); ok {
					t.Fatalf("Query(%d, %d) found an unreachable path", source, target)
				}
				continue
			}
			if !ok || got != want {
				t.Fatalf("Distance(%d, %d) = %d, %t; want %d", source, target, got, ok, want)
			}
			path, pathCost, ok := index.Query(source, target)
			if !ok || pathCost != want || len(path) == 0 || path[0] != source || path[len(path)-1] != target {
				t.Fatalf("Query(%d, %d) = %v, %d, %t; want cost %d", source, target, path, pathCost, ok, want)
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
