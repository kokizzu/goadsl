package graph

import (
	"errors"
	"math/rand"
	"testing"
)

func TestDirectedEulerianTrail(t *testing.T) {
	edges := []DirectedEdge{{From: 0, To: 1}, {From: 1, To: 2}, {From: 2, To: 0}, {From: 0, To: 3}}
	trail, err := DirectedEulerianTrail(5, edges)
	if err != nil {
		t.Fatalf("DirectedEulerianTrail() error = %v", err)
	}
	assertDirectedEulerianTrail(t, edges, trail)
	if trail[0] != 0 || trail[len(trail)-1] != 3 {
		t.Fatalf("open directed trail endpoints = %d, %d; want 0, 3", trail[0], trail[len(trail)-1])
	}

	circuit := []DirectedEdge{{From: 0, To: 1}, {From: 0, To: 1}, {From: 1, To: 0}, {From: 1, To: 0}, {From: 1, To: 1}}
	trail, err = DirectedEulerianTrail(3, circuit)
	if err != nil || trail[0] != trail[len(trail)-1] {
		t.Fatalf("directed circuit = %v, %v", trail, err)
	}
	assertDirectedEulerianTrail(t, circuit, trail)
}

func TestUndirectedEulerianTrail(t *testing.T) {
	edges := []UndirectedEdge{{From: 0, To: 1}, {From: 1, To: 2}, {From: 2, To: 0}, {From: 0, To: 3}}
	trail, err := UndirectedEulerianTrail(5, edges)
	if err != nil {
		t.Fatalf("UndirectedEulerianTrail() error = %v", err)
	}
	assertUndirectedEulerianTrail(t, edges, trail)
	if trail[0] != 0 || trail[len(trail)-1] != 3 {
		t.Fatalf("open undirected trail endpoints = %d, %d; want 0, 3", trail[0], trail[len(trail)-1])
	}

	circuit := []UndirectedEdge{{From: 0, To: 1}, {From: 0, To: 1}, {From: 1, To: 1}}
	trail, err = UndirectedEulerianTrail(3, circuit)
	if err != nil || trail[0] != trail[len(trail)-1] {
		t.Fatalf("undirected circuit = %v, %v", trail, err)
	}
	assertUndirectedEulerianTrail(t, circuit, trail)
}

func TestEulerianTrailValidation(t *testing.T) {
	if trail, err := DirectedEulerianTrail(-1, nil); !errors.Is(err, ErrInvalidVertexCount) || trail != nil {
		t.Fatalf("negative directed vertex count = %v, %v", trail, err)
	}
	if trail, err := UndirectedEulerianTrail(-1, nil); !errors.Is(err, ErrInvalidVertexCount) || trail != nil {
		t.Fatalf("negative undirected vertex count = %v, %v", trail, err)
	}
	if trail, err := DirectedEulerianTrail(1, []DirectedEdge{{From: 0, To: 1}}); !errors.Is(err, ErrInvalidEdge) || trail != nil {
		t.Fatalf("invalid directed endpoint = %v, %v", trail, err)
	}
	if trail, err := UndirectedEulerianTrail(1, []UndirectedEdge{{From: -1, To: 0}}); !errors.Is(err, ErrInvalidEdge) || trail != nil {
		t.Fatalf("invalid undirected endpoint = %v, %v", trail, err)
	}
	if trail, err := DirectedEulerianTrail(4, []DirectedEdge{{From: 0, To: 1}, {From: 1, To: 0}, {From: 2, To: 3}, {From: 3, To: 2}}); !errors.Is(err, ErrNoEulerianTrail) || trail != nil {
		t.Fatalf("disconnected directed graph = %v, %v", trail, err)
	}
	if trail, err := UndirectedEulerianTrail(5, []UndirectedEdge{{From: 0, To: 1}, {From: 1, To: 0}, {From: 2, To: 3}, {From: 3, To: 2}}); !errors.Is(err, ErrNoEulerianTrail) || trail != nil {
		t.Fatalf("disconnected undirected graph = %v, %v", trail, err)
	}
	if trail, err := DirectedEulerianTrail(0, nil); err != nil || len(trail) != 0 {
		t.Fatalf("empty directed graph = %v, %v", trail, err)
	}
	if trail, err := UndirectedEulerianTrail(0, nil); err != nil || len(trail) != 0 {
		t.Fatalf("empty undirected graph = %v, %v", trail, err)
	}
}

func TestEulerianTrailsAgainstDegreeAndConnectivity(t *testing.T) {
	rng := rand.New(rand.NewSource(18730101))
	for trial := 0; trial < 500; trial++ {
		vertexCount := rng.Intn(7)
		directed := make([]DirectedEdge, rng.Intn(9))
		undirected := make([]UndirectedEdge, len(directed))
		for index := range directed {
			if vertexCount == 0 {
				break
			}
			from, to := rng.Intn(vertexCount), rng.Intn(vertexCount)
			directed[index] = DirectedEdge{From: from, To: to}
			undirected[index] = UndirectedEdge{From: from, To: to}
		}
		if vertexCount == 0 {
			directed, undirected = nil, nil
		}

		directedTrail, directedErr := DirectedEulerianTrail(vertexCount, directed)
		wantDirected := hasDirectedEulerianTrail(vertexCount, directed)
		if wantDirected != (directedErr == nil) {
			t.Fatalf("trial %d: directed trail error=%v, want exists=%t; edges=%v", trial, directedErr, wantDirected, directed)
		}
		if directedErr == nil {
			assertDirectedEulerianTrail(t, directed, directedTrail)
		}

		undirectedTrail, undirectedErr := UndirectedEulerianTrail(vertexCount, undirected)
		wantUndirected := hasUndirectedEulerianTrail(vertexCount, undirected)
		if wantUndirected != (undirectedErr == nil) {
			t.Fatalf("trial %d: undirected trail error=%v, want exists=%t; edges=%v", trial, undirectedErr, wantUndirected, undirected)
		}
		if undirectedErr == nil {
			assertUndirectedEulerianTrail(t, undirected, undirectedTrail)
		}
	}
}

