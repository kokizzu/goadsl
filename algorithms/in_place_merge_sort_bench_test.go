package algorithms

import (
	"fmt"
	"slices"
	"testing"
)

type inPlaceMergeBenchItem32 struct {
	key, position int64
	payload       [16]byte
}

type inPlaceMergeBenchItem64 struct {
	key, position int64
	payload       [48]byte
}

type inPlaceMergeBenchItem128 struct {
	key, position int64
	payload       [112]byte
}

type inPlaceMergeBenchAlgorithm[T comparable] struct {
	name string
	sort func([]T)
}

var inPlaceMergeBenchSink int64

// BenchmarkInPlaceMergeSort compares rotation, insertion, hybrid, buffered,
// and standard-library stable sorting on identical deterministic inputs.
func BenchmarkInPlaceMergeSort(b *testing.B) {
	for _, size := range []int{16, 32, 128, 1_024, 10_000, 100_000, 1_000_000} {
		for _, pattern := range []string{"random", "ascending", "descending", "nearly-sorted", "duplicate-heavy", "all-identical", "two-interleaved-runs"} {
			keys := inPlaceMergeBenchKeys(size, pattern)
			b.Run(fmt.Sprintf("int64/N=%d/%s", size, pattern), func(b *testing.B) {
				benchmarkInPlaceMergeType(b, keys, func(key int64, _ int) int64 { return key }, func(a, c int64) bool { return a < c })
			})
			b.Run(fmt.Sprintf("struct32/N=%d/%s", size, pattern), func(b *testing.B) {
				benchmarkInPlaceMergeType(b, keys, func(key int64, position int) inPlaceMergeBenchItem32 {
					item := inPlaceMergeBenchItem32{key: key, position: int64(position)}
					for i := range item.payload {
						item.payload[i] = byte((position*31 + i*17) % 251)
					}
					return item
				}, func(a, c inPlaceMergeBenchItem32) bool { return a.key < c.key })
			})
			b.Run(fmt.Sprintf("struct64/N=%d/%s", size, pattern), func(b *testing.B) {
				benchmarkInPlaceMergeType(b, keys, func(key int64, position int) inPlaceMergeBenchItem64 {
					item := inPlaceMergeBenchItem64{key: key, position: int64(position)}
					for i := range item.payload {
						item.payload[i] = byte((position*31 + i*17) % 251)
					}
					return item
				}, func(a, c inPlaceMergeBenchItem64) bool { return a.key < c.key })
			})
			b.Run(fmt.Sprintf("struct128/N=%d/%s", size, pattern), func(b *testing.B) {
				benchmarkInPlaceMergeType(b, keys, func(key int64, position int) inPlaceMergeBenchItem128 {
					item := inPlaceMergeBenchItem128{key: key, position: int64(position)}
					for i := range item.payload {
						item.payload[i] = byte((position*31 + i*17) % 251)
					}
					return item
				}, func(a, c inPlaceMergeBenchItem128) bool { return a.key < c.key })
			})
		}
	}
}

