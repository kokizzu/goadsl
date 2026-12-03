package graph

import (
	"errors"
	"math/rand"
	"testing"
)

func TestLinkCutTreeOrderedPathsAndUpdates(t *testing.T) {
	tree, err := NewLinkCutTree([]string{"a", "b", "c", "d"}, "", func(left, right string) string { return left + right })
	if err != nil {
		t.Fatal(err)
	}
	for _, edge := range [][2]int{{0, 1}, {1, 2}, {2, 3}} {
		if !tree.Link(edge[0], edge[1]) {
			t.Fatalf("Link(%d,%d) failed", edge[0], edge[1])
		}
	}
	if tree.Link(0, 3) || tree.Link(1, 1) {
		t.Fatal("Link accepted a cycle or self-link")
	}
	if got, ok := tree.PathFold(0, 3); !ok || got != "abcd" {
		t.Fatalf("PathFold(0,3) = %q, %v; want abcd", got, ok)
	}
	if got, ok := tree.PathFold(3, 0); !ok || got != "dcba" {
		t.Fatalf("PathFold(3,0) = %q, %v; want dcba", got, ok)
	}
	if !tree.SetValue(1, "X") {
		t.Fatal("SetValue rejected a valid vertex")
	}
	if got, ok := tree.PathFold(0, 2); !ok || got != "aXc" {
		t.Fatalf("updated PathFold(0,2) = %q, %v; want aXc", got, ok)
	}
	if tree.Cut(0, 2) || !tree.Cut(1, 2) || tree.Connected(0, 3) {
		t.Fatal("Cut or Connected mishandled an adjacent edge")
	}
	if _, ok := tree.PathFold(0, 3); ok {
		t.Fatal("PathFold succeeded for disconnected vertices")
	}
	if !tree.Link(0, 3) {
		t.Fatal("Link failed after cutting an edge")
	}
	if got, ok := tree.PathFold(1, 3); !ok || got != "Xad" {
		t.Fatalf("relinked PathFold(1,3) = %q, %v; want Xad", got, ok)
	}
}

func TestLinkCutTreeAgainstNaiveForest(t *testing.T) {
	rng := rand.New(rand.NewSource(19830201))
	const vertexCount = 14
	values := make([]string, vertexCount)
	for vertex := range values {
		values[vertex] = string(rune('a' + vertex))
	}
	tree, err := NewLinkCutTree(values, "", func(left, right string) string { return left + right })
	if err != nil {
		t.Fatal(err)
	}
	edges := make(map[[2]int]bool)
	for step := 0; step < 800; step++ {
		first, second := rng.Intn(vertexCount), rng.Intn(vertexCount)
		if first == second {
			second = (second + 1) % vertexCount
		}
		edge := canonicalTreeEdge(first, second)
		switch rng.Intn(5) {
		case 0:
			_, connected := naiveTreePath(vertexCount, edges, first, second)
			want := !connected
			if got := tree.Link(first, second); got != want {
				t.Fatalf("step %d Link(%d,%d) = %v; want %v", step, first, second, got, want)
			}
			if want {
				edges[edge] = true
			}
		case 1:
			want := edges[edge]
			if got := tree.Cut(first, second); got != want {
				t.Fatalf("step %d Cut(%d,%d) = %v; want %v", step, first, second, got, want)
			}
			if want {
				delete(edges, edge)
			}
		case 2:
			values[first] = string(rune('A' + rng.Intn(26)))
			if !tree.SetValue(first, values[first]) {
				t.Fatalf("step %d SetValue(%d) failed", step, first)
			}
		default:
			_, connected := naiveTreePath(vertexCount, edges, first, second)
			if got := tree.Connected(first, second); got != connected {
				t.Fatalf("step %d Connected(%d,%d) = %v; want %v", step, first, second, got, connected)
			}
		}

		for check := 0; check < 6; check++ {
			from, to := rng.Intn(vertexCount), rng.Intn(vertexCount)
			path, connected := naiveTreePath(vertexCount, edges, from, to)
			got, ok := tree.PathFold(from, to)
			if ok != connected {
				t.Fatalf("step %d PathFold(%d,%d) connected=%v; want %v", step, from, to, ok, connected)
			}
			if !connected {
				continue
			}
			want := ""
			for _, vertex := range path {
				want += values[vertex]
			}
			if got != want {
				t.Fatalf("step %d PathFold(%d,%d) = %q; want %q; path=%v", step, from, to, got, want, path)
			}
		}
	}
}

func TestLinkCutTreeValidation(t *testing.T) {
	if tree, err := NewLinkCutTree([]int(nil), 0, nil); !errors.Is(err, ErrLinkCutTreeCombine) || tree != nil {
		t.Fatalf("nil combine = %v, %v", tree, err)
	}
	tree, err := NewLinkCutTree([]int64{2}, int64(0), func(a, b int64) int64 { return a + b })
	if err != nil {
		t.Fatal(err)
	}
	if tree.Len() != 1 || tree.Connected(-1, 0) || tree.Link(0, 1) || tree.Cut(0, 0) || tree.SetValue(-1, 3) {
		t.Fatal("link-cut tree accepted invalid vertices or edges")
	}
	if got, ok := tree.PathFold(0, 0); !ok || got != 2 {
		t.Fatalf("single-vertex path = %d, %v; want 2, true", got, ok)
	}
	if _, ok := tree.Value(1); ok {
		t.Fatal("Value accepted an invalid vertex")
	}
}

func canonicalTreeEdge(first, second int) [2]int {
	if first > second {
		first, second = second, first
	}
	return [2]int{first, second}
}

func naiveTreePath(vertexCount int, edges map[[2]int]bool, source, sink int) ([]int, bool) {
	adjacency := make([][]int, vertexCount)
	for edge := range edges {
		adjacency[edge[0]] = append(adjacency[edge[0]], edge[1])
		adjacency[edge[1]] = append(adjacency[edge[1]], edge[0])
	}
	parent := make([]int, vertexCount)
	for vertex := range parent {
		parent[vertex] = -2
	}
	parent[source] = -1
	queue := []int{source}
	for head := 0; head < len(queue) && parent[sink] == -2; head++ {
		for _, neighbor := range adjacency[queue[head]] {
			if parent[neighbor] == -2 {
				parent[neighbor] = queue[head]
				queue = append(queue, neighbor)
			}
		}
	}
	if parent[sink] == -2 {
		return nil, false
	}
	path := make([]int, 0)
	for vertex := sink; vertex >= 0; vertex = parent[vertex] {
		path = append(path, vertex)
	}
	for left, right := 0, len(path)-1; left < right; left, right = left+1, right-1 {
		path[left], path[right] = path[right], path[left]
	}
	return path, true
}
