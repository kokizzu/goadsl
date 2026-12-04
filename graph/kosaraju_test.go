package graph

import (
	"errors"
	"math/rand"
	"testing"
)

func TestKosarajuStronglyConnectedComponentsAgainstTarjan(t *testing.T) {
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
		gotIDs, gotComponents, err := KosarajuStronglyConnectedComponents(adjacency)
		if err != nil {
			t.Fatalf("trial %d Kosaraju error: %v", trial, err)
		}
		if !validSCCPartition(gotIDs, gotComponents, wantIDs) {
			t.Fatalf("trial %d partition mismatch: got IDs=%v components=%v, want IDs=%v, adjacency=%v", trial, gotIDs, gotComponents, wantIDs, adjacency)
		}
	}
}

func TestKosarajuStronglyConnectedComponentsValidationAndDeepGraph(t *testing.T) {
	if ids, components, err := KosarajuStronglyConnectedComponents(nil); err != nil || len(ids) != 0 || len(components) != 0 {
		t.Fatalf("empty graph = %v, %v, %v", ids, components, err)
	}
	if ids, components, err := KosarajuStronglyConnectedComponents([][]int{{1}}); !errors.Is(err, ErrInvalidEdge) || ids != nil || components != nil {
		t.Fatalf("invalid edge result = %v, %v, %v", ids, components, err)
	}

	const count = 20000
	chain := make([][]int, count)
	for vertex := 0; vertex+1 < count; vertex++ {
		chain[vertex] = []int{vertex + 1}
	}
	ids, components, err := KosarajuStronglyConnectedComponents(chain)
	if err != nil || len(ids) != count || len(components) != count {
		t.Fatalf("deep chain produced %d IDs and %d components: %v", len(ids), len(components), err)
	}
	for vertex, id := range ids {
		if len(components[id]) != 1 || components[id][0] != vertex {
			t.Fatalf("deep-chain vertex %d assigned to component %d: %v", vertex, id, components[id])
		}
	}
}

func validSCCPartition(ids []int, components [][]int, expectedIDs []int) bool {
	if len(ids) != len(expectedIDs) || !sameSCCPartition(ids, expectedIDs) {
		return false
	}
	seen := make([]bool, len(ids))
	for componentID, component := range components {
		for _, vertex := range component {
			if vertex < 0 || vertex >= len(ids) || seen[vertex] || ids[vertex] != componentID {
				return false
			}
			seen[vertex] = true
		}
	}
	for _, present := range seen {
		if !present {
			return false
		}
	}
	return true
}

func sameSCCPartition(left, right []int) bool {
	if len(left) != len(right) {
		return false
	}
	leftToRight := make([]int, len(left))
	rightToLeft := make([]int, len(left))
	for index := range leftToRight {
		leftToRight[index] = -1
		rightToLeft[index] = -1
	}
	for vertex, leftID := range left {
		rightID := right[vertex]
		if leftID < 0 || leftID >= len(leftToRight) || rightID < 0 || rightID >= len(rightToLeft) {
			return false
		}
		if leftToRight[leftID] >= 0 && leftToRight[leftID] != rightID {
			return false
		}
		if rightToLeft[rightID] >= 0 && rightToLeft[rightID] != leftID {
			return false
		}
		leftToRight[leftID] = rightID
		rightToLeft[rightID] = leftID
	}
	return true
}
