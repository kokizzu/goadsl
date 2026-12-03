package graph

import (
	"errors"
	"math/rand"
	"testing"
)

func TestLCAIndexQueries(t *testing.T) {
	edges := []UndirectedEdge{
		{From: 0, To: 1}, {From: 0, To: 2}, {From: 1, To: 3}, {From: 1, To: 4},
		{From: 2, To: 5}, {From: 2, To: 6}, {From: 5, To: 7}, {From: 5, To: 8},
	}
	index, err := NewLCAIndex(9, edges, 0)
	if err != nil {
		t.Fatalf("NewLCAIndex() error = %v", err)
	}
	for _, test := range []struct{ a, b, want int }{{3, 4, 1}, {3, 7, 0}, {7, 8, 5}, {5, 6, 2}, {0, 8, 0}} {
		if got, ok := index.LowestCommonAncestor(test.a, test.b); !ok || got != test.want {
			t.Errorf("LCA(%d,%d) = %d, %t; want %d", test.a, test.b, got, ok, test.want)
		}
	}
	if distance, ok := index.Distance(3, 7); !ok || distance != 5 {
		t.Errorf("Distance(3,7) = %d, %t; want 5", distance, ok)
	}
	for _, test := range []struct{ vertex, k, want int }{{7, 0, 7}, {7, 1, 5}, {7, 2, 2}, {7, 3, 0}} {
		if got, ok := index.KthAncestor(test.vertex, test.k); !ok || got != test.want {
			t.Errorf("KthAncestor(%d,%d) = %d, %t; want %d", test.vertex, test.k, got, ok, test.want)
		}
	}
	if _, ok := index.KthAncestor(7, 4); ok {
		t.Error("KthAncestor above root succeeded")
	}
	if _, ok := index.KthAncestor(1, -1); ok {
		t.Error("KthAncestor with negative distance succeeded")
	}
	if _, ok := index.LowestCommonAncestor(0, 9); ok {
		t.Error("LCA with an invalid vertex succeeded")
	}
	if _, ok := (*LCAIndex)(nil).LowestCommonAncestor(0, 0); ok {
		t.Error("query on nil index succeeded")
	}

	const pathSize = 20000
	path := make([]UndirectedEdge, pathSize-1)
	for vertex := range path {
		path[vertex] = UndirectedEdge{From: vertex, To: vertex + 1}
	}
	pathIndex, err := NewLCAIndex(pathSize, path, 0)
	if err != nil {
		t.Fatalf("long path index error = %v", err)
	}
	if ancestor, ok := pathIndex.LowestCommonAncestor(pathSize-1, pathSize/2); !ok || ancestor != pathSize/2 {
		t.Fatalf("long path LCA = %d, %t; want %d", ancestor, ok, pathSize/2)
	}
	if distance, ok := pathIndex.Distance(0, pathSize-1); !ok || distance != pathSize-1 {
		t.Fatalf("long path distance = %d, %t; want %d", distance, ok, pathSize-1)
	}
}

func TestLCAIndexValidation(t *testing.T) {
	if index, err := NewLCAIndex(0, nil, 0); !errors.Is(err, ErrInvalidVertexCount) || index != nil {
		t.Fatalf("empty tree = %v, %v", index, err)
	}
	if index, err := NewLCAIndex(2, nil, 2); !errors.Is(err, ErrInvalidRoot) || index != nil {
		t.Fatalf("invalid root = %v, %v", index, err)
	}
	if index, err := NewLCAIndex(2, []UndirectedEdge{{From: 0, To: 2}}, 0); !errors.Is(err, ErrInvalidEdge) || index != nil {
		t.Fatalf("invalid endpoint = %v, %v", index, err)
	}
	if index, err := NewLCAIndex(3, []UndirectedEdge{{From: 0, To: 1}}, 0); !errors.Is(err, ErrNotTree) || index != nil {
		t.Fatalf("disconnected graph = %v, %v", index, err)
	}
	cycle := []UndirectedEdge{{From: 0, To: 1}, {From: 1, To: 2}, {From: 2, To: 0}}
	if index, err := NewLCAIndex(4, cycle, 0); !errors.Is(err, ErrNotTree) || index != nil {
		t.Fatalf("cycle plus isolated vertex = %v, %v", index, err)
	}
	if index, err := NewLCAIndex(1, nil, 0); err != nil {
		t.Fatalf("single-vertex tree = %v, %v", index, err)
	}
}

func TestLCAIndexAgainstParentWalks(t *testing.T) {
	rng := rand.New(rand.NewSource(19840401))
	for trial := 0; trial < 200; trial++ {
		vertexCount := rng.Intn(80) + 1
		edges := make([]UndirectedEdge, 0, vertexCount-1)
		for vertex := 1; vertex < vertexCount; vertex++ {
			edges = append(edges, UndirectedEdge{From: vertex, To: rng.Intn(vertex)})
		}
		root := rng.Intn(vertexCount)
		index, err := NewLCAIndex(vertexCount, edges, root)
		if err != nil {
			t.Fatalf("trial %d: NewLCAIndex() error = %v", trial, err)
		}
		parent, depth := rootedTreeParentWalk(vertexCount, edges, root)
		for a := 0; a < vertexCount; a++ {
			for b := 0; b < vertexCount; b++ {
				want := naiveLCA(parent, depth, a, b)
				if got, ok := index.LowestCommonAncestor(a, b); !ok || got != want {
					t.Fatalf("trial %d: LCA(%d,%d) = %d, %t; want %d", trial, a, b, got, ok, want)
				}
				wantDistance := depth[a] + depth[b] - 2*depth[want]
				if got, ok := index.Distance(a, b); !ok || got != wantDistance {
					t.Fatalf("trial %d: Distance(%d,%d) = %d, %t; want %d", trial, a, b, got, ok, wantDistance)
				}
			}
			for k := 0; k <= depth[a]; k++ {
				want := a
				for step := 0; step < k; step++ {
					want = parent[want]
				}
				if got, ok := index.KthAncestor(a, k); !ok || got != want {
					t.Fatalf("trial %d: KthAncestor(%d,%d) = %d, %t; want %d", trial, a, k, got, ok, want)
				}
			}
		}
	}
}

func rootedTreeParentWalk(vertexCount int, edges []UndirectedEdge, root int) ([]int, []int) {
	adjacency := make([][]int, vertexCount)
	for _, edge := range edges {
		adjacency[edge.From] = append(adjacency[edge.From], edge.To)
		adjacency[edge.To] = append(adjacency[edge.To], edge.From)
	}
	parent, depth := make([]int, vertexCount), make([]int, vertexCount)
	for vertex := range parent {
		parent[vertex] = -1
	}
	parent[root] = root
	queue := []int{root}
	for head := 0; head < len(queue); head++ {
		vertex := queue[head]
		for _, neighbor := range adjacency[vertex] {
			if parent[neighbor] >= 0 {
				continue
			}
			parent[neighbor] = vertex
			depth[neighbor] = depth[vertex] + 1
			queue = append(queue, neighbor)
		}
	}
	return parent, depth
}

func naiveLCA(parent, depth []int, a, b int) int {
	for depth[a] > depth[b] {
		a = parent[a]
	}
	for depth[b] > depth[a] {
		b = parent[b]
	}
	for a != b {
		a, b = parent[a], parent[b]
	}
	return a
}
