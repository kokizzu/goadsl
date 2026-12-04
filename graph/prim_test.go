package graph

import (
	"errors"
	"math"
	"math/rand"
	"testing"
)

func TestPrimMinimumSpanningForest(t *testing.T) {
	edges := []WeightedEdge{
		{From: 0, To: 1, Weight: 1},
		{From: 0, To: 2, Weight: 4},
		{From: 1, To: 2, Weight: 2},
		{From: 1, To: 3, Weight: 5},
		{From: 2, To: 3, Weight: 3},
		{From: 1, To: 0, Weight: 1},
		{From: 2, To: 2, Weight: -10},
	}
	total, forest, err := Prim(4, edges)
	if err != nil || total != 6 || len(forest) != 3 {
		t.Fatalf("forest = %d, %v, %v; want weight 6 and 3 edges", total, forest, err)
	}

	disconnected := []WeightedEdge{
		{From: 0, To: 1, Weight: -3},
		{From: 2, To: 3, Weight: 8},
		{From: 0, To: 0, Weight: -99},
	}
	total, forest, err = Prim(5, disconnected)
	if err != nil || total != 5 || len(forest) != 2 {
		t.Fatalf("disconnected forest = %d, %v, %v; want weight 5 and 2 edges", total, forest, err)
	}
	if total, forest, err := Prim(0, nil); err != nil || total != 0 || len(forest) != 0 {
		t.Fatalf("empty graph = %d, %v, %v", total, forest, err)
	}
}

func TestPrimValidationAndOverflow(t *testing.T) {
	if total, forest, err := Prim(-1, nil); !errors.Is(err, ErrInvalidVertexCount) || total != 0 || forest != nil {
		t.Fatalf("negative vertex count = %d, %v, %v", total, forest, err)
	}
	if total, forest, err := Prim(2, []WeightedEdge{{From: 0, To: 2}}); !errors.Is(err, ErrInvalidEdge) || total != 0 || forest != nil {
		t.Fatalf("invalid endpoint = %d, %v, %v", total, forest, err)
	}
	if total, forest, err := Prim(2, []WeightedEdge{{From: 0, To: 1, Weight: math.MaxInt64}}); err != nil || total != math.MaxInt64 || len(forest) != 1 {
		t.Fatalf("maximum representable weight = %d, %v, %v", total, forest, err)
	}
	for _, edges := range [][]WeightedEdge{
		{{From: 0, To: 1, Weight: math.MaxInt64}, {From: 1, To: 2, Weight: 1}},
		{{From: 0, To: 1, Weight: math.MinInt64}, {From: 1, To: 2, Weight: -1}},
	} {
		if total, forest, err := Prim(3, edges); !errors.Is(err, ErrWeightOverflow) || total != 0 || forest != nil {
			t.Fatalf("overflow result = %d, %v, %v", total, forest, err)
		}
	}
}

func TestPrimMatchesKruskalOnSmallGraphs(t *testing.T) {
	rng := rand.New(rand.NewSource(20261204))
	for trial := 0; trial < 400; trial++ {
		vertexCount := rng.Intn(9) + 1
		edges := make([]WeightedEdge, rng.Intn(40))
		for index := range edges {
			edges[index] = WeightedEdge{
				From:   rng.Intn(vertexCount),
				To:     rng.Intn(vertexCount),
				Weight: int64(rng.Intn(101) - 50),
			}
		}
		wantWeight, wantForest, err := Kruskal(vertexCount, edges)
		if err != nil {
			t.Fatalf("trial %d Kruskal: %v", trial, err)
		}
		gotWeight, gotForest, err := Prim(vertexCount, edges)
		if err != nil || gotWeight != wantWeight || len(gotForest) != len(wantForest) {
			t.Fatalf("trial %d: Prim=%d %v %v, Kruskal=%d %v; input=%v", trial, gotWeight, gotForest, err, wantWeight, wantForest, edges)
		}
		set := NewDisjointSet(vertexCount)
		for _, edge := range gotForest {
			if !set.Union(edge.From, edge.To) {
				t.Fatalf("trial %d: Prim returned a cycle: %v", trial, gotForest)
			}
		}
	}
}
