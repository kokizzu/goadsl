package graph

import (
	"math"
	"testing"
)

const apspBenchmarkVertices = 256
const apspSparseFixtureChecksum uint64 = 0x8c3cb03f81e3b2db
const apspDenseFixtureChecksum uint64 = 0xd313cb6fee61c8cf

var apspBenchmarkChecksum uint64

type apspBenchmarkWorkload struct {
	name  string
	edges []WeightedEdge
}

func apspBenchmarkFixtures() []apspBenchmarkWorkload {
	return []apspBenchmarkWorkload{
		{name: "Sparse", edges: apspBenchmarkInput(apspBenchmarkVertices * 8)},
		{name: "Dense", edges: apspBenchmarkInput(apspBenchmarkVertices * 48)},
	}
}

func apspBenchmarkInput(edgeCount int) []WeightedEdge {
	state := uint64(20261205)
	next := func() uint64 {
		state += 0x9e3779b97f4a7c15
		value := state
		value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
		value = (value ^ (value >> 27)) * 0x94d049bb133111eb
		return value ^ (value >> 31)
	}

	potential := make([]int64, apspBenchmarkVertices)
	for vertex := range potential {
		potential[vertex] = int64(vertex*17 - 1000)
	}
	present := make([]bool, apspBenchmarkVertices*apspBenchmarkVertices)
	edges := make([]WeightedEdge, 0, edgeCount)
	add := func(from, to int) {
		present[from*apspBenchmarkVertices+to] = true
		reweightedCost := int64(next()%20) + 1
		edges = append(edges, WeightedEdge{
			From: from, To: to, Weight: reweightedCost + potential[to] - potential[from],
		})
	}
	for from := 0; from < apspBenchmarkVertices; from++ {
		add(from, (from+1)%apspBenchmarkVertices)
	}
	for len(edges) < edgeCount {
		from := int(next() % apspBenchmarkVertices)
		to := int(next() % apspBenchmarkVertices)
		if from == to || present[from*apspBenchmarkVertices+to] {
			continue
		}
		add(from, to)
	}
	return edges
}

func TestAPSPBenchmarkFixturesAgree(t *testing.T) {
	for _, workload := range apspBenchmarkFixtures() {
		wantChecksum := apspSparseFixtureChecksum
		if workload.name == "Dense" {
			wantChecksum = apspDenseFixtureChecksum
		}
		if gotChecksum := apspBenchmarkEdgeChecksum(workload.edges); gotChecksum != wantChecksum {
			t.Fatalf("%s fixture checksum = %016x, want %016x", workload.name, gotChecksum, wantChecksum)
		}
		floyd, err := FloydWarshall(apspBenchmarkVertices, workload.edges)
		if err != nil {
			t.Fatalf("%s Floyd-Warshall: %v", workload.name, err)
		}
		johnson, err := Johnson(apspBenchmarkVertices, workload.edges)
		if err != nil {
			t.Fatalf("%s Johnson: %v", workload.name, err)
		}
		if !equalDistanceMatrices(floyd, johnson) || !apspBenchmarkMatrixValid(floyd) {
			t.Fatalf("%s all-pairs results differ or contain unreachable vertices", workload.name)
		}
	}
}

func apspBenchmarkEdgeChecksum(edges []WeightedEdge) uint64 {
	checksum := uint64(14695981039346656037)
	add := func(value uint64) {
		checksum ^= value
		checksum *= 1099511628211
	}
	for _, edge := range edges {
		add(uint64(edge.From))
		add(uint64(edge.To))
		weight := edge.Weight
		if weight < 0 {
			add(uint64(-weight)*2 - 1)
		} else {
			add(uint64(weight) * 2)
		}
	}
	return checksum
}

func BenchmarkAllPairsShortestPathComparison(b *testing.B) {
	for _, workload := range apspBenchmarkFixtures() {
		want, err := FloydWarshall(apspBenchmarkVertices, workload.edges)
		if err != nil {
			b.Fatalf("%s Floyd-Warshall: %v", workload.name, err)
		}
		johnson, err := Johnson(apspBenchmarkVertices, workload.edges)
		if err != nil || !equalDistanceMatrices(want, johnson) || !apspBenchmarkMatrixValid(want) {
			b.Fatalf("%s Johnson differs from Floyd-Warshall: %v", workload.name, err)
		}

		b.Run(workload.name+"/FloydWarshall", func(b *testing.B) {
			b.ReportAllocs()
			b.ResetTimer()
			var got [][]int64
			var err error
			for iteration := 0; iteration < b.N; iteration++ {
				got, err = FloydWarshall(apspBenchmarkVertices, workload.edges)
			}
			b.StopTimer()
			if err != nil || !equalDistanceMatrices(got, want) {
				b.Fatalf("Floyd-Warshall result differs: %v", err)
			}
			apspBenchmarkChecksum = apspMatrixChecksum(got)
		})
		b.Run(workload.name+"/Johnson", func(b *testing.B) {
			b.ReportAllocs()
			b.ResetTimer()
			var got [][]int64
			var err error
			for iteration := 0; iteration < b.N; iteration++ {
				got, err = Johnson(apspBenchmarkVertices, workload.edges)
			}
			b.StopTimer()
			if err != nil || !equalDistanceMatrices(got, want) {
				b.Fatalf("Johnson result differs: %v", err)
			}
			apspBenchmarkChecksum = apspMatrixChecksum(got)
		})
	}
}

func apspBenchmarkMatrixValid(matrix [][]int64) bool {
	if len(matrix) != apspBenchmarkVertices {
		return false
	}
	for row := range matrix {
		if len(matrix[row]) != apspBenchmarkVertices || matrix[row][row] != 0 {
			return false
		}
		for _, distance := range matrix[row] {
			if distance == math.MaxInt64 {
				return false
			}
		}
	}
	return true
}

func apspMatrixChecksum(matrix [][]int64) uint64 {
	checksum := uint64(14695981039346656037)
	for _, row := range matrix {
		for _, distance := range row {
			checksum ^= uint64(distance)
			checksum *= 1099511628211
		}
	}
	return checksum
}
