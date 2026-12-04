package graph

import (
	"errors"
	"math"
	"math/rand"
	"testing"
)

func TestMinimumArborescenceContractsCycles(t *testing.T) {
	edges := []WeightedEdge{
		{From: 0, To: 1, Weight: 10},
		{From: 0, To: 2, Weight: 3},
		{From: 0, To: 2, Weight: 7},
		{From: 1, To: 2, Weight: 1},
		{From: 2, To: 1, Weight: 1},
		{From: 2, To: 3, Weight: -4},
		{From: 3, To: 2, Weight: 0},
		{From: 3, To: 0, Weight: -100},
	}
	got, err := MinimumArborescence(4, 0, edges)
	if err != nil || got.Weight != 0 {
		t.Fatalf("minimum arborescence = %+v, %v; want total weight 0", got, err)
	}
	if got.Parent[1] != 2 || got.Parent[2] != 0 || got.Parent[3] != 2 {
		t.Fatalf("parents = %v; want [root, 2, 0, 2]", got.Parent)
	}
	assertArborescenceResult(t, 4, 0, edges, got)
}

func TestMinimumArborescenceWideReducedCostAndNegativeWeights(t *testing.T) {
	edges := []WeightedEdge{
		{From: 0, To: 1, Weight: math.MaxInt64},
		{From: 1, To: 2, Weight: math.MinInt64},
		{From: 2, To: 1, Weight: math.MinInt64},
	}
	got, err := MinimumArborescence(3, 0, edges)
	if err != nil || got.Weight != -1 || got.Parent[1] != 0 || got.Parent[2] != 1 {
		t.Fatalf("wide reduced cost result = %+v, %v; want weight -1 and edges 0->1->2", got, err)
	}
	assertArborescenceResult(t, 3, 0, edges, got)
}

func TestMinimumArborescenceValidationAndOverflow(t *testing.T) {
	if got, err := MinimumArborescence(-1, 0, nil); !errors.Is(err, ErrInvalidVertexCount) || got.Parent != nil {
		t.Fatalf("negative vertex count = %+v, %v", got, err)
	}
	if got, err := MinimumArborescence(2, 2, nil); !errors.Is(err, ErrArborescenceRoot) || got.Parent != nil {
		t.Fatalf("invalid root = %+v, %v", got, err)
	}
	if got, err := MinimumArborescence(2, 0, []WeightedEdge{{From: 0, To: 2}}); !errors.Is(err, ErrInvalidEdge) || got.Parent != nil {
		t.Fatalf("invalid endpoint = %+v, %v", got, err)
	}
	if got, err := MinimumArborescence(3, 0, []WeightedEdge{{From: 0, To: 1, Weight: 1}, {From: 2, To: 2, Weight: -10}}); !errors.Is(err, ErrNoArborescence) || got.Parent != nil {
		t.Fatalf("unreachable vertex = %+v, %v", got, err)
	}
	disconnectedCycle := []WeightedEdge{{From: 1, To: 2, Weight: -2}, {From: 2, To: 1, Weight: -1}}
	if got, err := MinimumArborescence(3, 0, disconnectedCycle); !errors.Is(err, ErrNoArborescence) || got.Parent != nil {
		t.Fatalf("disconnected cycle = %+v, %v", got, err)
	}
	got, err := MinimumArborescence(1, 0, []WeightedEdge{{From: 0, To: 0, Weight: math.MinInt64}})
	if err != nil || got.Weight != 0 || len(got.Parent) != 1 || got.Parent[0] != -1 || got.ParentEdge[0] != -1 {
		t.Fatalf("single-vertex arborescence = %+v, %v", got, err)
	}
	overflow := []WeightedEdge{{From: 0, To: 1, Weight: math.MaxInt64}, {From: 1, To: 2, Weight: math.MaxInt64}}
	if got, err := MinimumArborescence(3, 0, overflow); !errors.Is(err, ErrArborescenceWeightOverflow) || got.Parent != nil {
		t.Fatalf("weight overflow = %+v, %v", got, err)
	}
}

