package graph

import (
	"errors"
	"math/rand"
	"testing"
)

func TestTopologicalSort(t *testing.T) {
	adjacency := [][]int{{2, 3}, {3, 4}, {5}, {5}, {5}, {}}
	order, err := TopologicalSort(adjacency)
	if err != nil {
		t.Fatalf("TopologicalSort() error = %v", err)
	}
	assertTopologicalOrder(t, adjacency, order)
	if want := []int{0, 1, 2, 3, 4, 5}; !equalInts(order, want) {
		t.Fatalf("TopologicalSort() = %v, want deterministic order %v", order, want)
	}

	if order, err := TopologicalSort(nil); err != nil || len(order) != 0 {
		t.Fatalf("empty graph = %v, %v; want empty order", order, err)
	}
	if order, err := TopologicalSort([][]int{{1, 1}, {}}); err != nil || !equalInts(order, []int{0, 1}) {
		t.Fatalf("duplicate edges = %v, %v; want [0 1]", order, err)
	}
}

func TestTopologicalSortValidation(t *testing.T) {
	for _, adjacency := range [][][]int{{{-1}}, {{1}}} {
		if order, err := TopologicalSort(adjacency); !errors.Is(err, ErrInvalidEdge) || order != nil {
			t.Fatalf("invalid endpoint result = %v, %v; want nil, ErrInvalidEdge", order, err)
		}
	}
	for _, adjacency := range [][][]int{
		{{1}, {0}},
		{{0}},
		{{1}, {2}, {1}, {}},
	} {
		if order, err := TopologicalSort(adjacency); !errors.Is(err, ErrDirectedCycle) || order != nil {
			t.Fatalf("cyclic graph result = %v, %v; want nil, ErrDirectedCycle", order, err)
		}
	}
}

func TestTopologicalSortAgainstRandomDAGs(t *testing.T) {
	rng := rand.New(rand.NewSource(19621101))
	for trial := 0; trial < 500; trial++ {
		vertexCount := rng.Intn(9)
		adjacency := make([][]int, vertexCount)
		for from := 0; from < vertexCount; from++ {
			for to := from + 1; to < vertexCount; to++ {
				if rng.Intn(4) == 0 {
					adjacency[from] = append(adjacency[from], to)
					if rng.Intn(12) == 0 {
						adjacency[from] = append(adjacency[from], to)
					}
				}
			}
		}
		order, err := TopologicalSort(adjacency)
		if err != nil {
			t.Fatalf("trial %d: TopologicalSort() error = %v; graph=%v", trial, err, adjacency)
		}
		assertTopologicalOrder(t, adjacency, order)
	}
}

func assertTopologicalOrder(t *testing.T, adjacency [][]int, order []int) {
	t.Helper()
	if len(order) != len(adjacency) {
		t.Fatalf("order length = %d, want %d: %v", len(order), len(adjacency), order)
	}
	position := make([]int, len(order))
	for vertex := range position {
		position[vertex] = -1
	}
	for index, vertex := range order {
		if vertex < 0 || vertex >= len(order) || position[vertex] != -1 {
			t.Fatalf("order is not a vertex permutation: %v", order)
		}
		position[vertex] = index
	}
	for from, neighbors := range adjacency {
		for _, to := range neighbors {
			if position[from] >= position[to] {
				t.Fatalf("edge %d->%d violates order %v", from, to, order)
			}
		}
	}
}

func equalInts(a, b []int) bool {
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
