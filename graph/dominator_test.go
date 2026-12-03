package graph

import (
	"errors"
	"math/rand"
	"testing"
)

func TestImmediateDominatorsKnownFlowGraph(t *testing.T) {
	adjacency := [][]int{
		{1, 2},
		{3},
		{3},
		{4, 5},
		{6},
		{6},
		{3, 7},
		nil,
		{8},
	}
	got, err := ImmediateDominators(adjacency, 0)
	if err != nil {
		t.Fatal(err)
	}
	want := []int{0, 0, 0, 0, 3, 3, 3, 6, -1}
	if !equalDominatorSlices(got, want) {
		t.Fatalf("immediate dominators = %v, want %v", got, want)
	}
}

func TestImmediateDominatorsAgainstFixedPointOracle(t *testing.T) {
	rng := rand.New(rand.NewSource(77341))
	for trial := 0; trial < 500; trial++ {
		n := 1 + rng.Intn(11)
		adjacency := make([][]int, n)
		for from := range adjacency {
			for to := 0; to < n; to++ {
				if rng.Intn(5) == 0 {
					adjacency[from] = append(adjacency[from], to)
					if rng.Intn(9) == 0 {
						adjacency[from] = append(adjacency[from], to)
					}
				}
			}
		}
		root := rng.Intn(n)
		got, err := ImmediateDominators(adjacency, root)
		if err != nil {
			t.Fatalf("trial %d: %v", trial, err)
		}
		want := referenceImmediateDominators(adjacency, root)
		if !equalDominatorSlices(got, want) {
			t.Fatalf("trial %d root %d: idom=%v, want %v; adjacency=%v", trial, root, got, want, adjacency)
		}
	}
}

func TestImmediateDominatorsValidationAndDeepFlowGraph(t *testing.T) {
	if idom, err := ImmediateDominators(nil, 0); !errors.Is(err, ErrInvalidRoot) || idom != nil {
		t.Fatalf("empty graph result = %v, %v", idom, err)
	}
	if idom, err := ImmediateDominators([][]int{{}}, -1); !errors.Is(err, ErrInvalidRoot) || idom != nil {
		t.Fatalf("negative root result = %v, %v", idom, err)
	}
	if idom, err := ImmediateDominators([][]int{{}, {2}}, 0); !errors.Is(err, ErrInvalidEdge) || idom != nil {
		t.Fatalf("invalid endpoint result = %v, %v", idom, err)
	}

	const count = 20000
	chain := make([][]int, count)
	for vertex := 0; vertex+1 < count; vertex++ {
		chain[vertex] = []int{vertex + 1}
	}
	idom, err := ImmediateDominators(chain, 0)
	if err != nil {
		t.Fatal(err)
	}
	if len(idom) != count || idom[0] != 0 {
		t.Fatalf("deep flow graph returned %d dominators with root %d", len(idom), idom[0])
	}
	for vertex := 1; vertex < count; vertex++ {
		if idom[vertex] != vertex-1 {
			t.Fatalf("idom[%d] = %d, want %d", vertex, idom[vertex], vertex-1)
		}
	}
}

func referenceImmediateDominators(adjacency [][]int, root int) []int {
	n := len(adjacency)
	reachable := make([]bool, n)
	reachable[root] = true
	queue := []int{root}
	for head := 0; head < len(queue); head++ {
		for _, neighbor := range adjacency[queue[head]] {
			if !reachable[neighbor] {
				reachable[neighbor] = true
				queue = append(queue, neighbor)
			}
		}
	}

	dominates := make([][]bool, n)
	for vertex := range adjacency {
		dominates[vertex] = make([]bool, n)
		if reachable[vertex] {
			for candidate, isReachable := range reachable {
				dominates[vertex][candidate] = isReachable
			}
		}
	}
	for vertex := range dominates[root] {
		dominates[root][vertex] = vertex == root
	}
	for changed := true; changed; {
		changed = false
		for vertex := range adjacency {
			if !reachable[vertex] || vertex == root {
				continue
			}
			var next []bool
			first := true
			for predecessor := range adjacency {
				if !reachable[predecessor] {
					continue
				}
				for _, neighbor := range adjacency[predecessor] {
					if neighbor != vertex {
						continue
					}
					if first {
						next = append([]bool(nil), dominates[predecessor]...)
						first = false
					} else {
						for candidate := range next {
							next[candidate] = next[candidate] && dominates[predecessor][candidate]
						}
					}
					break
				}
			}
			next[vertex] = true
			for candidate := range next {
				if next[candidate] != dominates[vertex][candidate] {
					dominates[vertex] = next
					changed = true
					break
				}
			}
		}
	}

	idom := make([]int, n)
	for vertex := range idom {
		idom[vertex] = -1
	}
	idom[root] = root
	for vertex := range adjacency {
		if !reachable[vertex] || vertex == root {
			continue
		}
		for candidate := range dominates[vertex] {
			if !dominates[vertex][candidate] || candidate == vertex {
				continue
			}
			if idom[vertex] < 0 || countDominators(dominates, candidate) > countDominators(dominates, idom[vertex]) {
				idom[vertex] = candidate
			}
		}
	}
	return idom
}

func countDominators(dominates [][]bool, vertex int) int {
	count := 0
	for _, dominatesVertex := range dominates[vertex] {
		if dominatesVertex {
			count++
		}
	}
	return count
}

func equalDominatorSlices(a, b []int) bool {
	if len(a) != len(b) {
		return false
	}
	for i := range a {
		if a[i] != b[i] {
			return false
		}
	}
	return true
}
