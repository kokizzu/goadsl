package graph

import (
	"errors"
	"math/rand"
	"testing"
)

func TestOfflineDynamicConnectivityTimelineAndParallelEdges(t *testing.T) {
	operations := []OfflineConnectivityOperation{
		{Kind: OfflineConnectivityAdd, ID: -7, U: 0, V: 1},
		{Kind: OfflineConnectivityAdd, ID: 12, U: 0, V: 1},
		{Kind: OfflineConnectivityAdd, ID: 99, U: 1, V: 2},
		{Kind: OfflineConnectivityQuery, U: 0, V: 2},
		{Kind: OfflineConnectivityRemove, ID: -7},
		{Kind: OfflineConnectivityQuery, U: 0, V: 2},
		{Kind: OfflineConnectivityRemove, ID: 99},
		{Kind: OfflineConnectivityQuery, U: 0, V: 2},
		{Kind: OfflineConnectivityRemove, ID: 12},
		{Kind: OfflineConnectivityQuery, U: 0, V: 2},
		{Kind: OfflineConnectivityAdd, ID: 12, U: 0, V: 2},
		{Kind: OfflineConnectivityQuery, U: 0, V: 2},
	}
	got, err := OfflineDynamicConnectivity(4, operations)
	if err != nil {
		t.Fatal(err)
	}
	want := []bool{true, true, false, false, true}
	if len(got) != len(want) {
		t.Fatalf("got %d answers %v; want %d answers %v", len(got), got, len(want), want)
	}
	for index := range want {
		if got[index] != want[index] {
			t.Fatalf("answer %d = %v; want %v", index, got[index], want[index])
		}
	}
}

func TestOfflineDynamicConnectivityAgainstOnlineBFS(t *testing.T) {
	rng := rand.New(rand.NewSource(19911203))
	for trial := 0; trial < 300; trial++ {
		const vertexCount = 17
		operations := make([]OfflineConnectivityOperation, 0, 180)
		active := make(map[int][2]int)
		expected := make([]bool, 0)
		for step := 0; step < 180; step++ {
			switch choice := rng.Intn(10); {
			case choice < 4:
				id := rng.Intn(1001) - 500
				for {
					if _, exists := active[id]; !exists {
						break
					}
					id = rng.Intn(1001) - 500
				}
				u, v := rng.Intn(vertexCount), rng.Intn(vertexCount)
				active[id] = [2]int{u, v}
				operations = append(operations, OfflineConnectivityOperation{Kind: OfflineConnectivityAdd, ID: id, U: u, V: v})
			case choice < 6 && len(active) > 0:
				id := randomConnectivityEdgeID(rng, active)
				delete(active, id)
				operations = append(operations, OfflineConnectivityOperation{Kind: OfflineConnectivityRemove, ID: id})
			default:
				u, v := rng.Intn(vertexCount), rng.Intn(vertexCount)
				expected = append(expected, naiveOfflineConnectivity(vertexCount, active, u, v))
				operations = append(operations, OfflineConnectivityOperation{Kind: OfflineConnectivityQuery, U: u, V: v})
			}
		}

		got, err := OfflineDynamicConnectivity(vertexCount, operations)
		if err != nil {
			t.Fatalf("trial %d: OfflineDynamicConnectivity() error: %v", trial, err)
		}
		if len(got) != len(expected) {
			t.Fatalf("trial %d: got %d answers, want %d", trial, len(got), len(expected))
		}
		for query := range expected {
			if got[query] != expected[query] {
				t.Fatalf("trial %d query %d: got %v, want %v", trial, query, got[query], expected[query])
			}
		}
	}
}

func TestOfflineDynamicConnectivityValidation(t *testing.T) {
	if result, err := OfflineDynamicConnectivity(-1, nil); !errors.Is(err, ErrInvalidOfflineConnectivityVertexCount) || result != nil {
		t.Fatalf("negative vertex count = %v, %v", result, err)
	}
	for _, test := range []struct {
		name       string
		operations []OfflineConnectivityOperation
		want       error
	}{
		{name: "invalid kind", operations: []OfflineConnectivityOperation{{Kind: 99}}, want: ErrInvalidOfflineConnectivityOperation},
		{name: "invalid add endpoint", operations: []OfflineConnectivityOperation{{Kind: OfflineConnectivityAdd, ID: 1, U: 0, V: 2}}, want: ErrInvalidOfflineConnectivityOperation},
		{name: "invalid query endpoint", operations: []OfflineConnectivityOperation{{Kind: OfflineConnectivityQuery, U: -1, V: 0}}, want: ErrInvalidOfflineConnectivityOperation},
		{name: "duplicate active ID", operations: []OfflineConnectivityOperation{{Kind: OfflineConnectivityAdd, ID: 5, U: 0, V: 1}, {Kind: OfflineConnectivityAdd, ID: 5, U: 1, V: 0}}, want: ErrDuplicateOfflineConnectivityEdgeID},
		{name: "remove inactive ID", operations: []OfflineConnectivityOperation{{Kind: OfflineConnectivityRemove, ID: 5}}, want: ErrInactiveOfflineConnectivityEdgeID},
		{name: "remove after previous removal", operations: []OfflineConnectivityOperation{{Kind: OfflineConnectivityAdd, ID: 5, U: 0, V: 1}, {Kind: OfflineConnectivityRemove, ID: 5}, {Kind: OfflineConnectivityRemove, ID: 5}}, want: ErrInactiveOfflineConnectivityEdgeID},
	} {
		t.Run(test.name, func(t *testing.T) {
			if result, err := OfflineDynamicConnectivity(2, test.operations); !errors.Is(err, test.want) || result != nil {
				t.Fatalf("result = %v, err = %v; want nil, %v", result, err, test.want)
			}
		})
	}
	if answers, err := OfflineDynamicConnectivity(0, nil); err != nil || answers == nil || len(answers) != 0 {
		t.Fatalf("empty timeline = %#v, %v; want a non-nil empty result", answers, err)
	}
}

func randomConnectivityEdgeID(rng *rand.Rand, active map[int][2]int) int {
	selected := rng.Intn(len(active))
	for id := range active {
		if selected == 0 {
			return id
		}
		selected--
	}
	panic("unreachable")
}

func naiveOfflineConnectivity(vertexCount int, edges map[int][2]int, source, target int) bool {
	adjacency := make([][]int, vertexCount)
	for _, edge := range edges {
		adjacency[edge[0]] = append(adjacency[edge[0]], edge[1])
		adjacency[edge[1]] = append(adjacency[edge[1]], edge[0])
	}
	visited := make([]bool, vertexCount)
	visited[source] = true
	queue := []int{source}
	for head := 0; head < len(queue); head++ {
		vertex := queue[head]
		if vertex == target {
			return true
		}
		for _, neighbor := range adjacency[vertex] {
			if !visited[neighbor] {
				visited[neighbor] = true
				queue = append(queue, neighbor)
			}
		}
	}
	return false
}
