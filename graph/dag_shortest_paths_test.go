package graph

import (
	"errors"
	"math"
	"math/rand"
	"slices"
	"testing"
)

func TestDAGShortestPathsWithNegativeEdges(t *testing.T) {
	adjacency := [][]Edge{
		{{To: 1, Weight: 2}, {To: 2, Weight: 5}},
		{{To: 2, Weight: -4}, {To: 3, Weight: 6}},
		{{To: 3, Weight: 1}},
		{},
		{{To: 5, Weight: -7}},
		{},
	}
	distance, previous, err := DAGShortestPaths(adjacency, 0)
	if err != nil {
		t.Fatal(err)
	}
	if !slices.Equal(distance, []int64{0, 2, -2, -1, math.MaxInt64, math.MaxInt64}) {
		t.Fatalf("distances = %v", distance)
	}
	if previous[3] != 2 || previous[4] != -1 || previous[5] != -1 {
		t.Fatalf("predecessors = %v", previous)
	}
	path, ok := Path(distance, previous, 0, 3)
	if !ok || !slices.Equal(path, []int{0, 1, 2, 3}) {
		t.Fatalf("path to 3 = %v, %v", path, ok)
	}
}

func TestDAGShortestPathsAgainstBellmanFord(t *testing.T) {
	rng := rand.New(rand.NewSource(19721203))
	for trial := 0; trial < 500; trial++ {
		vertexCount := rng.Intn(31) + 1
		adjacency := make([][]Edge, vertexCount)
		for from := 0; from < vertexCount; from++ {
			for to := from + 1; to < vertexCount; to++ {
				if rng.Intn(4) == 0 {
					adjacency[from] = append(adjacency[from], Edge{To: to, Weight: int64(rng.Intn(81) - 40)})
				}
				if rng.Intn(40) == 0 {
					adjacency[from] = append(adjacency[from], Edge{To: to, Weight: int64(rng.Intn(81) - 40)})
				}
			}
		}
		source := rng.Intn(vertexCount)
		got, previous, err := DAGShortestPaths(adjacency, source)
		if err != nil {
			t.Fatalf("trial %d: DAGShortestPaths: %v", trial, err)
		}
		want, _, err := BellmanFord(adjacency, source)
		if err != nil || !slices.Equal(got, want) {
			t.Fatalf("trial %d: DAG distances = %v; Bellman-Ford = %v, %v", trial, got, want, err)
		}
		for vertex, predecessor := range previous {
			if vertex == source || predecessor < 0 {
				continue
			}
			valid := false
			for _, edge := range adjacency[predecessor] {
				if edge.To == vertex && got[predecessor]+edge.Weight == got[vertex] {
					valid = true
					break
				}
			}
			if !valid {
				t.Fatalf("trial %d: predecessor %d -> %d is not a tight edge", trial, predecessor, vertex)
			}
		}
	}
}

func TestDAGShortestPathsValidationCyclesAndOverflow(t *testing.T) {
	if _, _, err := DAGShortestPaths([][]Edge{{}}, -1); !errors.Is(err, ErrInvalidSource) {
		t.Fatalf("invalid source error = %v", err)
	}
	if _, _, err := DAGShortestPaths([][]Edge{{{To: 1}}}, 0); !errors.Is(err, ErrInvalidEdge) {
		t.Fatalf("invalid edge error = %v", err)
	}
	if _, _, err := DAGShortestPaths([][]Edge{{{To: 1, Weight: 2}}, {}, {{To: 3, Weight: -1}}, {{To: 2, Weight: 0}}}, 0); !errors.Is(err, ErrDirectedCycle) {
		t.Fatalf("unreachable directed cycle error = %v", err)
	}
	if _, _, err := DAGShortestPaths([][]Edge{{{To: 1, Weight: math.MaxInt64}}, {}}, 0); !errors.Is(err, ErrDistanceOverflow) {
		t.Fatalf("sentinel distance error = %v", err)
	}
	if _, _, err := DAGShortestPaths([][]Edge{{{To: 1, Weight: math.MinInt64}}, {{To: 2, Weight: -1}}, {}}, 0); !errors.Is(err, ErrDistanceOverflow) {
		t.Fatalf("underflow error = %v", err)
	}
	const vertexCount = 20000
	path := make([][]Edge, vertexCount)
	for vertex := 0; vertex+1 < vertexCount; vertex++ {
		path[vertex] = []Edge{{To: vertex + 1, Weight: -1}}
	}
	distance, _, err := DAGShortestPaths(path, 0)
	if err != nil || distance[vertexCount-1] != -(vertexCount-1) {
		t.Fatalf("long path distance = %d, %v", distance[vertexCount-1], err)
	}
}
