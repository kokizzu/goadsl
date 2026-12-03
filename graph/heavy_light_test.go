package graph

import (
	"errors"
	"math/rand"
	"testing"
)

type heavyLightTestValue struct {
	text string
	sum  int
}

func combineHeavyLightTestValue(left, right heavyLightTestValue) heavyLightTestValue {
	return heavyLightTestValue{text: left.text + right.text, sum: left.sum + right.sum}
}

func TestHeavyLightTreeOrderedPathAndSubtreeFolds(t *testing.T) {
	edges := []UndirectedEdge{
		{From: 0, To: 1}, {From: 0, To: 2}, {From: 1, To: 3},
		{From: 1, To: 4}, {From: 2, To: 5}, {From: 5, To: 6},
	}
	values := make([]heavyLightTestValue, 7)
	for vertex := range values {
		values[vertex] = heavyLightTestValue{text: string(rune('0' + vertex)), sum: vertex + 1}
	}
	tree, err := NewHeavyLightTree(values, edges, 0, heavyLightTestValue{}, combineHeavyLightTestValue)
	if err != nil {
		t.Fatal(err)
	}
	if got, ok := tree.PathFold(3, 6); !ok || got.text != "310256" {
		t.Fatalf("PathFold(3,6) = %+v, %v; want text 310256", got, ok)
	}
	if got, ok := tree.PathFold(6, 3); !ok || got.text != "652013" {
		t.Fatalf("PathFold(6,3) = %+v, %v; want text 652013", got, ok)
	}
	if got, ok := tree.PathFold(4, 4); !ok || got.text != "4" {
		t.Fatalf("PathFold(4,4) = %+v, %v; want vertex value", got, ok)
	}
	if got, ok := tree.SubtreeFold(2); !ok || got.text != "256" || got.sum != 16 {
		t.Fatalf("SubtreeFold(2) = %+v, %v; want text 256 and sum 16", got, ok)
	}
	if got, ok := tree.SubtreeFold(0); !ok || got.sum != 28 {
		t.Fatalf("SubtreeFold(0) = %+v, %v; want sum 28", got, ok)
	}
	if ancestor, ok := tree.LowestCommonAncestor(3, 6); !ok || ancestor != 0 {
		t.Fatalf("LCA(3,6) = %d, %v; want 0", ancestor, ok)
	}
	if ancestor, ok := tree.LowestCommonAncestor(6, 4); !ok || ancestor != 0 {
		t.Fatalf("LCA(6,4) = %d, %v; want 0", ancestor, ok)
	}
	if ancestor, ok := tree.KthAncestor(6, 3); !ok || ancestor != 0 {
		t.Fatalf("KthAncestor(6,3) = %d, %v; want 0", ancestor, ok)
	}
	if distance, ok := tree.Distance(3, 6); !ok || distance != 5 {
		t.Fatalf("Distance(3,6) = %d, %v; want 5", distance, ok)
	}
	if !tree.SetValue(5, heavyLightTestValue{text: "X", sum: 50}) {
		t.Fatal("SetValue rejected a valid vertex")
	}
	if got, ok := tree.PathFold(3, 6); !ok || got.text != "3102X6" {
		t.Fatalf("updated PathFold(3,6) = %+v, %v; want text 3102X6", got, ok)
	}
	if got, ok := tree.SubtreeFold(2); !ok || got.text != "2X6" || got.sum != 60 {
		t.Fatalf("updated SubtreeFold(2) = %+v, %v; want text 2X6 and sum 60", got, ok)
	}
	if got, ok := tree.Value(5); !ok || got.text != "X" || got.sum != 50 {
		t.Fatalf("Value(5) = %+v, %v; want X/50", got, ok)
	}
	if tree.SetValue(-1, heavyLightTestValue{}) || tree.SetValue(7, heavyLightTestValue{}) {
		t.Fatal("SetValue accepted an invalid vertex")
	}
	if _, ok := tree.PathFold(0, 7); ok {
		t.Fatal("PathFold accepted an invalid vertex")
	}
}

