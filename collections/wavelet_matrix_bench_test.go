package collections

import (
	"slices"
	"testing"
)

const (
	waveletMatrixBenchSize    = 1 << 15
	waveletMatrixBenchWindow  = 1 << 11
	waveletMatrixBenchQueries = 512
)

type waveletMatrixBenchQuery struct {
	start int
	end   int
	k     int
	lower int64
	upper int64
}

type waveletMatrixBenchExpected struct {
	kth        int64
	countLess  int
	rangeCount int
}

var waveletMatrixBenchSink int64

func waveletMatrixBenchSplitMix64(state *uint64) uint64 {
	*state += 0x9e3779b97f4a7c15
	value := *state
	value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
	value = (value ^ (value >> 27)) * 0x94d049bb133111eb
	return value ^ (value >> 31)
}

func waveletMatrixBenchmarkFixture(b *testing.B) (*WaveletMatrix[int64], []waveletMatrixBenchQuery, []waveletMatrixBenchExpected) {
	b.Helper()
	input := make([]int64, waveletMatrixBenchSize)
	state := uint64(20261205)
	for index := range input {
		input[index] = int64(waveletMatrixBenchSplitMix64(&state) & ((1 << 20) - 1))
	}
	matrix, err := NewWaveletMatrix(input, func(a, b int64) bool { return a < b })
	if err != nil {
		b.Fatal(err)
	}

	queries := make([]waveletMatrixBenchQuery, waveletMatrixBenchQueries)
	expected := make([]waveletMatrixBenchExpected, len(queries))
	for index := range queries {
		start := (index * 7919) % (waveletMatrixBenchSize - waveletMatrixBenchWindow + 1)
		lower := int64((index*104729 + 17) & ((1 << 20) - 1))
		query := waveletMatrixBenchQuery{
			start: start,
			end:   start + waveletMatrixBenchWindow,
			k:     (index * 1543) % waveletMatrixBenchWindow,
			lower: lower,
			upper: lower + int64(1+(index*97)%4096),
		}
		queries[index] = query

		ordered := slices.Clone(input[query.start:query.end])
		slices.Sort(ordered)
		want := waveletMatrixBenchExpected{kth: ordered[query.k]}
		for _, value := range input[query.start:query.end] {
			if value < query.lower {
				want.countLess++
			}
			if value >= query.lower && value < query.upper {
				want.rangeCount++
			}
		}
		if got, ok := matrix.KthSmallest(query.start, query.end, query.k); !ok || got != want.kth {
			b.Fatalf("KthSmallest query %d = %d, %t; want %d", index, got, ok, want.kth)
		}
		if got, ok := matrix.CountLess(query.start, query.end, query.lower); !ok || got != want.countLess {
			b.Fatalf("CountLess query %d = %d, %t; want %d", index, got, ok, want.countLess)
		}
		if got, ok := matrix.RangeCount(query.start, query.end, query.lower, query.upper); !ok || got != want.rangeCount {
			b.Fatalf("RangeCount query %d = %d, %t; want %d", index, got, ok, want.rangeCount)
		}
		expected[index] = want
	}
	return matrix, queries, expected
}

func BenchmarkWaveletMatrixQueries(b *testing.B) {
	matrix, queries, expected := waveletMatrixBenchmarkFixture(b)
	var kthSum int64
	var lessSum, rangeSum int
	for _, result := range expected {
		kthSum += result.kth
		lessSum += result.countLess
		rangeSum += result.rangeCount
	}
	b.Run("KthSmallest", func(b *testing.B) {
		b.ReportAllocs()
		b.ResetTimer()
		for batch := 0; batch < b.N; batch++ {
			var checksum int64
			for _, query := range queries {
				value, _ := matrix.KthSmallest(query.start, query.end, query.k)
				checksum += value
			}
			if checksum != kthSum {
				b.Fatalf("KthSmallest checksum = %d; want %d", checksum, kthSum)
			}
			waveletMatrixBenchSink = checksum
		}
		b.ReportMetric(float64(b.Elapsed().Nanoseconds())/float64(b.N*len(queries)), "ns/query")
	})
	b.Run("CountLess", func(b *testing.B) {
		b.ReportAllocs()
		b.ResetTimer()
		for batch := 0; batch < b.N; batch++ {
			var checksum int
			for _, query := range queries {
				value, _ := matrix.CountLess(query.start, query.end, query.lower)
				checksum += value
			}
			if checksum != lessSum {
				b.Fatalf("CountLess checksum = %d; want %d", checksum, lessSum)
			}
			waveletMatrixBenchSink = int64(checksum)
		}
		b.ReportMetric(float64(b.Elapsed().Nanoseconds())/float64(b.N*len(queries)), "ns/query")
	})
	b.Run("RangeCount", func(b *testing.B) {
		b.ReportAllocs()
		b.ResetTimer()
		for batch := 0; batch < b.N; batch++ {
			var checksum int
			for _, query := range queries {
				value, _ := matrix.RangeCount(query.start, query.end, query.lower, query.upper)
				checksum += value
			}
			if checksum != rangeSum {
				b.Fatalf("RangeCount checksum = %d; want %d", checksum, rangeSum)
			}
			waveletMatrixBenchSink = int64(checksum)
		}
		b.ReportMetric(float64(b.Elapsed().Nanoseconds())/float64(b.N*len(queries)), "ns/query")
	})
}
