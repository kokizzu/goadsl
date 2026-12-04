package graph

import (
	"errors"
	"math/rand"
	"testing"
)

func TestUndirectedBiconnectedComponents(t *testing.T) {
	edges := []UndirectedEdge{
		{From: 0, To: 1}, {From: 1, To: 2}, {From: 2, To: 0},
		{From: 1, To: 3}, {From: 3, To: 4}, {From: 4, To: 5},
		{From: 5, To: 3}, {From: 5, To: 6}, {From: 6, To: 6},
	}
	result, err := UndirectedBiconnectedComponents(8, edges)
	if err != nil {
		t.Fatal(err)
	}
	if !equalInts(result.ArticulationPoints, []int{1, 3, 5}) {
		t.Fatalf("articulation points = %v; want [1 3 5]", result.ArticulationPoints)
	}
	if got, want := len(result.ComponentOffsets)-1, 5; got != want {
		t.Fatalf("component count = %d, want %d", got, want)
	}
	if !biconnectedEdgePartitionsEqual(result, 9, [][]int{{0, 1, 2}, {3}, {4, 5, 6}, {7}, {8}}) {
		t.Fatalf("edge components = %v", result)
	}

	parallel := []UndirectedEdge{{From: 0, To: 1}, {From: 1, To: 0}, {From: 1, To: 1}}
	result, err = UndirectedBiconnectedComponents(3, parallel)
	if err != nil || len(result.ArticulationPoints) != 0 || !biconnectedEdgePartitionsEqual(result, len(parallel), [][]int{{0, 1}, {2}}) {
		t.Fatalf("parallel edges, loop, and isolated vertex = %v, %v", result, err)
	}
	result, err = UndirectedBiconnectedComponents(0, nil)
	if err != nil || len(result.ComponentOffsets) != 1 || result.ComponentOffsets[0] != 0 || len(result.ComponentEdgeIDs) != 0 {
		t.Fatalf("empty graph result = %v, %v", result, err)
	}
}

func TestUndirectedBiconnectedComponentsAgainstCycleOracle(t *testing.T) {
	rng := rand.New(rand.NewSource(19721201))
	for trial := 0; trial < 500; trial++ {
		vertexCount := rng.Intn(8)
		edges := make([]UndirectedEdge, rng.Intn(19))
		if vertexCount == 0 {
			edges = nil
		} else {
			for index := range edges {
				edges[index] = UndirectedEdge{From: rng.Intn(vertexCount), To: rng.Intn(vertexCount)}
			}
		}
		result, err := UndirectedBiconnectedComponents(vertexCount, edges)
		if err != nil {
			t.Fatalf("trial %d: UndirectedBiconnectedComponents: %v", trial, err)
		}
		if !biconnectedEdgePartitionsEqual(result, len(edges), biconnectedCycleOracle(vertexCount, edges)) {
			t.Fatalf("trial %d: edge partition = %v; cycle oracle = %v; edges = %v", trial, result, biconnectedCycleOracle(vertexCount, edges), edges)
		}
		baseComponents := undirectedComponentCount(vertexCount, edges, -1, -1)
		var wantArticulation []int
		for vertex := 0; vertex < vertexCount; vertex++ {
			if undirectedComponentCount(vertexCount, edges, -1, vertex) > baseComponents {
				wantArticulation = append(wantArticulation, vertex)
			}
		}
		if !equalInts(result.ArticulationPoints, wantArticulation) {
			t.Fatalf("trial %d: articulation points = %v; want %v; edges = %v", trial, result.ArticulationPoints, wantArticulation, edges)
		}
	}
}

func TestUndirectedBiconnectedComponentsLongPathAndValidation(t *testing.T) {
	const vertexCount = 20000
	edges := make([]UndirectedEdge, vertexCount-1)
	for vertex := range edges {
		edges[vertex] = UndirectedEdge{From: vertex, To: vertex + 1}
	}
	result, err := UndirectedBiconnectedComponents(vertexCount, edges)
	if err != nil || len(result.ComponentOffsets) != len(edges)+1 || len(result.ArticulationPoints) != vertexCount-2 {
		t.Fatalf("long path = %d blocks, %d articulation points, %v", len(result.ComponentOffsets)-1, len(result.ArticulationPoints), err)
	}
	if result.ArticulationPoints[0] != 1 || result.ArticulationPoints[len(result.ArticulationPoints)-1] != vertexCount-2 {
		t.Fatalf("long path articulation endpoints = %d, %d", result.ArticulationPoints[0], result.ArticulationPoints[len(result.ArticulationPoints)-1])
	}

	if result, err := UndirectedBiconnectedComponents(-1, nil); !errors.Is(err, ErrInvalidVertexCount) || result.ComponentOffsets != nil {
		t.Fatalf("negative vertex count = %v, %v", result, err)
	}
	for _, edge := range []UndirectedEdge{{From: -1, To: 0}, {From: 0, To: 1}} {
		if result, err := UndirectedBiconnectedComponents(1, []UndirectedEdge{edge}); !errors.Is(err, ErrInvalidEdge) || result.ComponentOffsets != nil {
			t.Fatalf("invalid edge %v = %v, %v", edge, result, err)
		}
	}
}