func TestMinimumArborescenceAgainstExhaustiveChoices(t *testing.T) {
	rng := rand.New(rand.NewSource(20261204))
	for trial := 0; trial < 500; trial++ {
		vertexCount := rng.Intn(4) + 2
		root := rng.Intn(vertexCount)
		edges := make([]WeightedEdge, 0)
		for vertex := 0; vertex < vertexCount; vertex++ {
			if vertex != root {
				edges = append(edges, WeightedEdge{From: root, To: vertex, Weight: int64(rng.Intn(41) - 20)})
			}
		}
		for from := 0; from < vertexCount; from++ {
			for to := 0; to < vertexCount; to++ {
				if from == to || rng.Intn(3) != 0 {
					continue
				}
				edges = append(edges, WeightedEdge{From: from, To: to, Weight: int64(rng.Intn(41) - 20)})
				if rng.Intn(8) == 0 {
					edges = append(edges, WeightedEdge{From: from, To: to, Weight: int64(rng.Intn(41) - 20)})
				}
			}
		}

		want, possible := bruteMinimumArborescence(vertexCount, root, edges)
		got, err := MinimumArborescence(vertexCount, root, edges)
		if !possible {
			if !errors.Is(err, ErrNoArborescence) || got.Parent != nil {
				t.Fatalf("trial %d: got %+v, %v; want no arborescence; edges=%v", trial, got, err, edges)
			}
			continue
		}
		if err != nil || got.Weight != want {
			t.Fatalf("trial %d: got %+v, %v; want weight %d; edges=%v", trial, got, err, want, edges)
		}
		assertArborescenceResult(t, vertexCount, root, edges, got)
	}
}

func bruteMinimumArborescence(vertexCount, root int, edges []WeightedEdge) (int64, bool) {
	incoming := make([][]int, vertexCount)
	for edgeIndex, edge := range edges {
		if edge.From != edge.To && edge.To != root {
			incoming[edge.To] = append(incoming[edge.To], edgeIndex)
		}
	}
	for vertex := range incoming {
		if vertex != root && len(incoming[vertex]) == 0 {
			return 0, false
		}
	}
	selected := make([]int, vertexCount)
	for vertex := range selected {
		selected[vertex] = -1
	}
	best := int64(math.MaxInt64)
	found := false
	var choose func(int)
	choose = func(vertex int) {
		for vertex < vertexCount && vertex == root {
			vertex++
		}
		if vertex == vertexCount {
			for start := 0; start < vertexCount; start++ {
				seen := make([]bool, vertexCount)
				current := start
				for current != root && !seen[current] {
					seen[current] = true
					current = edges[selected[current]].From
				}
				if current != root {
					return
				}
			}
			var weight int64
			for _, edgeIndex := range selected {
				if edgeIndex >= 0 {
					weight += edges[edgeIndex].Weight
				}
			}
			if !found || weight < best {
				best, found = weight, true
			}
			return
		}
		for _, edgeIndex := range incoming[vertex] {
			selected[vertex] = edgeIndex
			choose(vertex + 1)
		}
	}
	choose(0)
	return best, found
}

func assertArborescenceResult(t *testing.T, vertexCount, root int, edges []WeightedEdge, got Arborescence) {
	t.Helper()
	if got.Root != root || len(got.Parent) != vertexCount || len(got.ParentEdge) != vertexCount || got.Parent[root] != -1 || got.ParentEdge[root] != -1 {
		t.Fatalf("invalid arborescence shape: %+v", got)
	}
	var weight int64
	for vertex := 0; vertex < vertexCount; vertex++ {
		if vertex == root {
			continue
		}
		edgeIndex := got.ParentEdge[vertex]
		if edgeIndex < 0 || edgeIndex >= len(edges) || edges[edgeIndex].From != got.Parent[vertex] || edges[edgeIndex].To != vertex {
			t.Fatalf("vertex %d has invalid parent edge %d in %+v", vertex, edgeIndex, got)
		}
		weight += edges[edgeIndex].Weight
		current := vertex
		for steps := 0; current != root && steps < vertexCount; steps++ {
			current = got.Parent[current]
		}
		if current != root {
			t.Fatalf("vertex %d does not reach root in %+v", vertex, got)
		}
	}
	if weight != got.Weight {
		t.Fatalf("reported weight %d, selected edges weigh %d", got.Weight, weight)
	}
}
