package graph

import (
	"errors"
	"math/bits"
	"math/rand"
	"testing"
)

func TestEdmondsMaximumMatchingGeneralGraph(t *testing.T) {
	// The triangle forces a blossom contraction before the external path can
	// expose a perfect matching.
	edges := []UndirectedEdge{
		{From: 0, To: 1}, {From: 1, To: 2}, {From: 2, To: 0},
		{From: 0, To: 3}, {From: 3, To: 4}, {From: 3, To: 5}, {From: 4, To: 5},
	}
	size, partner, err := EdmondsMaximumMatching(6, edges)
	if err != nil || size != 3 {
		t.Fatalf("general matching = %d, %v, %v; want a perfect matching", size, partner, err)
	}
	assertGeneralMatching(t, 6, edges, size, partner)

	triangle := []UndirectedEdge{{From: 0, To: 1}, {From: 1, To: 2}, {From: 2, To: 0}}
	size, partner, err = EdmondsMaximumMatching(3, triangle)
	if err != nil || size != 1 {
		t.Fatalf("odd-cycle matching = %d, %v, %v; want 1", size, partner, err)
	}
	assertGeneralMatching(t, 3, triangle, size, partner)

	withLoopsAndParallelEdges := []UndirectedEdge{
		{From: 0, To: 0}, {From: 0, To: 1}, {From: 0, To: 1}, {From: 2, To: 3},
	}
	size, partner, err = EdmondsMaximumMatching(4, withLoopsAndParallelEdges)
	if err != nil || size != 2 {
		t.Fatalf("loop/parallel matching = %d, %v, %v", size, partner, err)
	}
	assertGeneralMatching(t, 4, withLoopsAndParallelEdges, size, partner)

	if size, partner, err = EdmondsMaximumMatching(0, nil); err != nil || size != 0 || len(partner) != 0 {
		t.Fatalf("empty graph matching = %d, %v, %v", size, partner, err)
	}
}

func TestEdmondsMaximumMatchingValidation(t *testing.T) {
	if size, partner, err := EdmondsMaximumMatching(-1, nil); !errors.Is(err, ErrInvalidVertexCount) || size != 0 || partner != nil {
		t.Fatalf("negative vertex count = %d, %v, %v", size, partner, err)
	}
	if size, partner, err := EdmondsMaximumMatching(2, []UndirectedEdge{{From: 0, To: 2}}); !errors.Is(err, ErrInvalidEdge) || size != 0 || partner != nil {
		t.Fatalf("invalid endpoint = %d, %v, %v", size, partner, err)
	}
}

func TestEdmondsMaximumMatchingAgainstExhaustiveMatchings(t *testing.T) {
	rng := rand.New(rand.NewSource(19650501))
	for trial := 0; trial < 500; trial++ {
		vertexCount := rng.Intn(9) + 2
		edges := make([]UndirectedEdge, 0)
		adjacency := make([][]int, vertexCount)
		for first := 0; first < vertexCount; first++ {
			if rng.Intn(6) == 0 {
				edges = append(edges, UndirectedEdge{From: first, To: first})
			}
			for second := first + 1; second < vertexCount; second++ {
				if rng.Intn(3) != 0 {
					continue
				}
				edges = append(edges, UndirectedEdge{From: first, To: second})
				adjacency[first] = append(adjacency[first], second)
				adjacency[second] = append(adjacency[second], first)
				if rng.Intn(10) == 0 {
					edges = append(edges, UndirectedEdge{From: first, To: second})
				}
			}
		}

		want := bruteGeneralMatching((uint64(1)<<vertexCount)-1, adjacency, make(map[uint64]int))
		got, partner, err := EdmondsMaximumMatching(vertexCount, edges)
		if err != nil || got != want {
			t.Fatalf("trial %d: matching = %d, %v; want %d; graph=%v", trial, got, err, want, edges)
		}
		assertGeneralMatching(t, vertexCount, edges, got, partner)
	}
}

func bruteGeneralMatching(remaining uint64, adjacency [][]int, memo map[uint64]int) int {
	if remaining == 0 {
		return 0
	}
	if best, exists := memo[remaining]; exists {
		return best
	}
	first := bits.TrailingZeros64(remaining)
	withoutFirst := remaining &^ (uint64(1) << first)
	best := bruteGeneralMatching(withoutFirst, adjacency, memo)
	for _, neighbor := range adjacency[first] {
		neighborBit := uint64(1) << neighbor
		if withoutFirst&neighborBit == 0 {
			continue
		}
		if matched := 1 + bruteGeneralMatching(withoutFirst&^neighborBit, adjacency, memo); matched > best {
			best = matched
		}
	}
	memo[remaining] = best
	return best
}

func assertGeneralMatching(t *testing.T, vertexCount int, edges []UndirectedEdge, size int, partner []int) {
	t.Helper()
	if len(partner) != vertexCount {
		t.Fatalf("partner length = %d, want %d", len(partner), vertexCount)
	}
	count := 0
	for vertex, matched := range partner {
		if matched < 0 {
			continue
		}
		if matched >= vertexCount || matched == vertex || partner[matched] != vertex {
			t.Fatalf("invalid partner array: %v", partner)
		}
		if vertex < matched {
			count++
			found := false
			for _, edge := range edges {
				if edge.From == vertex && edge.To == matched || edge.From == matched && edge.To == vertex {
					found = true
					break
				}
			}
			if !found {
				t.Fatalf("matched pair %d-%d is not an edge", vertex, matched)
			}
		}
	}
	if count != size {
		t.Fatalf("matching contains %d pairs, reported size %d: %v", count, size, partner)
	}
}
