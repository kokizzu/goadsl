package graph

import "testing"

const yenKShortestBenchmarkSide = 12
const yenKShortestBenchmarkK = 8

var yenKShortestBenchmarkChecksum int64

func BenchmarkYenKShortestPaths(b *testing.B) {
	vertexCount := yenKShortestBenchmarkSide * yenKShortestBenchmarkSide
	adjacency := make([][]Edge, vertexCount)
	addUndirected := func(from, to int, weight int64) {
		adjacency[from] = append(adjacency[from], Edge{To: to, Weight: weight})
		adjacency[to] = append(adjacency[to], Edge{To: from, Weight: weight})
	}
	for y := 0; y < yenKShortestBenchmarkSide; y++ {
		for x := 0; x < yenKShortestBenchmarkSide; x++ {
			from := y*yenKShortestBenchmarkSide + x
			if x+1 < yenKShortestBenchmarkSide {
				to := from + 1
				addUndirected(from, to, int64(1+(from*7+to*3)%9))
			}
			if y+1 < yenKShortestBenchmarkSide {
				to := from + yenKShortestBenchmarkSide
				addUndirected(from, to, int64(1+(from*5+to*11)%13))
			}
		}
	}
	graph, err := NewLooplessPathGraph(adjacency)
	if err != nil {
		b.Fatal(err)
	}
	expected, err := graph.KShortestPaths(0, vertexCount-1, yenKShortestBenchmarkK)
	if err != nil || len(expected) != yenKShortestBenchmarkK {
		b.Fatalf("reference paths = %d, %v; want %d", len(expected), err, yenKShortestBenchmarkK)
	}
	wantChecksum := yenKShortestPathsChecksum(expected)
	b.ReportAllocs()
	b.ResetTimer()
	for iteration := 0; iteration < b.N; iteration++ {
		paths, err := graph.KShortestPaths(0, vertexCount-1, yenKShortestBenchmarkK)
		if err != nil || len(paths) != yenKShortestBenchmarkK {
			b.Fatalf("iteration %d returned %d paths, %v", iteration, len(paths), err)
		}
		checksum := yenKShortestPathsChecksum(paths)
		if checksum != wantChecksum {
			b.Fatalf("iteration %d checksum = %d; want %d", iteration, checksum, wantChecksum)
		}
		yenKShortestBenchmarkChecksum = checksum
	}
}

func yenKShortestPathsChecksum(paths []LooplessPath) int64 {
	var checksum int64
	for _, path := range paths {
		checksum += path.Distance * 31
		for _, vertex := range path.Vertices {
			checksum += int64(vertex + 1)
		}
	}
	return checksum
}
