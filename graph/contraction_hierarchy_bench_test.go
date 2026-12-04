package graph

import (
	"fmt"
	"math"
	"testing"

	"github.com/kokizzu/goadsl/collections"
)

const contractionHierarchyBenchmarkSide = 24

var contractionHierarchyBenchmarkDistance int64

func BenchmarkContractionHierarchyComparison(b *testing.B) {
	vertexCount := contractionHierarchyBenchmarkSide * contractionHierarchyBenchmarkSide
	edges := make([]WeightedEdge, 0, vertexCount*4)
	adjacency := make([][]Edge, vertexCount)
	addUndirected := func(from, to int, weight int64) {
		edges = append(edges, WeightedEdge{From: from, To: to, Weight: weight}, WeightedEdge{From: to, To: from, Weight: weight})
		adjacency[from] = append(adjacency[from], Edge{To: to, Weight: weight})
		adjacency[to] = append(adjacency[to], Edge{To: from, Weight: weight})
	}
	for y := 0; y < contractionHierarchyBenchmarkSide; y++ {
		for x := 0; x < contractionHierarchyBenchmarkSide; x++ {
			from := y*contractionHierarchyBenchmarkSide + x
			if x+1 < contractionHierarchyBenchmarkSide {
				to := from + 1
				addUndirected(from, to, int64(1+(from*7+to*3)%9))
			}
			if y+1 < contractionHierarchyBenchmarkSide {
				to := from + contractionHierarchyBenchmarkSide
				addUndirected(from, to, int64(1+(from*5+to*11)%13))
			}
		}
	}
	index, err := BuildContractionHierarchy(vertexCount, edges)
	if err != nil {
		b.Fatal(err)
	}
	bidirectional, err := NewBidirectionalGraph(vertexCount, edges)
	if err != nil {
		b.Fatal(err)
	}
	landmarks, err := NewLandmarkIndex(vertexCount, edges, []int{
		0,
		contractionHierarchyBenchmarkSide - 1,
		vertexCount - contractionHierarchyBenchmarkSide,
		vertexCount - 1,
	})
	if err != nil {
		b.Fatal(err)
	}
	queries := make([][2]int, 128)
	for query := range queries {
		source := query * 37 % vertexCount
		queries[query] = [2]int{source, vertexCount - 1 - source}
	}
	for query, pair := range queries {
		want := contractionHierarchyDirectDistance(adjacency, pair[0], pair[1])
		got, ok := index.Distance(pair[0], pair[1])
		if !ok || got != want {
			b.Fatalf("query %d: hierarchy distance = %d, %t; want %d", query, got, ok, want)
		}
		got, ok = bidirectional.Distance(pair[0], pair[1])
		if !ok || got != want {
			b.Fatalf("query %d: bidirectional distance = %d, %t; want %d", query, got, ok, want)
		}
		got, ok = landmarks.Distance(pair[0], pair[1])
		if !ok || got != want {
			b.Fatalf("query %d: landmark A* distance = %d, %t; want %d", query, got, ok, want)
		}
	}

	for _, method := range []struct {
		name string
		run  func(int) int64
	}{
		{name: "Contraction_hierarchy", run: func(query int) int64 {
			source, target := queries[query][0], queries[query][1]
			distance, ok := index.Distance(source, target)
			if !ok {
				panic("hierarchy lost a reachable grid route")
			}
			return distance
		}},
		{name: "Bidirectional_Dijkstra", run: func(query int) int64 {
			distance, ok := bidirectional.Distance(queries[query][0], queries[query][1])
			if !ok {
				panic("bidirectional search lost a reachable grid route")
			}
			return distance
		}},
		{name: "Landmark_A_star", run: func(query int) int64 {
			distance, ok := landmarks.Distance(queries[query][0], queries[query][1])
			if !ok {
				panic("landmark A* lost a reachable grid route")
			}
			return distance
		}},
		{name: "Dijkstra", run: func(query int) int64 {
			return contractionHierarchyDirectDistance(adjacency, queries[query][0], queries[query][1])
		}},
	} {
		b.Run(fmt.Sprintf("%s_N=%d", method.name, vertexCount), func(b *testing.B) {
			b.ReportAllocs()
			b.ResetTimer()
			for iteration := 0; iteration < b.N; iteration++ {
				query := iteration % len(queries)
				contractionHierarchyBenchmarkDistance = method.run(query)
			}
		})
	}
}

func contractionHierarchyDirectDistance(adjacency [][]Edge, source, target int) int64 {
	distance := make([]int64, len(adjacency))
	for vertex := range distance {
		distance[vertex] = math.MaxInt64
	}
	distance[source] = 0
	queue := collections.NewHeap(func(left, right candidate) bool {
		if left.distance != right.distance {
			return left.distance < right.distance
		}
		return left.vertex < right.vertex
	})
	queue.Push(candidate{vertex: source})
	for !queue.Empty() {
		current, _ := queue.Pop()
		if current.distance != distance[current.vertex] {
			continue
		}
		if current.vertex == target {
			return current.distance
		}
		for _, edge := range adjacency[current.vertex] {
			if current.distance > math.MaxInt64-edge.Weight {
				continue
			}
			candidateDistance := current.distance + edge.Weight
			if candidateDistance >= distance[edge.To] {
				continue
			}
			distance[edge.To] = candidateDistance
			queue.Push(candidate{vertex: edge.To, distance: candidateDistance})
		}
	}
	return math.MaxInt64
}
