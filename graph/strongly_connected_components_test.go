package graph

import (
	"errors"
	"math/rand"
	"testing"
)

func TestStronglyConnectedComponentsGroupsAndOrder(t *testing.T) {
	adjacency := [][]int{
		{1},
		{2},
		{0, 3},
		{4},
		{5},
		{3, 6},
		{7},
		{6},
		nil,
	}
	ids, components, err := StronglyConnectedComponents(adjacency)
	if err != nil {
		t.Fatal(err)
	}
	if len(ids) != len(adjacency) || len(components) != 4 {
		t.Fatalf("got %d IDs and %d components", len(ids), len(components))
	}
	for _, group := range [][]int{{0, 1, 2}, {3, 4, 5}, {6, 7}, {8}} {
		id := ids[group[0]]
		for _, vertex := range group {
			if ids[vertex] != id {
				t.Fatalf("expected vertices %v to share a component, IDs=%v", group, ids)
			}
		}
	}
	for _, pair := range [][2]int{{0, 3}, {3, 6}, {0, 8}, {6, 8}} {
		if ids[pair[0]] == ids[pair[1]] {
			t.Fatalf("vertices %d and %d incorrectly share a component", pair[0], pair[1])
		}
	}
	seen := make([]bool, len(adjacency))
	for id, group := range components {
		for _, vertex := range group {
			if vertex < 0 || vertex >= len(seen) || seen[vertex] || ids[vertex] != id {
				t.Fatalf("component %d contains invalid, duplicate, or mismatched vertex %d", id, vertex)
			}
			seen[vertex] = true
		}
	}
	for vertex, present := range seen {
		if !present {
			t.Fatalf("vertex %d missing from components", vertex)
		}
	}
}

func TestStronglyConnectedComponentsAgainstReachability(t *testing.T) {
	rng := rand.New(rand.NewSource(58213))
	for trial := 0; trial < 500; trial++ {
		n := rng.Intn(18)
		adjacency := make([][]int, n)
		for from := range adjacency {
			for to := 0; to < n; to++ {
				if rng.Intn(7) == 0 {
					adjacency[from] = append(adjacency[from], to)
					if rng.Intn(13) == 0 {
						adjacency[from] = append(adjacency[from], to)
					}
				}
			}
		}
		ids, components, err := StronglyConnectedComponents(adjacency)
		if err != nil {
			t.Fatalf("trial %d: %v", trial, err)
		}
		if len(ids) != n {
			t.Fatalf("trial %d returned %d IDs for %d vertices", trial, len(ids), n)
		}
		reachable := make([][]bool, n)
		for vertex := range reachable {
			reachable[vertex] = make([]bool, n)
			reachable[vertex][vertex] = true
			for _, neighbor := range adjacency[vertex] {
				reachable[vertex][neighbor] = true
			}
		}
		for via := 0; via < n; via++ {
			for from := 0; from < n; from++ {
				for to := 0; to < n; to++ {
					reachable[from][to] = reachable[from][to] || reachable[from][via] && reachable[via][to]
				}
			}
		}
		for from := 0; from < n; from++ {
			for to := 0; to < n; to++ {
				wantSame := reachable[from][to] && reachable[to][from]
				if gotSame := ids[from] == ids[to]; gotSame != wantSame {
					t.Fatalf("trial %d vertices %d and %d same=%v, want %v; adjacency=%v IDs=%v", trial, from, to, gotSame, wantSame, adjacency, ids)
				}
			}
		}
		seen := make([]bool, n)
		for id, group := range components {
			for _, vertex := range group {
				if vertex < 0 || vertex >= n || seen[vertex] || ids[vertex] != id {
					t.Fatalf("trial %d component %d has invalid vertex %d", trial, id, vertex)
				}
				seen[vertex] = true
			}
		}
		for vertex, present := range seen {
			if !present {
				t.Fatalf("trial %d omitted vertex %d", trial, vertex)
			}
		}
	}
}

func TestStronglyConnectedComponentsValidationAndDeepGraph(t *testing.T) {
	if ids, groups, err := StronglyConnectedComponents(nil); err != nil || len(ids) != 0 || len(groups) != 0 {
		t.Fatalf("empty graph = %v, %v, %v", ids, groups, err)
	}
	if ids, groups, err := StronglyConnectedComponents([][]int{{1}}); !errors.Is(err, ErrInvalidEdge) || ids != nil || groups != nil {
		t.Fatalf("invalid edge result = %v, %v, %v", ids, groups, err)
	}
	const count = 20000
	chain := make([][]int, count)
	for vertex := 0; vertex+1 < count; vertex++ {
		chain[vertex] = []int{vertex + 1}
	}
	ids, groups, err := StronglyConnectedComponents(chain)
	if err != nil {
		t.Fatal(err)
	}
	if len(groups) != count || len(ids) != count {
		t.Fatalf("deep chain produced %d components and %d IDs", len(groups), len(ids))
	}
	for vertex := range ids {
		if len(groups[ids[vertex]]) != 1 {
			t.Fatalf("deep-chain vertex %d assigned to non-singleton component", vertex)
		}
	}
}
