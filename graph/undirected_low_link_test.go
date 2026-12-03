package graph

import (
	"errors"
	"math/rand"
	"sort"
	"testing"
)

func TestUndirectedLowLink(t *testing.T) {
	edges := []UndirectedEdge{
		{From: 0, To: 1}, {From: 1, To: 2}, {From: 2, To: 0},
		{From: 1, To: 3}, {From: 3, To: 4}, {From: 4, To: 5},
		{From: 5, To: 3}, {From: 5, To: 6},
	}
	bridges, articulation, err := UndirectedLowLink(7, edges)
	if err != nil {
		t.Fatalf("UndirectedLowLink() error = %v", err)
	}
	if !equalUndirectedEdges(bridges, []UndirectedEdge{{From: 5, To: 6}, {From: 1, To: 3}}) {
		t.Fatalf("bridges = %v", bridges)
	}
	if !equalInts(articulation, []int{1, 3, 5}) {
		t.Fatalf("articulation points = %v; want [1 3 5]", articulation)
	}

	parallel := []UndirectedEdge{{From: 0, To: 1}, {From: 1, To: 0}, {From: 1, To: 1}}
	bridges, articulation, err = UndirectedLowLink(3, parallel)
	if err != nil || len(bridges) != 0 || len(articulation) != 0 {
		t.Fatalf("parallel edges, self-loop, and isolated vertex = %v, %v, %v", bridges, articulation, err)
	}
	if bridges, articulation, err := UndirectedLowLink(0, nil); err != nil || len(bridges) != 0 || len(articulation) != 0 {
		t.Fatalf("empty graph = %v, %v, %v", bridges, articulation, err)
	}

	const pathVertices = 20000
	path := make([]UndirectedEdge, pathVertices-1)
	for vertex := range path {
		path[vertex] = UndirectedEdge{From: vertex, To: vertex + 1}
	}
	bridges, articulation, err = UndirectedLowLink(pathVertices, path)
	if err != nil || len(bridges) != pathVertices-1 || len(articulation) != pathVertices-2 {
		t.Fatalf("long path result = %d bridges, %d articulation points, %v", len(bridges), len(articulation), err)
	}
	if articulation[0] != 1 || articulation[len(articulation)-1] != pathVertices-2 {
		t.Fatalf("long path articulation endpoints = %d, %d", articulation[0], articulation[len(articulation)-1])
	}
}

func TestUndirectedLowLinkValidation(t *testing.T) {
	if bridges, articulation, err := UndirectedLowLink(-1, nil); !errors.Is(err, ErrInvalidVertexCount) || bridges != nil || articulation != nil {
		t.Fatalf("negative vertex count = %v, %v, %v", bridges, articulation, err)
	}
	for _, edge := range []UndirectedEdge{{From: -1, To: 0}, {From: 0, To: 1}} {
		if bridges, articulation, err := UndirectedLowLink(1, []UndirectedEdge{edge}); !errors.Is(err, ErrInvalidEdge) || bridges != nil || articulation != nil {
			t.Fatalf("invalid edge %v = %v, %v, %v", edge, bridges, articulation, err)
		}
	}
}

func TestUndirectedLowLinkAgainstEdgeAndVertexRemoval(t *testing.T) {
	rng := rand.New(rand.NewSource(19720401))
	for trial := 0; trial < 500; trial++ {
		vertexCount := rng.Intn(8)
		edges := make([]UndirectedEdge, rng.Intn(16))
		for index := range edges {
			if vertexCount == 0 {
				break
			}
			edges[index] = UndirectedEdge{From: rng.Intn(vertexCount), To: rng.Intn(vertexCount)}
		}
		if vertexCount == 0 {
			edges = nil
		}

		bridges, articulation, err := UndirectedLowLink(vertexCount, edges)
		if err != nil {
			t.Fatalf("trial %d: UndirectedLowLink() error = %v; edges=%v", trial, err, edges)
		}
		baseComponents := undirectedComponentCount(vertexCount, edges, -1, -1)
		expectedBridges := make(map[[2]int]int)
		for edgeID, edge := range edges {
			if undirectedComponentCount(vertexCount, edges, edgeID, -1) > baseComponents {
				key := normalizedUndirectedEdge(edge)
				expectedBridges[key]++
			}
		}
		actualBridges := make(map[[2]int]int)
		for _, edge := range bridges {
			actualBridges[normalizedUndirectedEdge(edge)]++
		}
		if !equalEdgeCounts(expectedBridges, actualBridges) {
			t.Fatalf("trial %d: bridges = %v; edge-removal oracle = %v; edges=%v", trial, actualBridges, expectedBridges, edges)
		}

		var expectedArticulation []int
		for vertex := 0; vertex < vertexCount; vertex++ {
			if undirectedComponentCount(vertexCount, edges, -1, vertex) > baseComponents {
				expectedArticulation = append(expectedArticulation, vertex)
			}
		}
		if !equalInts(articulation, expectedArticulation) {
			t.Fatalf("trial %d: articulation = %v; vertex-removal oracle = %v; edges=%v", trial, articulation, expectedArticulation, edges)
		}
	}
}

func undirectedComponentCount(vertexCount int, edges []UndirectedEdge, ignoredEdge, ignoredVertex int) int {
	seen := make([]bool, vertexCount)
	components := 0
	for start := 0; start < vertexCount; start++ {
		if start == ignoredVertex || seen[start] {
			continue
		}
		components++
		seen[start] = true
		queue := []int{start}
		for head := 0; head < len(queue); head++ {
			vertex := queue[head]
			for edgeID, edge := range edges {
				if edgeID == ignoredEdge {
					continue
				}
				neighbor := -1
				if edge.From == vertex {
					neighbor = edge.To
				} else if edge.To == vertex {
					neighbor = edge.From
				}
				if neighbor >= 0 && neighbor != ignoredVertex && !seen[neighbor] {
					seen[neighbor] = true
					queue = append(queue, neighbor)
				}
			}
		}
	}
	return components
}

func normalizedUndirectedEdge(edge UndirectedEdge) [2]int {
	if edge.From > edge.To {
		edge.From, edge.To = edge.To, edge.From
	}
	return [2]int{edge.From, edge.To}
}

func equalUndirectedEdges(a, b []UndirectedEdge) bool {
	if len(a) != len(b) {
		return false
	}
	left := make([][2]int, len(a))
	right := make([][2]int, len(b))
	for index, edge := range a {
		left[index] = normalizedUndirectedEdge(edge)
	}
	for index, edge := range b {
		right[index] = normalizedUndirectedEdge(edge)
	}
	sort.Slice(left, func(i, j int) bool {
		return left[i][0] < left[j][0] || left[i][0] == left[j][0] && left[i][1] < left[j][1]
	})
	sort.Slice(right, func(i, j int) bool {
		return right[i][0] < right[j][0] || right[i][0] == right[j][0] && right[i][1] < right[j][1]
	})
	for index := range left {
		if left[index] != right[index] {
			return false
		}
	}
	return true
}

func equalEdgeCounts(a, b map[[2]int]int) bool {
	if len(a) != len(b) {
		return false
	}
	for edge, count := range a {
		if b[edge] != count {
			return false
		}
	}
	return true
}
