package graph

import (
	"errors"
	"math"
	"math/rand"
	"reflect"
	"testing"
)

func TestBellmanFordWithNegativeEdgesAndPath(t *testing.T) {
	adjacency := [][]Edge{
		{{To: 1, Weight: 4}, {To: 2, Weight: 5}},
		{{To: 2, Weight: -2}, {To: 3, Weight: 4}},
		{{To: 3, Weight: 3}},
		{},
		{{To: 5, Weight: -7}},
		{{To: 4, Weight: 2}},
	}
	distance, previous, err := BellmanFord(adjacency, 0)
	if err != nil {
		t.Fatal(err)
	}
	wantDistance := []int64{0, 4, 2, 5, math.MaxInt64, math.MaxInt64}
	if !reflect.DeepEqual(distance, wantDistance) {
		t.Fatalf("distances = %v, want %v", distance, wantDistance)
	}
	path, ok := Path(distance, previous, 0, 3)
	if !ok || !reflect.DeepEqual(path, []int{0, 1, 2, 3}) {
		t.Fatalf("path = %v, %v", path, ok)
	}
	if _, ok := Path(distance, previous, 0, 5); ok {
		t.Fatal("constructed a route to an unreachable vertex")
	}
}

func TestBellmanFordDetectsOnlyReachableNegativeCycles(t *testing.T) {
	adjacency := [][]Edge{
		{{To: 1, Weight: 2}},
		{{To: 2, Weight: -3}},
		{{To: 1, Weight: 1}},
		{{To: 4, Weight: -2}},
		{{To: 3, Weight: 1}},
	}
	if distance, previous, err := BellmanFord(adjacency, 0); !errors.Is(err, ErrNegativeCycle) || distance != nil || previous != nil {
		t.Fatalf("reachable cycle result = %v, %v, %v", distance, previous, err)
	}
	disconnectedCycle := [][]Edge{
		{{To: 1, Weight: 5}},
		{},
		{{To: 3, Weight: -2}},
		{{To: 2, Weight: 1}},
	}
	if distance, _, err := BellmanFord(disconnectedCycle, 0); err != nil || !reflect.DeepEqual(distance, []int64{0, 5, math.MaxInt64, math.MaxInt64}) {
		t.Fatalf("disconnected cycle result = %v, %v", distance, err)
	}
	if _, _, err := BellmanFord([][]Edge{{{To: 0, Weight: -1}}}, 0); !errors.Is(err, ErrNegativeCycle) {
		t.Fatalf("negative self-loop error = %v", err)
	}
}

func TestBellmanFordValidationAndOverflow(t *testing.T) {
	if distance, previous, err := BellmanFord([][]Edge{{}}, -1); !errors.Is(err, ErrInvalidSource) || distance != nil || previous != nil {
		t.Fatalf("invalid source result = %v, %v, %v", distance, previous, err)
	}
	if distance, previous, err := BellmanFord([][]Edge{{{To: 1}}}, 0); !errors.Is(err, ErrInvalidEdge) || distance != nil || previous != nil {
		t.Fatalf("invalid endpoint result = %v, %v, %v", distance, previous, err)
	}
	for _, graph := range [][][]Edge{
		{{{To: 1, Weight: math.MaxInt64}}, {}},
		{{{To: 1, Weight: math.MinInt64}}, {{To: 2, Weight: -1}}, {}},
	} {
		if distance, previous, err := BellmanFord(graph, 0); !errors.Is(err, ErrDistanceOverflow) || distance != nil || previous != nil {
			t.Fatalf("overflow result = %v, %v, %v", distance, previous, err)
		}
	}
}

func TestBellmanFordAgainstFloydWarshall(t *testing.T) {
	rng := rand.New(rand.NewSource(19031958))
	const infinity int64 = math.MaxInt64 / 4
	for trial := 0; trial < 500; trial++ {
		n := rng.Intn(12) + 1
		potential := make([]int64, n)
		for vertex := range potential {
			potential[vertex] = int64(rng.Intn(101) - 50)
		}
		adjacency := make([][]Edge, n)
		allPairs := make([][]int64, n)
		for from := range allPairs {
			allPairs[from] = make([]int64, n)
			for to := range allPairs[from] {
				allPairs[from][to] = infinity
			}
			allPairs[from][from] = 0
		}
		for from := range adjacency {
			for to := range adjacency {
				if rng.Intn(5) != 0 {
					continue
				}
				weight := int64(rng.Intn(20)) + potential[to] - potential[from]
				adjacency[from] = append(adjacency[from], Edge{To: to, Weight: weight})
				if weight < allPairs[from][to] {
					allPairs[from][to] = weight
				}
			}
		}
		for via := 0; via < n; via++ {
			for from := 0; from < n; from++ {
				for to := 0; to < n; to++ {
					if allPairs[from][via] == infinity || allPairs[via][to] == infinity {
						continue
					}
					candidate := allPairs[from][via] + allPairs[via][to]
					if candidate < allPairs[from][to] {
						allPairs[from][to] = candidate
					}
				}
			}
		}
		source := rng.Intn(n)
		distance, _, err := BellmanFord(adjacency, source)
		if err != nil {
			t.Fatalf("trial %d: %v", trial, err)
		}
		for vertex := range distance {
			want := allPairs[source][vertex]
			if want == infinity {
				want = math.MaxInt64
			}
			if distance[vertex] != want {
				t.Fatalf("trial %d source %d to %d = %d, want %d; graph=%v", trial, source, vertex, distance[vertex], want, adjacency)
			}
		}
	}
}