func assertDirectedEulerianTrail(t *testing.T, edges []DirectedEdge, trail []int) {
	t.Helper()
	if len(edges) == 0 {
		if len(trail) != 0 {
			t.Fatalf("empty directed graph trail = %v; want empty", trail)
		}
		return
	}
	if len(trail) != len(edges)+1 {
		t.Fatalf("directed trail length = %d; want %d: %v", len(trail), len(edges)+1, trail)
	}
	used := make([]bool, len(edges))
	for index := 0; index+1 < len(trail); index++ {
		found := -1
		for edgeID, edge := range edges {
			if !used[edgeID] && edge.From == trail[index] && edge.To == trail[index+1] {
				found = edgeID
				break
			}
		}
		if found < 0 {
			t.Fatalf("directed step %d->%d is not an unused input edge: %v", trail[index], trail[index+1], edges)
		}
		used[found] = true
	}
}

func assertUndirectedEulerianTrail(t *testing.T, edges []UndirectedEdge, trail []int) {
	t.Helper()
	if len(edges) == 0 {
		if len(trail) != 0 {
			t.Fatalf("empty undirected graph trail = %v; want empty", trail)
		}
		return
	}
	if len(trail) != len(edges)+1 {
		t.Fatalf("undirected trail length = %d; want %d: %v", len(trail), len(edges)+1, trail)
	}
	used := make([]bool, len(edges))
	for index := 0; index+1 < len(trail); index++ {
		found := -1
		for edgeID, edge := range edges {
			if used[edgeID] {
				continue
			}
			if edge.From == trail[index] && edge.To == trail[index+1] || edge.To == trail[index] && edge.From == trail[index+1] {
				found = edgeID
				break
			}
		}
		if found < 0 {
			t.Fatalf("undirected step %d-%d is not an unused input edge: %v", trail[index], trail[index+1], edges)
		}
		used[found] = true
	}
}

func hasDirectedEulerianTrail(vertexCount int, edges []DirectedEdge) bool {
	if len(edges) == 0 {
		return true
	}
	inDegree, outDegree := make([]int, vertexCount), make([]int, vertexCount)
	for _, edge := range edges {
		outDegree[edge.From]++
		inDegree[edge.To]++
	}
	starts, ends, start := 0, 0, -1
	for vertex := 0; vertex < vertexCount; vertex++ {
		switch outDegree[vertex] - inDegree[vertex] {
		case 1:
			starts++
			start = vertex
		case -1:
			ends++
		case 0:
		default:
			return false
		}
	}
	if !((starts == 0 && ends == 0) || (starts == 1 && ends == 1)) {
		return false
	}
	if start < 0 {
		for vertex, degree := range outDegree {
			if degree > 0 {
				start = vertex
				break
			}
		}
	}
	return weaklyConnectedEdges(vertexCount, edges, start)
}

func hasUndirectedEulerianTrail(vertexCount int, edges []UndirectedEdge) bool {
	if len(edges) == 0 {
		return true
	}
	degree := make([]int, vertexCount)
	for _, edge := range edges {
		degree[edge.From]++
		degree[edge.To]++
	}
	oddCount, start := 0, -1
	for vertex, value := range degree {
		if value%2 != 0 {
			oddCount++
			if start < 0 {
				start = vertex
			}
		}
	}
	if oddCount != 0 && oddCount != 2 {
		return false
	}
	if start < 0 {
		for vertex, value := range degree {
			if value > 0 {
				start = vertex
				break
			}
		}
	}
	return weaklyConnectedUndirectedEdges(vertexCount, edges, start)
}

func weaklyConnectedEdges(vertexCount int, edges []DirectedEdge, start int) bool {
	seen := make([]bool, vertexCount)
	seen[start] = true
	queue := []int{start}
	for head := 0; head < len(queue); head++ {
		vertex := queue[head]
		for _, edge := range edges {
			neighbor := -1
			if edge.From == vertex {
				neighbor = edge.To
			} else if edge.To == vertex {
				neighbor = edge.From
			}
			if neighbor >= 0 && !seen[neighbor] {
				seen[neighbor] = true
				queue = append(queue, neighbor)
			}
		}
	}
	for _, edge := range edges {
		if !seen[edge.From] || !seen[edge.To] {
			return false
		}
	}
	return true
}

func weaklyConnectedUndirectedEdges(vertexCount int, edges []UndirectedEdge, start int) bool {
	seen := make([]bool, vertexCount)
	seen[start] = true
	queue := []int{start}
	for head := 0; head < len(queue); head++ {
		vertex := queue[head]
		for _, edge := range edges {
			neighbor := -1
			if edge.From == vertex {
				neighbor = edge.To
			} else if edge.To == vertex {
				neighbor = edge.From
			}
			if neighbor >= 0 && !seen[neighbor] {
				seen[neighbor] = true
				queue = append(queue, neighbor)
			}
		}
	}
	for _, edge := range edges {
		if !seen[edge.From] || !seen[edge.To] {
			return false
		}
	}
	return true
}
