package graph

import (
	"errors"
	"math"
	"math/rand"
	"testing"
)

func TestStoerWagnerMinCutKnownGraphs(t *testing.T) {
	edges := []WeightedEdge{
		{From: 0, To: 1, Weight: 3},
		{From: 0, To: 2, Weight: 1},
		{From: 1, To: 2, Weight: 2},
		{From: 1, To: 3, Weight: 4},
		{From: 2, To: 3, Weight: 5},
	}
	weight, side, err := StoerWagnerMinCut(4, edges)
	if err != nil || weight != 4 || !minCutSideHasCrossingWeight(4, edges, side, weight) {
		t.Fatalf("minimum cut = %d, %v, %v; want weight 4 and a matching partition", weight, side, err)
	}
	for index := 1; index < len(side); index++ {
		if side[index] <= side[index-1] {
			t.Fatalf("side is not sorted: %v", side)
		}
	}

	parallel := []WeightedEdge{
		{From: 0, To: 1, Weight: math.MaxInt64},
		{From: 0, To: 1, Weight: math.MaxInt64},
		{From: 1, To: 2, Weight: 1},
		{From: 1, To: 1, Weight: math.MaxInt64},
	}
	weight, side, err = StoerWagnerMinCut(3, parallel)
	if err != nil || weight != 1 || len(side) != 1 || side[0] != 2 {
		t.Fatalf("wide parallel contraction = %d, %v, %v; want cut 1 isolating vertex 2", weight, side, err)
	}

	disconnected := []WeightedEdge{{From: 0, To: 1, Weight: 9}, {From: 2, To: 3, Weight: 7}}
	weight, side, err = StoerWagnerMinCut(4, disconnected)
	if err != nil || weight != 0 || len(side) == 0 || len(side) == 4 {
		t.Fatalf("disconnected cut = %d, %v, %v; want a nontrivial zero cut", weight, side, err)
	}
	if weight, side, err = StoerWagnerMinCut(2, []WeightedEdge{{From: 0, To: 1, Weight: 0}}); err != nil || weight != 0 || len(side) != 1 {
		t.Fatalf("zero edge cut = %d, %v, %v", weight, side, err)
	}
}

func TestStoerWagnerValidationAndOverflow(t *testing.T) {
	if weight, side, err := StoerWagnerMinCut(1, nil); !errors.Is(err, ErrMinCutVertexCount) || weight != 0 || side != nil {
		t.Fatalf("one-vertex graph = %d, %v, %v", weight, side, err)
	}
	tooLargeVertexCount := int(^uint(0)>>1)/2 + 1
	if weight, side, err := StoerWagnerMinCut(tooLargeVertexCount, nil); !errors.Is(err, ErrMinCutMatrixSize) || weight != 0 || side != nil {
		t.Fatalf("oversized dense matrix = %d, %v, %v", weight, side, err)
	}
	if weight, side, err := StoerWagnerMinCut(2, []WeightedEdge{{From: 0, To: 2, Weight: 1}}); !errors.Is(err, ErrInvalidEdge) || weight != 0 || side != nil {
		t.Fatalf("invalid endpoint = %d, %v, %v", weight, side, err)
	}
	if weight, side, err := StoerWagnerMinCut(2, []WeightedEdge{{From: 0, To: 1, Weight: -1}}); !errors.Is(err, ErrMinCutNegative) || weight != 0 || side != nil {
		t.Fatalf("negative edge = %d, %v, %v", weight, side, err)
	}
	tooHeavy := []WeightedEdge{{From: 0, To: 1, Weight: math.MaxInt64}, {From: 0, To: 1, Weight: 1}}
	if weight, side, err := StoerWagnerMinCut(2, tooHeavy); !errors.Is(err, ErrMinCutOverflow) || weight != 0 || side != nil {
		t.Fatalf("unrepresentable cut = %d, %v, %v", weight, side, err)
	}
}

func TestStoerWagnerAgainstExhaustiveCuts(t *testing.T) {
	rng := rand.New(rand.NewSource(20261204))
	for trial := 0; trial < 500; trial++ {
		vertexCount := rng.Intn(7) + 2
		edges := make([]WeightedEdge, 0)
		for from := 0; from < vertexCount; from++ {
			for to := from + 1; to < vertexCount; to++ {
				if rng.Intn(3) != 0 {
					continue
				}
				edges = append(edges, WeightedEdge{From: from, To: to, Weight: int64(rng.Intn(21))})
				if rng.Intn(8) == 0 {
					edges = append(edges, WeightedEdge{From: from, To: to, Weight: int64(rng.Intn(21))})
				}
			}
		}
		if len(edges) > 0 && rng.Intn(2) == 0 {
			vertex := rng.Intn(vertexCount)
			edges = append(edges, WeightedEdge{From: vertex, To: vertex, Weight: int64(rng.Intn(21))})
		}

		got, side, err := StoerWagnerMinCut(vertexCount, edges)
		want := bruteMinCut(vertexCount, edges)
		if err != nil || got != want || !minCutSideHasCrossingWeight(vertexCount, edges, side, want) {
			t.Fatalf("trial %d: got=(%d, %v, %v), want=%d, edges=%v", trial, got, side, err, want, edges)
		}
	}
}

func bruteMinCut(vertexCount int, edges []WeightedEdge) int64 {
	best := int64(math.MaxInt64)
	for mask := 1; mask < 1<<vertexCount-1; mask++ {
		if mask&1 == 0 {
			continue
		}
		var weight int64
		for _, edge := range edges {
			if (mask>>edge.From)&1 != (mask>>edge.To)&1 {
				weight += edge.Weight
			}
		}
		if weight < best {
			best = weight
		}
	}
	return best
}

func minCutSideHasCrossingWeight(vertexCount int, edges []WeightedEdge, side []int, want int64) bool {
	if len(side) == 0 || len(side) == vertexCount {
		return false
	}
	inside := make([]bool, vertexCount)
	for _, vertex := range side {
		if vertex < 0 || vertex >= vertexCount || inside[vertex] {
			return false
		}
		inside[vertex] = true
	}
	var weight int64
	for _, edge := range edges {
		if inside[edge.From] != inside[edge.To] {
			weight += edge.Weight
		}
	}
	return weight == want
}
