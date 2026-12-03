package graph

import (
	"errors"
	"math"
	"math/rand"
	"testing"
)

func TestFloydWarshallDenseGraphAndParallelEdges(t *testing.T) {
	edges := []WeightedEdge{
		{From: 0, To: 1, Weight: 3},
		{From: 0, To: 2, Weight: 10},
		{From: 0, To: 2, Weight: 7},
		{From: 0, To: 0, Weight: 5},
		{From: 1, To: 2, Weight: -2},
		{From: 2, To: 3, Weight: 1},
		{From: 3, To: 1, Weight: 4},
	}
	got, err := FloydWarshall(5, edges)
	if err != nil {
		t.Fatal(err)
	}
	want := [][]int64{
		{0, 3, 1, 2, math.MaxInt64},
		{math.MaxInt64, 0, -2, -1, math.MaxInt64},
		{math.MaxInt64, 5, 0, 1, math.MaxInt64},
		{math.MaxInt64, 4, 2, 0, math.MaxInt64},
		{math.MaxInt64, math.MaxInt64, math.MaxInt64, math.MaxInt64, 0},
	}
	if !equalDistanceMatrices(got, want) {
		t.Fatalf("all-pairs distances = %v, want %v", got, want)
	}
	if empty, err := FloydWarshall(0, nil); err != nil || empty == nil || len(empty) != 0 {
		t.Fatalf("empty graph = %v, %v", empty, err)
	}
}

func TestFloydWarshallAgainstRepeatedBellmanFord(t *testing.T) {
	rng := rand.New(rand.NewSource(97131))
	for trial := 0; trial < 300; trial++ {
		n := rng.Intn(9) + 1
		potential := make([]int64, n)
		for vertex := range potential {
			potential[vertex] = int64(rng.Intn(61) - 30)
		}
		adjacency := make([][]Edge, n)
		edges := make([]WeightedEdge, 0)
		for from := 0; from < n; from++ {
			for to := 0; to < n; to++ {
				if rng.Intn(5) != 0 {
					continue
				}
				weight := int64(rng.Intn(21)) + potential[to] - potential[from]
				adjacency[from] = append(adjacency[from], Edge{To: to, Weight: weight})
				edges = append(edges, WeightedEdge{From: from, To: to, Weight: weight})
				if rng.Intn(17) == 0 {
					duplicateWeight := int64(rng.Intn(21)) + potential[to] - potential[from]
					adjacency[from] = append(adjacency[from], Edge{To: to, Weight: duplicateWeight})
					edges = append(edges, WeightedEdge{From: from, To: to, Weight: duplicateWeight})
				}
			}
		}

		want := make([][]int64, n)
		for source := 0; source < n; source++ {
			distance, _, err := BellmanFord(adjacency, source)
			if err != nil {
				t.Fatalf("trial %d source %d reference: %v", trial, source, err)
			}
			want[source] = distance
		}
		got, err := FloydWarshall(n, edges)
		if err != nil {
			t.Fatalf("trial %d: %v", trial, err)
		}
		if !equalDistanceMatrices(got, want) {
			t.Fatalf("trial %d: Floyd-Warshall = %v, want %v; edges=%v", trial, got, want, edges)
		}
	}
}

func TestFloydWarshallRejectsCyclesInvalidEdgesAndOverflow(t *testing.T) {
	disconnectedNegativeCycle := []WeightedEdge{
		{From: 0, To: 1, Weight: 4},
		{From: 2, To: 3, Weight: -2},
		{From: 3, To: 2, Weight: 1},
	}
	if distances, err := FloydWarshall(4, disconnectedNegativeCycle); !errors.Is(err, ErrNegativeCycle) || distances != nil {
		t.Fatalf("disconnected negative cycle = %v, %v", distances, err)
	}
	if distances, err := FloydWarshall(-1, nil); !errors.Is(err, ErrInvalidVertexCount) || distances != nil {
		t.Fatalf("negative vertex count = %v, %v", distances, err)
	}
	if distances, err := FloydWarshall(0, []WeightedEdge{{From: 0, To: 0}}); !errors.Is(err, ErrInvalidEdge) || distances != nil {
		t.Fatalf("edge in empty graph = %v, %v", distances, err)
	}
	if distances, err := FloydWarshall(2, []WeightedEdge{{From: 0, To: 2}}); !errors.Is(err, ErrInvalidEdge) || distances != nil {
		t.Fatalf("invalid endpoint = %v, %v", distances, err)
	}
	for _, test := range []struct {
		name  string
		edges []WeightedEdge
	}{
		{name: "sentinel edge", edges: []WeightedEdge{{From: 0, To: 1, Weight: math.MaxInt64}}},
		{name: "exact sentinel path", edges: []WeightedEdge{{From: 0, To: 1, Weight: math.MaxInt64 - 1}, {From: 1, To: 2, Weight: 1}}},
		{name: "positive overflow", edges: []WeightedEdge{{From: 0, To: 1, Weight: math.MaxInt64 - 1}, {From: 1, To: 2, Weight: 4}}},
		{name: "negative overflow", edges: []WeightedEdge{{From: 0, To: 1, Weight: math.MinInt64}, {From: 1, To: 2, Weight: -1}}},
	} {
		t.Run(test.name, func(t *testing.T) {
			if distances, err := FloydWarshall(3, test.edges); !errors.Is(err, ErrDistanceOverflow) || distances != nil {
				t.Fatalf("overflow = %v, %v", distances, err)
			}
		})
	}
	if distances, err := FloydWarshall(1, []WeightedEdge{{From: 0, To: 0, Weight: -1}}); !errors.Is(err, ErrNegativeCycle) || distances != nil {
		t.Fatalf("negative self-loop = %v, %v", distances, err)
	}
}

func equalDistanceMatrices(a, b [][]int64) bool {
	if len(a) != len(b) {
		return false
	}
	for row := range a {
		if len(a[row]) != len(b[row]) {
			return false
		}
		for column := range a[row] {
			if a[row][column] != b[row][column] {
				return false
			}
		}
	}
	return true
}
