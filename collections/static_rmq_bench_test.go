package collections

import "testing"

const (
	staticRMQBenchSize    = 1 << 15
	staticRMQBenchQueries = 1 << 11
	staticRMQBenchMaxSpan = 1 << 11
)

type staticRMQBenchQuery struct {
	start int
	end   int
}

var staticRMQBenchSink int64

func staticRMQBenchSplitMix64(state *uint64) uint64 {
	*state += 0x9e3779b97f4a7c15
	value := *state
	value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
	value = (value ^ (value >> 27)) * 0x94d049bb133111eb
	return value ^ (value >> 31)
}

func staticRMQBenchmarkFixture(b *testing.B) (
	[]int64,
	[]staticRMQBenchQuery,
	[]int64,
	*FischerHeunRMQ[int64],
	*DisjointSparseTable[int64],
	*SegmentTree[int64],
) {
	b.Helper()
	values := make([]int64, staticRMQBenchSize)
	state := uint64(20261205)
	for index := range values {
		high := staticRMQBenchSplitMix64(&state) & ((1 << 32) - 1)
		values[index] = int64(high*staticRMQBenchSize + uint64(index))
	}

	less := func(a, b int64) bool { return a < b }
	minimum := func(a, b int64) int64 {
		if a < b {
			return a
		}
		return b
	}
	fischerHeun, err := NewFischerHeunRMQ(values, less)
	if err != nil {
		b.Fatal(err)
	}
	disjoint, err := NewDisjointSparseTable(values, int64(1<<63-1), minimum)
	if err != nil {
		b.Fatal(err)
	}
	segment, err := NewSegmentTree(values, int64(1<<63-1), minimum)
	if err != nil {
		b.Fatal(err)
	}

	queries := make([]staticRMQBenchQuery, staticRMQBenchQueries)
	expected := make([]int64, len(queries))
	for index := range queries {
		start := (index * 7919) % (staticRMQBenchSize - staticRMQBenchMaxSpan + 1)
		span := 1 + (index*104729)%staticRMQBenchMaxSpan
		query := staticRMQBenchQuery{start: start, end: start + span}
		queries[index] = query
		want := values[start]
		for _, value := range values[start+1 : query.end] {
			if value < want {
				want = value
			}
		}
		minimumIndex, ok := fischerHeun.MinIndex(query.start, query.end)
		if !ok {
			b.Fatalf("FischerHeun query %d returned no result", index)
		}
		if got := values[minimumIndex]; got != want {
			b.Fatalf("FischerHeun query %d = %d; want %d", index, got, want)
		}
		if got, ok := disjoint.Query(query.start, query.end); !ok || got != want {
			b.Fatalf("DisjointSparseTable query %d = %d, %t; want %d", index, got, ok, want)
		}
		if got, ok := segment.Prod(query.start, query.end); !ok || got != want {
			b.Fatalf("SegmentTree query %d = %d, %t; want %d", index, got, ok, want)
		}
		expected[index] = want
	}
	return values, queries, expected, fischerHeun, disjoint, segment
}

func staticRMQExpectedSum(values []int64) int64 {
	var sum int64
	for _, value := range values {
		sum += value
	}
	return sum
}

func BenchmarkStaticRMQComparison(b *testing.B) {
	values, queries, expected, fischerHeun, disjoint, segment := staticRMQBenchmarkFixture(b)
	expectedSum := staticRMQExpectedSum(expected)
	b.Run("FischerHeun", func(b *testing.B) {
		b.ReportAllocs()
		b.ResetTimer()
		for batch := 0; batch < b.N; batch++ {
			var checksum int64
			for _, query := range queries {
				index, _ := fischerHeun.MinIndex(query.start, query.end)
				checksum += values[index]
			}
			if checksum != expectedSum {
				b.Fatalf("FischerHeun checksum = %d; want %d", checksum, expectedSum)
			}
			staticRMQBenchSink = checksum
		}
		b.ReportMetric(float64(b.Elapsed().Nanoseconds())/float64(b.N*len(queries)), "ns/query")
	})
	b.Run("DisjointSparseTable", func(b *testing.B) {
		b.ReportAllocs()
		b.ResetTimer()
		for batch := 0; batch < b.N; batch++ {
			var checksum int64
			for _, query := range queries {
				value, _ := disjoint.Query(query.start, query.end)
				checksum += value
			}
			if checksum != expectedSum {
				b.Fatalf("DisjointSparseTable checksum = %d; want %d", checksum, expectedSum)
			}
			staticRMQBenchSink = checksum
		}
		b.ReportMetric(float64(b.Elapsed().Nanoseconds())/float64(b.N*len(queries)), "ns/query")
	})
	b.Run("SegmentTree", func(b *testing.B) {
		b.ReportAllocs()
		b.ResetTimer()
		for batch := 0; batch < b.N; batch++ {
			var checksum int64
			for _, query := range queries {
				value, _ := segment.Prod(query.start, query.end)
				checksum += value
			}
			if checksum != expectedSum {
				b.Fatalf("SegmentTree checksum = %d; want %d", checksum, expectedSum)
			}
			staticRMQBenchSink = checksum
		}
		b.ReportMetric(float64(b.Elapsed().Nanoseconds())/float64(b.N*len(queries)), "ns/query")
	})
}
