package graph

import (
	"math/rand"
	"testing"
)

func TestEulerTourTreeLinkCutAndComponentSizes(t *testing.T) {
	tree, err := NewEulerTourTree(5)
	if err != nil {
		t.Fatal(err)
	}
	if !tree.Link(0, 1, 0) || !tree.Link(1, 2, 1) || !tree.Link(3, 4, 2) {
		t.Fatal("failed to link separate components")
	}
	if !tree.Connected(0, 2) || tree.Connected(0, 3) {
		t.Fatal("connectivity query returned an incorrect result")
	}
	if size, ok := tree.ComponentSize(1); !ok || size != 3 {
		t.Fatalf("ComponentSize(1) = %d, %v; want 3, true", size, ok)
	}
	if tree.Link(0, 2, 3) || tree.Link(0, 1, 3) || tree.Link(4, 4, 3) || tree.Link(2, 3, 2) {
		t.Fatal("Link accepted a cycle or self-link")
	}
	if !tree.Cut(0) || tree.Cut(0) || tree.Connected(0, 2) {
		t.Fatal("Cut failed to split the selected tree edge")
	}
	if size, ok := tree.ComponentSize(2); !ok || size != 2 {
		t.Fatalf("ComponentSize(2) after cut = %d, %v; want 2, true", size, ok)
	}
	if !tree.Link(0, 3, 0) || !tree.Connected(0, 4) {
		t.Fatal("reusing a cut edge ID failed")
	}
	if size, ok := tree.ComponentSize(3); !ok || size != 3 {
		t.Fatalf("ComponentSize(3) after relink = %d, %v; want 3, true", size, ok)
	}
}

func TestEulerTourTreeAgainstNaiveForest(t *testing.T) {
	rng := rand.New(rand.NewSource(20261204))
	const vertexCount = 24
	tree, err := NewEulerTourTree(vertexCount)
	if err != nil {
		t.Fatal(err)
	}
	edges := make(map[int][2]int)
	for step := 0; step < 1500; step++ {
		first, second := rng.Intn(vertexCount), rng.Intn(vertexCount)
		edgeID := rng.Intn(vertexCount)
		switch rng.Intn(4) {
		case 0:
			_, occupied := edges[edgeID]
			_, connected := naiveForestPath(vertexCount, edges, first, second)
			want := first != second && !occupied && !connected
			if got := tree.Link(first, second, edgeID); got != want {
				t.Fatalf("step %d Link(%d,%d,%d) = %v; want %v", step, first, second, edgeID, got, want)
			}
			if want {
				edges[edgeID] = [2]int{first, second}
			}
		case 1:
			_, want := edges[edgeID]
			if got := tree.Cut(edgeID); got != want {
				t.Fatalf("step %d Cut(%d) = %v; want %v", step, edgeID, got, want)
			}
			if want {
				delete(edges, edgeID)
			}
		default:
			_, want := naiveForestPath(vertexCount, edges, first, second)
			if got := tree.Connected(first, second); got != want {
				t.Fatalf("step %d Connected(%d,%d) = %v; want %v", step, first, second, got, want)
			}
		}
		for check := 0; check < 4; check++ {
			vertex := rng.Intn(vertexCount)
			want := naiveComponentSize(vertexCount, edges, vertex)
			if got, ok := tree.ComponentSize(vertex); !ok || got != want {
				t.Fatalf("step %d ComponentSize(%d) = %d, %v; want %d", step, vertex, got, ok, want)
			}
		}
	}
}

func TestEulerTourTreeValidation(t *testing.T) {
	if tree, err := NewEulerTourTree(-1); err == nil || tree != nil {
		t.Fatalf("negative vertex count = %v, %v", tree, err)
	}
	empty, err := NewEulerTourTree(0)
	if err != nil || empty.Len() != 0 || empty.Link(0, 0, 0) || empty.Cut(0) {
		t.Fatalf("empty forest = %v, %v", empty, err)
	}
	tree, err := NewEulerTourTree(2)
	if err != nil {
		t.Fatal(err)
	}
	if tree.Len() != 2 || tree.Link(-1, 1, 0) || tree.Link(0, 2, 0) || tree.Link(0, 1, -1) || tree.Link(0, 1, 2) || tree.Cut(-1) || tree.Connected(-1, 0) {
		t.Fatal("Euler-tour tree accepted invalid vertices or edge IDs")
	}
	if size, ok := tree.ComponentSize(-1); ok || size != 0 {
		t.Fatalf("invalid component size = %d, %v", size, ok)
	}
}

func naiveForestPath(vertexCount int, edges map[int][2]int, source, target int) ([]int, bool) {
	adjacency := make([][]int, vertexCount)
	for _, edge := range edges {
		adjacency[edge[0]] = append(adjacency[edge[0]], edge[1])
		adjacency[edge[1]] = append(adjacency[edge[1]], edge[0])
	}
	parent := make([]int, vertexCount)
	for vertex := range parent {
		parent[vertex] = -2
	}
	parent[source] = -1
	queue := []int{source}
	for head := 0; head < len(queue) && parent[target] == -2; head++ {
		for _, neighbor := range adjacency[queue[head]] {
			if parent[neighbor] == -2 {
				parent[neighbor] = queue[head]
				queue = append(queue, neighbor)
			}
		}
	}
	if parent[target] == -2 {
		return nil, false
	}
	path := make([]int, 0)
	for vertex := target; vertex >= 0; vertex = parent[vertex] {
		path = append(path, vertex)
	}
	return path, true
}

func naiveComponentSize(vertexCount int, edges map[int][2]int, source int) int {
	adjacency := make([][]int, vertexCount)
	for _, edge := range edges {
		adjacency[edge[0]] = append(adjacency[edge[0]], edge[1])
		adjacency[edge[1]] = append(adjacency[edge[1]], edge[0])
	}
	seen := make([]bool, vertexCount)
	seen[source] = true
	queue := []int{source}
	for head := 0; head < len(queue); head++ {
		for _, neighbor := range adjacency[queue[head]] {
			if !seen[neighbor] {
				seen[neighbor] = true
				queue = append(queue, neighbor)
			}
		}
	}
	return len(queue)
}
