package graph

import (
	"errors"
	"math/rand"
	"testing"
)

func TestHopcroftKarpMaximumMatching(t *testing.T) {
	adjacency := [][]int{{0, 1}, {0}, {1, 2}, {2, 3}, {2, 4}}
	size, leftMatch, rightMatch, err := HopcroftKarp(adjacency, 5)
	if err != nil || size != 5 {
		t.Fatalf("matching size = %d, %v; want 5", size, err)
	}
	assertMatching(t, adjacency, 5, size, leftMatch, rightMatch)

	// The second left vertex can only use 0, forcing the first to reroute to 1.
	size, leftMatch, rightMatch, err = HopcroftKarp([][]int{{0, 1}, {0}}, 2)
	if err != nil || size != 2 || leftMatch[0] != 1 || leftMatch[1] != 0 {
		t.Fatalf("rerouted matching = %d, %v, %v, %v", size, leftMatch, rightMatch, err)
	}
	assertMatching(t, [][]int{{0, 1}, {0}}, 2, size, leftMatch, rightMatch)

	if size, leftMatch, rightMatch, err := HopcroftKarp(nil, 0); err != nil || size != 0 || len(leftMatch) != 0 || len(rightMatch) != 0 {
		t.Fatalf("empty matching = %d, %v, %v, %v", size, leftMatch, rightMatch, err)
	}

	const pathSize = 512
	longPath := make([][]int, pathSize)
	for left := 0; left < pathSize-1; left++ {
		longPath[left] = []int{left, left + 1}
	}
	longPath[pathSize-1] = []int{0}
	size, leftMatch, rightMatch, err = HopcroftKarp(longPath, pathSize)
	if err != nil || size != pathSize {
		t.Fatalf("long augmenting path matching = %d, %v; want %d", size, err, pathSize)
	}
	assertMatching(t, longPath, pathSize, size, leftMatch, rightMatch)
}

func TestHopcroftKarpValidation(t *testing.T) {
	if size, leftMatch, rightMatch, err := HopcroftKarp(nil, -1); !errors.Is(err, ErrInvalidVertexCount) || size != 0 || leftMatch != nil || rightMatch != nil {
		t.Fatalf("negative right count = %d, %v, %v, %v", size, leftMatch, rightMatch, err)
	}
	for _, adjacency := range [][][]int{{{-1}}, {{1}}} {
		if size, leftMatch, rightMatch, err := HopcroftKarp(adjacency, 1); !errors.Is(err, ErrInvalidEdge) || size != 0 || leftMatch != nil || rightMatch != nil {
			t.Fatalf("invalid neighbor = %d, %v, %v, %v", size, leftMatch, rightMatch, err)
		}
	}
}

func TestHopcroftKarpAgainstExhaustiveMatching(t *testing.T) {
	rng := rand.New(rand.NewSource(19731201))
	for trial := 0; trial < 500; trial++ {
		leftCount := rng.Intn(8)
		rightCount := rng.Intn(9)
		adjacency := make([][]int, leftCount)
		for left := range adjacency {
			for right := 0; right < rightCount; right++ {
				if rng.Intn(3) == 0 {
					adjacency[left] = append(adjacency[left], right)
					if rng.Intn(12) == 0 {
						adjacency[left] = append(adjacency[left], right)
					}
				}
			}
		}
		want := bruteBipartiteMatching(adjacency, rightCount, 0, 0)
		got, leftMatch, rightMatch, err := HopcroftKarp(adjacency, rightCount)
		if err != nil || got != want {
			t.Fatalf("trial %d: matching = %d, %v; want %d; graph=%v", trial, got, err, want, adjacency)
		}
		assertMatching(t, adjacency, rightCount, got, leftMatch, rightMatch)
	}
}

func bruteBipartiteMatching(adjacency [][]int, rightCount, left int, used uint64) int {
	if left == len(adjacency) {
		return 0
	}
	best := bruteBipartiteMatching(adjacency, rightCount, left+1, used)
	for _, right := range adjacency[left] {
		if right >= rightCount || used&(uint64(1)<<right) != 0 {
			continue
		}
		if matched := 1 + bruteBipartiteMatching(adjacency, rightCount, left+1, used|(uint64(1)<<right)); matched > best {
			best = matched
		}
	}
	return best
}

func assertMatching(t *testing.T, adjacency [][]int, rightCount, size int, leftMatch, rightMatch []int) {
	t.Helper()
	if len(leftMatch) != len(adjacency) || len(rightMatch) != rightCount {
		t.Fatalf("match lengths = %d/%d, want %d/%d", len(leftMatch), len(rightMatch), len(adjacency), rightCount)
	}
	count := 0
	for left, right := range leftMatch {
		if right == -1 {
			continue
		}
		count++
		if right < 0 || right >= rightCount || rightMatch[right] != left {
			t.Fatalf("inconsistent match for left %d: %v / %v", left, leftMatch, rightMatch)
		}
		found := false
		for _, neighbor := range adjacency[left] {
			if neighbor == right {
				found = true
				break
			}
		}
		if !found {
			t.Fatalf("matched pair %d-%d is not an edge", left, right)
		}
	}
	if count != size {
		t.Fatalf("match count = %d, reported size %d", count, size)
	}
	for right, left := range rightMatch {
		if left >= 0 && (left >= len(leftMatch) || leftMatch[left] != right) {
			t.Fatalf("inconsistent reverse match for right %d: %v / %v", right, leftMatch, rightMatch)
		}
	}
}
