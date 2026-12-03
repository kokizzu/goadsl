package graph

import (
	"errors"
	"math/rand"
	"testing"
)

func TestCentroidNearestActivationAndDeactivation(t *testing.T) {
	edges := []UndirectedEdge{{From: 0, To: 1}, {From: 1, To: 2}, {From: 2, To: 3}, {From: 3, To: 4}}
	index, err := NewCentroidNearest(5, edges)
	if err != nil {
		t.Fatal(err)
	}
	if _, ok := index.NearestDistance(0); ok {
		t.Fatal("query succeeded without an active vertex")
	}
	if !index.Activate(4) || index.Activate(4) || !index.IsActive(4) {
		t.Fatal("activation did not enforce state transitions")
	}
	if distance, ok := index.NearestDistance(0); !ok || distance != 4 {
		t.Fatalf("NearestDistance(0) = %d, %v; want 4", distance, ok)
	}
	if !index.Activate(2) || index.Activate(2) {
		t.Fatal("second activation did not enforce state transitions")
	}
	if distance, ok := index.NearestDistance(3); !ok || distance != 1 {
		t.Fatalf("NearestDistance(3) = %d, %v; want 1", distance, ok)
	}
	if !index.Deactivate(2) || index.Deactivate(2) || index.IsActive(2) {
		t.Fatal("deactivation did not enforce state transitions")
	}
	if distance, ok := index.NearestDistance(3); !ok || distance != 1 {
		t.Fatalf("NearestDistance(3) after deactivation = %d, %v; want 1", distance, ok)
	}
	if !index.Deactivate(4) {
		t.Fatal("deactivation of the last active vertex failed")
	}
	if _, ok := index.NearestDistance(3); ok {
		t.Fatal("query succeeded after all vertices were deactivated")
	}
	if index.Activate(-1) || index.Activate(5) || index.Deactivate(-1) {
		t.Fatal("index accepted an invalid vertex")
	}
	if _, ok := index.NearestDistance(5); ok {
		t.Fatal("NearestDistance accepted an invalid vertex")
	}
}

func TestCentroidNearestAgainstMultiSourceBFS(t *testing.T) {
	rng := rand.New(rand.NewSource(19831205))
	for trial := 0; trial < 100; trial++ {
		vertexCount := rng.Intn(35) + 1
		edges := make([]UndirectedEdge, 0, vertexCount-1)
		adjacency := make([][]int, vertexCount)
		for vertex := 1; vertex < vertexCount; vertex++ {
			ancestor := rng.Intn(vertex)
			edges = append(edges, UndirectedEdge{From: vertex, To: ancestor})
			adjacency[vertex] = append(adjacency[vertex], ancestor)
			adjacency[ancestor] = append(adjacency[ancestor], vertex)
		}
		index, err := NewCentroidNearest(vertexCount, edges)
		if err != nil {
			t.Fatalf("trial %d: NewCentroidNearest() error = %v", trial, err)
		}
		active := make([]bool, vertexCount)
		for step := 0; step < 80; step++ {
			vertex := rng.Intn(vertexCount)
			if active[vertex] {
				if !index.Deactivate(vertex) || index.Deactivate(vertex) {
					t.Fatalf("trial %d step %d: deactivation transition failed", trial, step)
				}
				active[vertex] = false
			} else {
				if !index.Activate(vertex) || index.Activate(vertex) {
					t.Fatalf("trial %d step %d: activation transition failed", trial, step)
				}
				active[vertex] = true
			}
			distance := nearestDistancesByBFS(adjacency, active)
			for query := range distance {
				got, ok := index.NearestDistance(query)
				if want := distance[query]; want < 0 {
					if ok {
						t.Fatalf("trial %d step %d query %d = %d, true; want no active vertex", trial, step, query, got)
					}
				} else if !ok || got != want {
					t.Fatalf("trial %d step %d query %d = %d, %v; want %d", trial, step, query, got, ok, want)
				}
			}
		}
	}
}

func TestCentroidNearestValidationAndDeepPath(t *testing.T) {
	if index, err := NewCentroidNearest(0, nil); !errors.Is(err, ErrInvalidVertexCount) || index != nil {
		t.Fatalf("empty tree = %v, %v", index, err)
	}
	if index, err := NewCentroidNearest(3, nil); !errors.Is(err, ErrNotTree) || index != nil {
		t.Fatalf("disconnected tree = %v, %v", index, err)
	}
	if index, err := NewCentroidNearest(2, []UndirectedEdge{{From: 0, To: 2}}); !errors.Is(err, ErrInvalidEdge) || index != nil {
		t.Fatalf("invalid endpoint = %v, %v", index, err)
	}
	for _, invalid := range []struct {
		vertexCount int
		edges       []UndirectedEdge
	}{
		{vertexCount: 3, edges: []UndirectedEdge{{From: 0, To: 1}, {From: 0, To: 1}}},
		{vertexCount: 3, edges: []UndirectedEdge{{From: 0, To: 0}, {From: 1, To: 2}}},
		{vertexCount: 4, edges: []UndirectedEdge{{From: 0, To: 1}, {From: 1, To: 2}, {From: 2, To: 0}}},
	} {
		if index, err := NewCentroidNearest(invalid.vertexCount, invalid.edges); !errors.Is(err, ErrNotTree) || index != nil {
			t.Fatalf("invalid tree %v = %v, %v", invalid.edges, index, err)
		}
	}
	const pathSize = 12000
	path := make([]UndirectedEdge, pathSize-1)
	for vertex := range path {
		path[vertex] = UndirectedEdge{From: vertex, To: vertex + 1}
	}
	index, err := NewCentroidNearest(pathSize, path)
	if err != nil {
		t.Fatalf("deep path construction = %v", err)
	}
	if !index.Activate(pathSize - 1) {
		t.Fatal("activation failed on deep path")
	}
	if got, ok := index.NearestDistance(0); !ok || got != pathSize-1 {
		t.Fatalf("deep path distance = %d, %v; want %d", got, ok, pathSize-1)
	}
}

func nearestDistancesByBFS(adjacency [][]int, active []bool) []int {
	distance := make([]int, len(adjacency))
	queue := make([]int, 0, len(adjacency))
	for vertex := range distance {
		distance[vertex] = -1
		if active[vertex] {
			distance[vertex] = 0
			queue = append(queue, vertex)
		}
	}
	for head := 0; head < len(queue); head++ {
		vertex := queue[head]
		for _, neighbor := range adjacency[vertex] {
			if distance[neighbor] >= 0 {
				continue
			}
			distance[neighbor] = distance[vertex] + 1
			queue = append(queue, neighbor)
		}
	}
	return distance
}