func TestHeavyLightTreeAgainstNaiveTrees(t *testing.T) {
	rng := rand.New(rand.NewSource(19831204))
	for trial := 0; trial < 160; trial++ {
		vertexCount := rng.Intn(45) + 1
		edges := make([]UndirectedEdge, 0, vertexCount-1)
		for vertex := 1; vertex < vertexCount; vertex++ {
			edges = append(edges, UndirectedEdge{From: vertex, To: rng.Intn(vertex)})
		}
		root := rng.Intn(vertexCount)
		values := make([]heavyLightTestValue, vertexCount)
		for vertex := range values {
			values[vertex] = heavyLightTestValue{text: string(rune('a' + vertex)), sum: vertex + 1}
		}
		tree, err := NewHeavyLightTree(values, edges, root, heavyLightTestValue{}, combineHeavyLightTestValue)
		if err != nil {
			t.Fatalf("trial %d: NewHeavyLightTree() error = %v", trial, err)
		}
		parent, depth := rootedTreeParentWalk(vertexCount, edges, root)
		for step := 0; step < 16; step++ {
			if step%4 == 0 {
				vertex := rng.Intn(vertexCount)
				values[vertex] = heavyLightTestValue{text: string(rune('A' + rng.Intn(26))), sum: rng.Intn(1000)}
				if !tree.SetValue(vertex, values[vertex]) {
					t.Fatalf("trial %d step %d: SetValue(%d) failed", trial, step, vertex)
				}
			}
			first, second := rng.Intn(vertexCount), rng.Intn(vertexCount)
			path := naiveHeavyLightPath(vertexCount, edges, first, second)
			wantPath := heavyLightTestValue{}
			for _, vertex := range path {
				wantPath = combineHeavyLightTestValue(wantPath, values[vertex])
			}
			if got, ok := tree.PathFold(first, second); !ok || got != wantPath {
				t.Fatalf("trial %d step %d PathFold(%d,%d) = %+v, %v; want %+v; path=%v", trial, step, first, second, got, ok, wantPath, path)
			}
			wantAncestor := naiveLCA(parent, depth, first, second)
			if got, ok := tree.LowestCommonAncestor(first, second); !ok || got != wantAncestor {
				t.Fatalf("trial %d step %d LCA(%d,%d) = %d, %v; want %d", trial, step, first, second, got, ok, wantAncestor)
			}
			distance := depth[first] + depth[second] - 2*depth[wantAncestor]
			if got, ok := tree.Distance(first, second); !ok || got != distance {
				t.Fatalf("trial %d step %d Distance(%d,%d) = %d, %v; want %d", trial, step, first, second, got, ok, distance)
			}
			k := rng.Intn(depth[first] + 1)
			wantKth := first
			for move := 0; move < k; move++ {
				wantKth = parent[wantKth]
			}
			if got, ok := tree.KthAncestor(first, k); !ok || got != wantKth {
				t.Fatalf("trial %d step %d KthAncestor(%d,%d) = %d, %v; want %d", trial, step, first, k, got, ok, wantKth)
			}
			wantSubtree := 0
			wantSubtreeText := ""
			start := tree.position[first]
			for position := start; position < start+tree.subtree[first]; position++ {
				candidate := tree.vertexAt[position]
				wantSubtree += values[candidate].sum
				wantSubtreeText += values[candidate].text
			}
			if got, ok := tree.SubtreeFold(first); !ok || got.sum != wantSubtree || got.text != wantSubtreeText {
				t.Fatalf("trial %d step %d SubtreeFold(%d) = %+v, %v; want text %q and sum %d", trial, step, first, got, ok, wantSubtreeText, wantSubtree)
			}
		}
	}
}

func TestHeavyLightTreeValidation(t *testing.T) {
	combine := func(left, right int) int { return left + right }
	if tree, err := NewHeavyLightTree([]int{1}, nil, 0, 0, nil); !errors.Is(err, ErrHeavyLightCombine) || tree != nil {
		t.Fatalf("nil combine = %v, %v", tree, err)
	}
	if tree, err := NewHeavyLightTree([]int(nil), nil, 0, 0, combine); !errors.Is(err, ErrInvalidVertexCount) || tree != nil {
		t.Fatalf("empty input = %v, %v", tree, err)
	}
	if tree, err := NewHeavyLightTree([]int{1}, nil, 1, 0, combine); !errors.Is(err, ErrInvalidRoot) || tree != nil {
		t.Fatalf("invalid root = %v, %v", tree, err)
	}
	if tree, err := NewHeavyLightTree([]int{1, 2}, []UndirectedEdge{{From: 0, To: 2}}, 0, 0, combine); !errors.Is(err, ErrInvalidEdge) || tree != nil {
		t.Fatalf("invalid endpoint = %v, %v", tree, err)
	}
	for _, edges := range [][]UndirectedEdge{
		nil,
		{{From: 0, To: 1}, {From: 0, To: 1}},
		{{From: 0, To: 0}},
	} {
		if tree, err := NewHeavyLightTree([]int{1, 2, 3}, edges, 0, 0, combine); !errors.Is(err, ErrNotTree) || tree != nil {
			t.Fatalf("invalid tree %v = %v, %v", edges, tree, err)
		}
	}
	if tree, err := NewHeavyLightTree([]int{1}, nil, 0, 0, combine); err != nil || tree.Len() != 1 {
		t.Fatalf("single vertex = %v, %v", tree, err)
	}
	var nilTree *HeavyLightTree[int]
	if nilTree.Len() != 0 || nilTree.SetValue(0, 1) {
		t.Fatal("nil tree accepted an operation")
	}
	if _, ok := nilTree.PathFold(0, 0); ok {
		t.Fatal("nil tree PathFold succeeded")
	}
}

func naiveHeavyLightPath(vertexCount int, edges []UndirectedEdge, source, sink int) []int {
	adjacency := make([][]int, vertexCount)
	for _, edge := range edges {
		adjacency[edge.From] = append(adjacency[edge.From], edge.To)
		adjacency[edge.To] = append(adjacency[edge.To], edge.From)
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
	path := make([]int, 0)
	for vertex := sink; vertex >= 0; vertex = parent[vertex] {
		path = append(path, vertex)
	}
	for left, right := 0, len(path)-1; left < right; left, right = left+1, right-1 {
		path[left], path[right] = path[right], path[left]
	}
	return path
}
