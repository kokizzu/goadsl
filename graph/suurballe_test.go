package graph

import (
	"math"
	"math/rand"
	"testing"
)

func TestSuurballeTwoEdgeDisjointPathsFixtures(t *testing.T) {
	edges := []WeightedEdge{
		{From: 0, To: 1, Weight: 0},
		{From: 0, To: 2, Weight: 0},
		{From: 1, To: 2, Weight: 0},
		{From: 1, To: 3, Weight: 1},
		{From: 2, To: 3, Weight: 0},
	}
	pair, err := SuurballeTwoEdgeDisjointPaths(4, edges, 0, 3)
	if err != nil {
		t.Fatal(err)
	}
	assertSuurballePair(t, edges, 4, 0, 3, pair)
	if pair.TotalWeight != 1 {
		t.Fatalf("pair total weight = %d; want 1: %+v", pair.TotalWeight, pair)
	}
	flowEdges := make([]CostFlowEdge, len(edges))
	for index, edge := range edges {
		flowEdges[index] = CostFlowEdge{From: edge.From, To: edge.To, Capacity: 1, Cost: edge.Weight}
	}
	flow, cost, err := MinCostMaxFlow(4, flowEdges, 0, 3, 2)
	if err != nil || flow != 2 || cost != pair.TotalWeight {
		t.Fatalf("min-cost flow = %d, %d, %v; want flow 2 and Suurballe cost %d", flow, cost, err, pair.TotalWeight)
	}

	parallel := []WeightedEdge{{From: 0, To: 1, Weight: 2}, {From: 0, To: 1, Weight: 5}}
	pair, err = SuurballeTwoEdgeDisjointPaths(2, parallel, 0, 1)
	if err != nil || pair.TotalWeight != 7 {
		t.Fatalf("parallel-edge pair = %+v, %v; want total 7", pair, err)
	}
	assertSuurballePair(t, parallel, 2, 0, 1, pair)
}

func TestSuurballeAgainstExhaustiveSmallDirectedGraphs(t *testing.T) {
	rng := rand.New(rand.NewSource(20261204))
	for trial := 0; trial < 160; trial++ {
		vertexCount := 2 + rng.Intn(5)
		edges := make([]WeightedEdge, 0, vertexCount*2)
		for edge := 0; edge < vertexCount*2; edge++ {
			edges = append(edges, WeightedEdge{
				From:   rng.Intn(vertexCount),
				To:     rng.Intn(vertexCount),
				Weight: int64(rng.Intn(10)),
			})
		}
		source, target := rng.Intn(vertexCount), rng.Intn(vertexCount)
		if source == target {
			target = (target + 1) % vertexCount
		}
		want, found := bruteSuurballePair(vertexCount, edges, source, target)
		got, err := SuurballeTwoEdgeDisjointPaths(vertexCount, edges, source, target)
		if !found {
			if err != ErrNoEdgeDisjointPathPair {
				t.Fatalf("trial %d: expected no pair, got %+v, %v; edges=%+v", trial, got, err, edges)
			}
			continue
		}
		if err != nil {
			t.Fatalf("trial %d: got %v for a valid pair; edges=%+v", trial, err, edges)
		}
		assertSuurballePair(t, edges, vertexCount, source, target, got)
		if got.TotalWeight != want {
			t.Fatalf("trial %d: total cost = %d; exhaustive minimum = %d; pair=%+v; edges=%+v", trial, got.TotalWeight, want, got, edges)
		}
	}
}

