package graph

import (
	"math"
	"math/rand"
	"testing"
)

func TestLandmarkAStarFixtures(t *testing.T) {
	edges := []WeightedEdge{
		{From: 0, To: 1, Weight: 4},
		{From: 0, To: 2, Weight: 1},
		{From: 2, To: 1, Weight: 0},
		{From: 1, To: 3, Weight: 2},
		{From: 2, To: 3, Weight: 8},
		{From: 3, To: 4, Weight: 0},
		{From: 4, To: 5, Weight: 1},
		{From: 5, To: 4, Weight: 3},
		{From: 0, To: 1, Weight: 9},
	}
	index, err := NewLandmarkIndex(7, edges, []int{0, 4, 6, 4})
	if err != nil {
		t.Fatal(err)
	}
	if index.LandmarkCount() != 3 {
		t.Fatalf("LandmarkCount() = %d; want 3 distinct landmarks", index.LandmarkCount())
	}
	assertLandmarkAStarMatchesDijkstra(t, index, 7, edges)
	if path, distance, ok := index.Query(0, 5); !ok || distance != 4 || len(path) != 6 {
		t.Fatalf("Query(0, 5) = %v, %d, %t; want six vertices at cost 4", path, distance, ok)
	}
	if path, distance, ok := index.Query(5, 5); !ok || distance != 0 || len(path) != 1 || path[0] != 5 {
		t.Fatalf("Query(5, 5) = %v, %d, %t; want [5] at cost 0", path, distance, ok)
	}
	if _, ok := index.Distance(0, 6); ok {
		t.Fatal("Distance reached an isolated vertex")
	}
}

func TestLandmarkAStarRandomDirectedGraphs(t *testing.T) {
	rng := rand.New(rand.NewSource(20261205))
	for trial := 0; trial < 50; trial++ {
		vertexCount := rng.Intn(13) + 2
		edges := make([]WeightedEdge, 0, vertexCount*6)
		for edge := 0; edge < vertexCount*6; edge++ {
			edges = append(edges, WeightedEdge{
				From:   rng.Intn(vertexCount),
				To:     rng.Intn(vertexCount),
				Weight: int64(rng.Intn(31)),
			})
		}
		landmarks := []int{0, vertexCount / 2, vertexCount - 1}
		index, err := NewLandmarkIndex(vertexCount, edges, landmarks)
		if err != nil {
			t.Fatalf("trial %d: build failed: %v", trial, err)
		}
		assertLandmarkAStarMatchesDijkstra(t, index, vertexCount, edges)
	}
}

func TestLandmarkAStarValidationAndFallback(t *testing.T) {
	if _, err := NewLandmarkIndex(3, nil, []int{3}); err != ErrInvalidSource {
		t.Fatalf("invalid landmark error = %v; want %v", err, ErrInvalidSource)
	}
	if _, err := NewLandmarkIndex(2, []WeightedEdge{{From: 0, To: 2, Weight: 1}}, nil); err != ErrInvalidEdge {
		t.Fatalf("invalid edge error = %v; want %v", err, ErrInvalidEdge)
	}
	if _, err := NewLandmarkIndex(2, []WeightedEdge{{From: 0, To: 1, Weight: -1}}, nil); err != ErrNegativeWeight {
		t.Fatalf("negative weight error = %v; want %v", err, ErrNegativeWeight)
	}
	index, err := NewLandmarkIndex(4, []WeightedEdge{
		{From: 0, To: 1, Weight: 2},
		{From: 1, To: 2, Weight: 3},
	}, nil)
	if err != nil {
		t.Fatal(err)
	}
	if index.LandmarkCount() != 0 {
		t.Fatalf("empty landmark list built %d landmarks", index.LandmarkCount())
	}
	assertLandmarkAStarMatchesDijkstra(t, index, 4, []WeightedEdge{
		{From: 0, To: 1, Weight: 2},
		{From: 1, To: 2, Weight: 3},
	})
	index, err = NewLandmarkIndex(3, []WeightedEdge{{From: 0, To: 1, Weight: math.MaxInt64}}, []int{0})
	if err != nil {
		t.Fatal(err)
	}
	if _, ok := index.Distance(0, 1); ok {
		t.Fatal("Distance reported MaxInt64 as a representable path")
	}
}

func assertLandmarkAStarMatchesDijkstra(t *testing.T, index *LandmarkIndex, vertexCount int, edges []WeightedEdge) {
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
			path, pathDistance, ok := index.Query(source, target)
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
