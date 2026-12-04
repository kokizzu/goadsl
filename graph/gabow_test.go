package graph

import (
	"errors"
	"math/rand"
	"testing"
)

func TestGabowStronglyConnectedComponentsAgainstTarjan(t *testing.T) {
	rng := rand.New(rand.NewSource(20261205))
	for trial := 0; trial < 500; trial++ {
		n := rng.Intn(20)
		adjacency := make([][]int, n)
		for from := range adjacency {
			for to := 0; to < n; to++ {
				if rng.Intn(6) == 0 {
					adjacency[from] = append(adjacency[from], to)
					if rng.Intn(11) == 0 {
						adjacency[from] = append(adjacency[from], to)
					}
				}
			}
		}

		wantIDs, _, err := StronglyConnectedComponents(adjacency)
		if err != nil {
			t.Fatalf("trial %d Tarjan error: %v", trial, err)
		}
		gotIDs, gotComponents, err := GabowStronglyConnectedComponents(adjacency)
		if err != nil {
			t.Fatalf("trial %d Gabow error: %v", trial, err)
		}
		if !validSCCPartition(gotIDs, gotComponents, wantIDs) {
			t.Fatalf("trial %d partition mismatch: got IDs=%v components=%v, want IDs=%v, adjacency=%v", trial, gotIDs, gotComponents, wantIDs, adjacency)
		}
	}
}

func TestGabowStronglyConnectedComponentsValidationAndDeepGraph(t *testing.T) {
	if ids, components, err := GabowStronglyConnectedComponents(nil); err != nil || len(ids) != 0 || len(components) != 0 {
		t.Fatalf("empty graph = %v, %v, %v", ids, components, err)
	}
	if ids, components, err := GabowStronglyConnectedComponents([][]int{{1}}); !errors.Is(err, ErrInvalidEdge) || ids != nil || components != nil {
		t.Fatalf("invalid edge result = %v, %v, %v", ids, components, err)
	}

	const count = 20000
	chain := make([][]int, count)
	for vertex := 0; vertex+1 < count; vertex++ {
		chain[vertex] = []int{vertex + 1}
	}
	ids, components, err := GabowStronglyConnectedComponents(chain)
	if err != nil || len(ids) != count || len(components) != count {
		t.Fatalf("deep chain produced %d IDs and %d components: %v", len(ids), len(components), err)
	}
	for vertex, id := range ids {
		if len(components[id]) != 1 || components[id][0] != vertex {
			t.Fatalf("deep-chain vertex %d assigned to component %d: %v", vertex, id, components[id])
		}
	}
}