func TestSuurballeRejectsInvalidInputs(t *testing.T) {
	if _, err := SuurballeTwoEdgeDisjointPaths(-1, nil, 0, 0); err != ErrInvalidVertexCount {
		t.Fatalf("negative vertex count error = %v", err)
	}
	if _, err := SuurballeTwoEdgeDisjointPaths(2, nil, -1, 1); err != ErrInvalidSource {
		t.Fatalf("invalid source error = %v", err)
	}
	if _, err := SuurballeTwoEdgeDisjointPaths(2, nil, 0, 2); err != ErrInvalidTarget {
		t.Fatalf("invalid target error = %v", err)
	}
	if _, err := SuurballeTwoEdgeDisjointPaths(2, nil, 0, 0); err != ErrInvalidSuurballeTerminals {
		t.Fatalf("same-terminal error = %v", err)
	}
	if _, err := SuurballeTwoEdgeDisjointPaths(2, []WeightedEdge{{From: 0, To: 2, Weight: 1}}, 0, 1); err != ErrInvalidEdge {
		t.Fatalf("invalid endpoint error = %v", err)
	}
	if _, err := SuurballeTwoEdgeDisjointPaths(2, []WeightedEdge{{From: 0, To: 1, Weight: -1}}, 0, 1); err != ErrNegativeWeight {
		t.Fatalf("negative weight error = %v", err)
	}
	overflow := []WeightedEdge{{From: 0, To: 1, Weight: math.MaxInt64 - 1}, {From: 0, To: 1, Weight: math.MaxInt64 - 2}}
	if _, err := SuurballeTwoEdgeDisjointPaths(2, overflow, 0, 1); err != ErrSuurballeOverflow {
		t.Fatalf("unrepresentable pair cost error = %v; want %v", err, ErrSuurballeOverflow)
	}
}

type bruteSuurballePath struct {
	edges  []int
	weight int64
}

func bruteSuurballePair(vertexCount int, edges []WeightedEdge, source, target int) (int64, bool) {
	outgoing := make([][]int, vertexCount)
	for edgeID, edge := range edges {
		outgoing[edge.From] = append(outgoing[edge.From], edgeID)
	}
	visited := make([]bool, vertexCount)
	visited[source] = true
	current := make([]int, 0, vertexCount)
	paths := make([]bruteSuurballePath, 0)
	var visit func(int, int64)
	visit = func(vertex int, weight int64) {
		if vertex == target {
			paths = append(paths, bruteSuurballePath{edges: append([]int(nil), current...), weight: weight})
			return
		}
		for _, edgeID := range outgoing[vertex] {
			edge := edges[edgeID]
			if visited[edge.To] {
				continue
			}
			visited[edge.To] = true
			current = append(current, edgeID)
			visit(edge.To, weight+edge.Weight)
			current = current[:len(current)-1]
			visited[edge.To] = false
		}
	}
	visit(source, 0)
	best, found := int64(0), false
	for left := 0; left < len(paths); left++ {
		for right := left + 1; right < len(paths); right++ {
			used := make(map[int]bool, len(paths[left].edges))
			for _, edgeID := range paths[left].edges {
				used[edgeID] = true
			}
			disjoint := true
			for _, edgeID := range paths[right].edges {
				if used[edgeID] {
					disjoint = false
					break
				}
			}
			if disjoint && (!found || paths[left].weight+paths[right].weight < best) {
				best, found = paths[left].weight+paths[right].weight, true
			}
		}
	}
	return best, found
}

func assertSuurballePair(t *testing.T, input []WeightedEdge, vertexCount, source, target int, pair SuurballePathPair) {
	t.Helper()
	used := make(map[int]bool)
	var total int64
	for pathIndex, path := range pair.Paths {
		if len(path.Vertices) < 2 || path.Vertices[0] != source || path.Vertices[len(path.Vertices)-1] != target || len(path.Edges)+1 != len(path.Vertices) {
			t.Fatalf("path %d has malformed endpoints or lengths: %+v", pathIndex, path)
		}
		visited := make(map[int]bool, len(path.Vertices))
		var weight int64
		for position, vertex := range path.Vertices {
			if vertex < 0 || vertex >= vertexCount || visited[vertex] {
				t.Fatalf("path %d has invalid or repeated vertex %d: %+v", pathIndex, vertex, path)
			}
			visited[vertex] = true
			if position == len(path.Edges) {
				continue
			}
			edgeID := path.Edges[position]
			if edgeID < 0 || edgeID >= len(input) || used[edgeID] {
				t.Fatalf("path pair repeats or misindexes edge %d", edgeID)
			}
			edge := input[edgeID]
			if edge.From != vertex || edge.To != path.Vertices[position+1] {
				t.Fatalf("path %d edge %d does not match vertices %d -> %d", pathIndex, edgeID, vertex, path.Vertices[position+1])
			}
			used[edgeID] = true
			weight += edge.Weight
		}
		if path.Weight != weight {
			t.Fatalf("path %d reports weight %d, arcs sum to %d", pathIndex, path.Weight, weight)
		}
		total += weight
	}
	if total != pair.TotalWeight {
		t.Fatalf("pair reports total %d, paths sum to %d", pair.TotalWeight, total)
	}
}
