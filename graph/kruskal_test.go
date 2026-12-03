package graph

import (
	"errors"
	"math"
	"math/rand"
	"testing"
)

func TestKruskalMinimumSpanningForest(t *testing.T) {
	edges := []WeightedEdge{
		{From: 0, To: 1, Weight: 1},
		{From: 0, To: 2, Weight: 4},
		{From: 1, To: 2, Weight: 2},
		{From: 1, To: 3, Weight: 5},
		{From: 2, To: 3, Weight: 3},
		{From: 1, To: 0, Weight: 1},
		{From: 2, To: 2, Weight: -10},
	}
	total, forest, err := Kruskal(4, edges)
	if err != nil || total != 6 || len(forest) != 3 {
		t.Fatalf("MST = %d, %v, %v; want weight 6 and 3 edges", total, forest, err)
	}
	for i := 1; i < len(forest); i++ {
		if weightedEdgeLess(forest[i], forest[i-1]) {
			t.Fatalf("forest is not ordered: %v", forest)
		}
	}

	disconnected := []WeightedEdge{
		{From: 0, To: 1, Weight: -3},
		{From: 2, To: 3, Weight: 8},
		{From: 0, To: 0, Weight: -99},
	}
	total, forest, err = Kruskal(5, disconnected)
	if err != nil || total != 5 || len(forest) != 2 {
		t.Fatalf("disconnected forest = %d, %v, %v; want weight 5 and 2 edges", total, forest, err)
	}
	if total, forest, err := Kruskal(0, nil); err != nil || total != 0 || len(forest) != 0 {
		t.Fatalf("empty graph = %d, %v, %v", total, forest, err)
	}
}

func TestKruskalValidationAndOverflow(t *testing.T) {
	if total, forest, err := Kruskal(-1, nil); !errors.Is(err, ErrInvalidVertexCount) || total != 0 || forest != nil {
		t.Fatalf("negative vertex count = %d, %v, %v", total, forest, err)
	}
	if total, forest, err := Kruskal(2, []WeightedEdge{{From: 0, To: 2}}); !errors.Is(err, ErrInvalidEdge) || total != 0 || forest != nil {
		t.Fatalf("invalid endpoint = %d, %v, %v", total, forest, err)
	}
	if total, forest, err := Kruskal(2, []WeightedEdge{{From: 0, To: 1, Weight: math.MaxInt64}}); err != nil || total != math.MaxInt64 || len(forest) != 1 {
		t.Fatalf("maximum representable weight = %d, %v, %v", total, forest, err)
	}
	for _, edges := range [][]WeightedEdge{
		{{From: 0, To: 1, Weight: math.MaxInt64}, {From: 1, To: 2, Weight: 1}},
		{{From: 0, To: 1, Weight: math.MinInt64}, {From: 1, To: 2, Weight: -1}},
	} {
		if total, forest, err := Kruskal(3, edges); !errors.Is(err, ErrWeightOverflow) || total != 0 || forest != nil {
			t.Fatalf("overflow result = %d, %v, %v", total, forest, err)
		}
	}
	balanced := []WeightedEdge{
		{From: 0, To: 1, Weight: math.MinInt64},
		{From: 1, To: 2, Weight: -1},
		{From: 2, To: 3, Weight: math.MaxInt64},
	}
	if total, forest, err := Kruskal(4, balanced); err != nil || total != -2 || len(forest) != 3 {
		t.Fatalf("balanced intermediate sum = %d, %v, %v; want -2", total, forest, err)
	}
}

func TestKruskalAgainstExhaustiveForests(t *testing.T) {
	rng := rand.New(rand.NewSource(19560201))
	for trial := 0; trial < 250; trial++ {
		vertexCount := rng.Intn(4) + 2
		edges := make([]WeightedEdge, 0)
		for vertex := 1; vertex < vertexCount; vertex++ {
			parent := rng.Intn(vertex)
			edges = append(edges, WeightedEdge{From: parent, To: vertex, Weight: int64(rng.Intn(41) - 20)})
		}
		for from := 0; from < vertexCount; from++ {
			for to := from + 1; to < vertexCount; to++ {
				if rng.Intn(5) == 0 {
					edges = append(edges, WeightedEdge{From: from, To: to, Weight: int64(rng.Intn(41) - 20)})
				}
			}
		}

		original := NewDisjointSet(vertexCount)
		for _, edge := range edges {
			original.Union(edge.From, edge.To)
		}
		needEdges := vertexCount - original.Components()
		want := int64(math.MaxInt64)
		for subset := 0; subset < 1<<len(edges); subset++ {
			if bitCount(subset) != needEdges {
				continue
			}
			chosen := NewDisjointSet(vertexCount)
			var weight int64
			valid := true
			for index, edge := range edges {
				if subset&(1<<index) == 0 {
					continue
				}
				if !chosen.Union(edge.From, edge.To) {
					valid = false
					break
				}
				weight += edge.Weight
			}
			if !valid || chosen.Components() != original.Components() {
				continue
			}
			if weight < want {
				want = weight
			}
		}
		got, forest, err := Kruskal(vertexCount, edges)
		if err != nil || got != want || len(forest) != needEdges {
			t.Fatalf("trial %d: forest weight=%d edges=%v err=%v, want weight=%d edges=%d; input=%v", trial, got, forest, err, want, needEdges, edges)
		}
	}
}

func weightedEdgeLess(a, b WeightedEdge) bool {
	if a.Weight != b.Weight {
		return a.Weight < b.Weight
	}
	if a.From != b.From {
		return a.From < b.From
	}
	return a.To < b.To
}

func bitCount(value int) int {
	count := 0
	for value != 0 {
		count += value & 1
		value >>= 1
	}
	return count
}
