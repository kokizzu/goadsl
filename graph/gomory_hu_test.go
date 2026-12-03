package graph

import (
	"errors"
	"math"
	"math/rand"
	"testing"
)

func TestGomoryHuTreeKnownGraph(t *testing.T) {
	edges := []WeightedEdge{
		{From: 0, To: 1, Weight: 3},
		{From: 0, To: 2, Weight: 1},
		{From: 1, To: 2, Weight: 2},
		{From: 1, To: 3, Weight: 4},
		{From: 2, To: 3, Weight: 5},
	}
	tree, err := NewGomoryHuTree(4, edges)
	if err != nil {
		t.Fatalf("NewGomoryHuTree() error = %v", err)
	}
	for _, test := range []struct {
		a, b int
		want int64
	}{{0, 1, 4}, {0, 2, 4}, {1, 3, 7}, {2, 3, 8}} {
		if got, ok := tree.MinCut(test.a, test.b); !ok || got != test.want {
			t.Errorf("MinCut(%d,%d) = %d, %t; want %d", test.a, test.b, got, ok, test.want)
		}
	}
	if len(tree.TreeEdges()) != 3 {
		t.Fatalf("tree has %d edges; want 3", len(tree.TreeEdges()))
	}
	copyOfEdges := tree.TreeEdges()
	copyOfEdges[0].Weight = -1
	if tree.TreeEdges()[0].Weight < 0 {
		t.Fatal("TreeEdges returned the tree's mutable backing storage")
	}
	if _, ok := tree.MinCut(2, 2); ok {
		t.Fatal("MinCut on the same vertex succeeded")
	}
	if _, ok := tree.MinCut(-1, 2); ok {
		t.Fatal("MinCut on an invalid vertex succeeded")
	}
}

func TestGomoryHuTreeDisconnectedAndParallelEdges(t *testing.T) {
	edges := []WeightedEdge{
		{From: 0, To: 1, Weight: 4}, {From: 0, To: 1, Weight: 3},
		{From: 1, To: 1, Weight: math.MaxInt64}, {From: 2, To: 3, Weight: 8},
	}
	tree, err := NewGomoryHuTree(4, edges)
	if err != nil {
		t.Fatal(err)
	}
	for _, test := range []struct {
		a, b int
		want int64
	}{{0, 1, 7}, {2, 3, 8}, {0, 2, 0}, {1, 3, 0}} {
		if got, ok := tree.MinCut(test.a, test.b); !ok || got != test.want {
			t.Errorf("MinCut(%d,%d) = %d, %t; want %d", test.a, test.b, got, ok, test.want)
		}
	}
}

func TestGomoryHuTreeValidationAndOverflow(t *testing.T) {
	if tree, err := NewGomoryHuTree(1, nil); !errors.Is(err, ErrGomoryHuVertexCount) || tree != nil {
		t.Fatalf("one-vertex graph = %v, %v", tree, err)
	}
	if tree, err := NewGomoryHuTree(2, []WeightedEdge{{From: 0, To: 2, Weight: 1}}); !errors.Is(err, ErrInvalidEdge) || tree != nil {
		t.Fatalf("invalid endpoint = %v, %v", tree, err)
	}
	if tree, err := NewGomoryHuTree(2, []WeightedEdge{{From: 0, To: 1, Weight: -1}}); !errors.Is(err, ErrGomoryHuNegativeWeight) || tree != nil {
		t.Fatalf("negative weight = %v, %v", tree, err)
	}
	tooLarge := []WeightedEdge{{From: 0, To: 1, Weight: math.MaxInt64}, {From: 0, To: 1, Weight: 1}}
	if tree, err := NewGomoryHuTree(2, tooLarge); !errors.Is(err, ErrFlowOverflow) || tree != nil {
		t.Fatalf("unrepresentable pair cut = %v, %v", tree, err)
	}
	maximum, err := NewGomoryHuTree(2, []WeightedEdge{{From: 0, To: 1, Weight: math.MaxInt64}})
	if err != nil {
		t.Fatalf("maximum representable cut returned error: %v", err)
	}
	if got, ok := maximum.MinCut(0, 1); !ok || got != math.MaxInt64 {
		t.Fatalf("maximum representable cut = %d, %t; want %d", got, ok, int64(math.MaxInt64))
	}
	if _, ok := (*GomoryHuTree)(nil).MinCut(0, 1); ok {
		t.Fatal("MinCut on nil tree succeeded")
	}
}

func TestGomoryHuTreeAgainstExhaustiveCuts(t *testing.T) {
	rng := rand.New(rand.NewSource(20261204))
	for trial := 0; trial < 350; trial++ {
		vertexCount := rng.Intn(7) + 2
		edges := make([]WeightedEdge, 0, vertexCount*2)
		for from := 0; from < vertexCount; from++ {
			for to := from + 1; to < vertexCount; to++ {
				if rng.Intn(3) == 0 {
					continue
				}
				edges = append(edges, WeightedEdge{From: from, To: to, Weight: int64(rng.Intn(15))})
				if rng.Intn(7) == 0 {
					edges = append(edges, WeightedEdge{From: from, To: to, Weight: int64(rng.Intn(15))})
				}
			}
		}
		if len(edges) > 0 && rng.Intn(2) == 0 {
			vertex := rng.Intn(vertexCount)
			edges = append(edges, WeightedEdge{From: vertex, To: vertex, Weight: int64(rng.Intn(15))})
		}
		tree, err := NewGomoryHuTree(vertexCount, edges)
		if err != nil {
			t.Fatalf("trial %d: NewGomoryHuTree() error = %v", trial, err)
		}
		for a := 0; a < vertexCount; a++ {
			for b := a + 1; b < vertexCount; b++ {
				want := brutePairMinCut(vertexCount, edges, a, b)
				if got, ok := tree.MinCut(a, b); !ok || got != want {
					t.Fatalf("trial %d: MinCut(%d,%d) = %d, %t; want %d; edges=%v; tree=%v", trial, a, b, got, ok, want, edges, tree.TreeEdges())
				}
			}
		}
	}
}

func brutePairMinCut(vertexCount int, edges []WeightedEdge, source, sink int) int64 {
	best := int64(math.MaxInt64)
	for mask := 0; mask < 1<<vertexCount; mask++ {
		if mask&(1<<source) == 0 || mask&(1<<sink) != 0 {
			continue
		}
		var weight int64
		for _, edge := range edges {
			if (mask>>edge.From)&1 != (mask>>edge.To)&1 {
				weight += edge.Weight
			}
		}
		if weight < best {
			best = weight
		}
	}
	return best
}