func benchmarkInPlaceMergeType[T comparable](b *testing.B, keys []int64, makeItem func(int64, int) T, less Less[T]) {
	input := make([]T, len(keys))
	for i, key := range keys {
		input[i] = makeItem(key, i)
	}
	expected := slices.Clone(input)
	slices.SortStableFunc(expected, func(a, c T) int {
		if less(a, c) {
			return -1
		}
		if less(c, a) {
			return 1
		}
		return 0
	})
	batchSize := max(1, 1<<16/max(1, len(input)))
	batchSize = min(batchSize, 256)
	batch := make([][]T, batchSize)
	for i := range batch {
		batch[i] = make([]T, len(input))
	}
	maxInt := int(^uint(0) >> 1)
	algorithms := []inPlaceMergeBenchAlgorithm[T]{
		{name: "OriginalRotation", sort: func(data []T) { inPlaceMergeSortWithThreshold(data, less, 0) }},
		{name: "Hybrid8", sort: func(data []T) { inPlaceMergeSortWithThreshold(data, less, 8) }},
		{name: "Hybrid16", sort: func(data []T) { inPlaceMergeSortWithThreshold(data, less, 16) }},
		{name: "Hybrid32", sort: func(data []T) { inPlaceMergeSortWithThreshold(data, less, 32) }},
		{name: "Hybrid64", sort: func(data []T) { inPlaceMergeSortWithThreshold(data, less, 64) }},
		{name: "Hybrid128", sort: func(data []T) { inPlaceMergeSortWithThreshold(data, less, 128) }},
		{name: "Hybrid256", sort: func(data []T) { inPlaceMergeSortWithThreshold(data, less, 256) }},
		{name: "Hybrid512", sort: func(data []T) { inPlaceMergeSortWithThreshold(data, less, 512) }},
		{name: "SymMerge0", sort: func(data []T) { inPlaceMergeSymmetricSortWithThreshold(data, less, 0) }},
		{name: "SymMerge8", sort: func(data []T) { inPlaceMergeSymmetricSortWithThreshold(data, less, 8) }},
		{name: "SymMerge16", sort: func(data []T) { inPlaceMergeSymmetricSortWithThreshold(data, less, 16) }},
		{name: "SymMerge32", sort: func(data []T) { inPlaceMergeSymmetricSortWithThreshold(data, less, 32) }},
		{name: "SymMerge64", sort: func(data []T) { inPlaceMergeSymmetricSortWithThreshold(data, less, 64) }},
		{name: "SymMerge128", sort: func(data []T) { inPlaceMergeSymmetricSortWithThreshold(data, less, 128) }},
		{name: "SymMerge256", sort: func(data []T) { inPlaceMergeSymmetricSortWithThreshold(data, less, 256) }},
		{name: "SymMerge512", sort: func(data []T) { inPlaceMergeSymmetricSortWithThreshold(data, less, 512) }},
		{name: "StableMergeSort", sort: func(data []T) { StableMergeSort(data, less) }},
		{name: "SlicesSortStableFunc", sort: func(data []T) {
			slices.SortStableFunc(data, func(a, c T) int {
				if less(a, c) {
					return -1
				}
				if less(c, a) {
					return 1
				}
				return 0
			})
		}},
	}
	if len(keys) <= 128 {
		algorithms = append(algorithms, inPlaceMergeBenchAlgorithm[T]{
			name: "PureInsertion",
			sort: func(data []T) { inPlaceMergeSortWithThreshold(data, less, maxInt) },
		})
	}

	for _, algorithm := range algorithms {
		b.Run(algorithm.name, func(b *testing.B) {
			b.ReportAllocs()
			b.ResetTimer()
			lastCount := 0
			for start := 0; start < b.N; start += batchSize {
				b.StopTimer()
				count := min(batchSize, b.N-start)
				lastCount = count
				for i := 0; i < count; i++ {
					copy(batch[i], input)
				}
				b.StartTimer()
				for i := 0; i < count; i++ {
					algorithm.sort(batch[i])
				}
			}
			b.StopTimer()
			for _, work := range batch[:lastCount] {
				if !slices.Equal(work, expected) {
					b.Fatalf("%s produced an incorrect or unstable timed result", algorithm.name)
				}
			}
			if len(batch) != 0 {
				inPlaceMergeBenchSink = int64(len(batch[0]))
			}
		})
	}
}

func inPlaceMergeBenchKeys(size int, pattern string) []int64 {
	keys := make([]int64, size)
	state := uint64(20261205)
	next := func() uint64 {
		state += 0x9e3779b97f4a7c15
		value := state
		value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
		value = (value ^ (value >> 27)) * 0x94d049bb133111eb
		return value ^ (value >> 31)
	}

	switch pattern {
	case "ascending":
		for i := range keys {
			keys[i] = int64(i)
		}
	case "descending":
		for i := range keys {
			keys[i] = int64(size - i)
		}
	case "nearly-sorted":
		for i := range keys {
			keys[i] = int64(i)
		}
		swaps := size / 100
		if size > 1 && swaps == 0 {
			swaps = 1
		}
		for i := 0; i < swaps; i++ {
			a, c := int(next()%uint64(size)), int(next()%uint64(size))
			keys[a], keys[c] = keys[c], keys[a]
		}
	case "duplicate-heavy":
		for i := range keys {
			keys[i] = int64(next() % 32)
		}
	case "all-identical":
		for i := range keys {
			keys[i] = 7
		}
	case "two-interleaved-runs":
		firstRun := (size + 1) / 2
		for i := 0; i < firstRun; i++ {
			keys[i] = int64(i * 2)
		}
		for i := firstRun; i < size; i++ {
			keys[i] = int64((i-firstRun)*2 + 1)
		}
	default:
		for i := range keys {
			keys[i] = int64(next() >> 1)
		}
	}
	return keys
}
