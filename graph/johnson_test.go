package graph

import (
	"errors"
	"math"
	"math/rand"
	"slices"
	"testing"
)

func TestJohnsonAllPairsWithNegativeEdges(t *testing.T) {
	edges := []WeightedEdge{
		{From: 0, To: 1, Weight: -2},
		{From: 0, To: 2, Weight: 4},
		{From: 1, To: 2, Weight: 3},
		{From: 1, To: 3, Weight: 2},
		{From: 2, To: 3, Weight: -1},
		{From: 3, To: 1, Weight: 5},
	}
	got, err := Johnson(4, edges)
	if err != nil {
		t.Fatal(err)
	}
	want := [][]int64{
		{0, -2, 1, 0},
		{math.MaxInt64, 0, 3, 2},
		{math.MaxInt64, 4, 0, -1},
		{math.MaxInt64, 5, 8, 0},
	}
	if !slices.EqualFunc(got, want, func(first, second []int64) bool { return slices.Equal(first, second) }) {
		t.Fatalf("all-pairs distances = %v, want %v", got, want)
	}
	if empty, err := Johnson(0, nil); err != nil || empty == nil || len(empty) != 0 {
		t.Fatalf("empty graph = %v, %v", empty, err)
	}
}

func TestJohnsonRejectsAnyNegativeCycleAndInvalidInput(t *testing.T) {
	withDisconnectedCycle := []WeightedEdge{
		{From: 0, To: 1, Weight: 4},
		{From: 2, To: 3, Weight: -2},
		{From: 3, To: 2, Weight: 1},
	}
	if distances, err := Johnson(4, withDisconnectedCycle); !errors.Is(err, ErrNegativeCycle) || distances != nil {
		t.Fatalf("disconnected negative cycle = %v, %v", distances, err)
	}
	if distances, err := Johnson(-1, nil); !errors.Is(err, ErrInvalidVertexCount) || distances != nil {
		t.Fatalf("negative vertex count = %v, %v", distances, err)
	}
	if distances, err := Johnson(0, []WeightedEdge{{From: 0, To: 0}}); !errors.Is(err, ErrInvalidEdge) || distances != nil {
		t.Fatalf("edge in empty graph = %v, %v", distances, err)
	}
	if distances, err := Johnson(2, []WeightedEdge{{From: 0, To: 2}}); !errors.Is(err, ErrInvalidEdge) || distances != nil {
		t.Fatalf("invalid endpoint = %v, %v", distances, err)
	}
	if distances, err := Johnson(2, []WeightedEdge{{From: 0, To: 1, Weight: math.MaxInt64}}); !errors.Is(err, ErrDistanceOverflow) || distances != nil {
		t.Fatalf("unsupported distance = %v, %v", distances, err)
	}
}

func TestJohnsonAgainstFloydWarshall(t *testing.T) {
	rng := rand.New(rand.NewSource(19770113))
	const infinity int64 = math.MaxInt64 / 4
	for trial := 0; trial < 300; trial++ {
		n := rng.Intn(10) + 1
		potential := make([]int64, n)
		for vertex := range potential {
			potential[vertex] = int64(rng.Intn(101) - 50)
		}
		edges := make([]WeightedEdge, 0)
		want := make([][]int64, n)
		for from := range want {
			want[from] = make([]int64, n)
			for to := range want[from] {
				want[from][to] = infinity
			}
			want[from][from] = 0
		}
		for from := 0; from < n; from++ {
			for to := 0; to < n; to++ {
				if rng.Intn(5) != 0 {
					continue
				}
				weight := int64(rng.Intn(20)) + potential[to] - potential[from]
				edges = append(edges, WeightedEdge{From: from, To: to, Weight: weight})
				if weight < want[from][to] {
					want[from][to] = weight
				}
			}
		}
		for via := 0; via < n; via++ {
			for from := 0; from < n; from++ {
				for to := 0; to < n; to++ {
					if want[from][via] == infinity || want[via][to] == infinity {
						continue
					}
					candidate := want[from][via] + want[via][to]
					if candidate < want[from][to] {
						want[from][to] = candidate
					}
				}
			}
		}
		got, err := Johnson(n, edges)
		if err != nil {
			t.Fatalf("trial %d: %v", trial, err)
		}
		for from := range got {
			for to := range got[from] {
				if want[from][to] == infinity {
					want[from][to] = math.MaxInt64
				}
				if got[from][to] != want[from][to] {
					t.Fatalf("trial %d %d->%d = %d, want %d; edges=%v", trial, from, to, got[from][to], want[from][to], edges)
				}
			}
		}
	}
}
