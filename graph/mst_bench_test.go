package graph

import "testing"

const mstBenchmarkVertices = 4096
const mstBenchmarkEdges = 32768

var mstBenchmarkResultWeight int64
var mstBenchmarkResultForest []WeightedEdge

func mstBenchmarkInput() []WeightedEdge {
	state := uint64(20261204)
	next := func() uint64 {
		state += 0x9e3779b97f4a7c15
		value := state
		value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
		value = (value ^ (value >> 27)) * 0x94d049bb133111eb
		return value ^ (value >> 31)
	}

	edges := make([]WeightedEdge, 0, mstBenchmarkEdges)
	for vertex := 0; vertex < mstBenchmarkVertices-1; vertex++ {
		edges = append(edges, WeightedEdge{From: vertex, To: vertex + 1, Weight: int64(next()%2_000_000_001) - 1_000_000_000})
	}
	for len(edges) < mstBenchmarkEdges {
		edges = append(edges, WeightedEdge{
			From:   int(next() % mstBenchmarkVertices),
			To:     int(next() % mstBenchmarkVertices),
			Weight: int64(next()%2_000_000_001) - 1_000_000_000,
		})
	}
	return edges
}

func BenchmarkMSTKruskal(b *testing.B) {
	benchmarkMST(b, Kruskal)
}

func BenchmarkMSTBoruvka(b *testing.B) {
	benchmarkMST(b, Boruvka)
}

func BenchmarkMSTPrim(b *testing.B) {
	benchmarkMST(b, Prim)
}

func benchmarkMST(b *testing.B, algorithm func(int, []WeightedEdge) (int64, []WeightedEdge, error)) {
	edges := mstBenchmarkInput()
	wantWeight, wantForest, err := Kruskal(mstBenchmarkVertices, edges)
	if err != nil {
		b.Fatal(err)
	}
	if gotWeight, gotForest, err := algorithm(mstBenchmarkVertices, edges); err != nil || gotWeight != wantWeight || len(gotForest) != len(wantForest) {
		b.Fatalf("algorithm differs from Kruskal: weight=%d edges=%d err=%v; want weight=%d edges=%d", gotWeight, len(gotForest), err, wantWeight, len(wantForest))
	}

	b.ReportAllocs()
	b.ResetTimer()
	for range b.N {
		gotWeight, gotForest, err := algorithm(mstBenchmarkVertices, edges)
		if err != nil {
			b.Fatal(err)
		}
		mstBenchmarkResultWeight = gotWeight
		mstBenchmarkResultForest = gotForest
	}
	b.StopTimer()
	if mstBenchmarkResultWeight != wantWeight || len(mstBenchmarkResultForest) != len(wantForest) {
		b.Fatalf("algorithm result = %d edges=%d; want %d edges=%d", mstBenchmarkResultWeight, len(mstBenchmarkResultForest), wantWeight, len(wantForest))
	}
}