func biconnectedEdgePartitionsEqual(result UndirectedBiconnectedResult, edgeCount int, expected [][]int) bool {
	if len(result.ComponentOffsets) != len(expected)+1 || len(result.ComponentOffsets) == 0 || result.ComponentOffsets[0] != 0 || result.ComponentOffsets[len(result.ComponentOffsets)-1] != len(result.ComponentEdgeIDs) {
		return false
	}
	actualComponent := make([]int, edgeCount)
	for edgeID := range actualComponent {
		actualComponent[edgeID] = -1
	}
	for component := 0; component+1 < len(result.ComponentOffsets); component++ {
		start, end := result.ComponentOffsets[component], result.ComponentOffsets[component+1]
		if start < 0 || start > end || end > len(result.ComponentEdgeIDs) {
			return false
		}
		for _, edgeID := range result.ComponentEdgeIDs[start:end] {
			if edgeID < 0 || edgeID >= edgeCount || actualComponent[edgeID] >= 0 {
				return false
			}
			actualComponent[edgeID] = component
		}
	}
	for _, component := range actualComponent {
		if component < 0 {
			return false
		}
	}
	expectedComponent := make([]int, edgeCount)
	for component, edgeIDs := range expected {
		for _, edgeID := range edgeIDs {
			expectedComponent[edgeID] = component
		}
	}
	for left := 0; left < edgeCount; left++ {
		for right := left + 1; right < edgeCount; right++ {
			if (actualComponent[left] == actualComponent[right]) != (expectedComponent[left] == expectedComponent[right]) {
				return false
			}
		}
	}
	return true
}

func biconnectedCycleOracle(vertexCount int, edges []UndirectedEdge) [][]int {
	parent := make([]int, len(edges))
	for edgeID := range parent {
		parent[edgeID] = edgeID
	}
	var find func(int) int
	find = func(edgeID int) int {
		if parent[edgeID] != edgeID {
			parent[edgeID] = find(parent[edgeID])
		}
		return parent[edgeID]
	}
	union := func(left, right int) {
		leftRoot, rightRoot := find(left), find(right)
		if leftRoot != rightRoot {
			parent[rightRoot] = leftRoot
		}
	}
	adjacency := make([][]int, vertexCount)
	for edgeID, edge := range edges {
		adjacency[edge.From] = append(adjacency[edge.From], edgeID)
		adjacency[edge.To] = append(adjacency[edge.To], edgeID)
	}
	for start := 0; start < vertexCount; start++ {
		visited := make([]bool, vertexCount)
		visited[start] = true
		pathEdges := make([]int, 0)
		var walk func(int, int)
		walk = func(vertex, parentEdge int) {
			for _, edgeID := range adjacency[vertex] {
				if edgeID == parentEdge || edges[edgeID].From == edges[edgeID].To {
					continue
				}
				edge := edges[edgeID]
				neighbor := edge.From
				if neighbor == vertex {
					neighbor = edge.To
				}
				if neighbor == start {
					if len(pathEdges) > 0 {
						for _, pathEdge := range pathEdges {
							union(pathEdges[0], pathEdge)
						}
						union(pathEdges[0], edgeID)
					}
					continue
				}
				if neighbor < start || visited[neighbor] {
					continue
				}
				visited[neighbor] = true
				pathEdges = append(pathEdges, edgeID)
				walk(neighbor, edgeID)
				pathEdges = pathEdges[:len(pathEdges)-1]
				visited[neighbor] = false
			}
		}
		walk(start, -1)
	}

	groups := make(map[int][]int)
	for edgeID := range edges {
		groups[find(edgeID)] = append(groups[find(edgeID)], edgeID)
	}
	components := make([][]int, 0, len(groups))
	for _, component := range groups {
		components = append(components, component)
	}
	return components
}
