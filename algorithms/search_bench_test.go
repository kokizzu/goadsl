package algorithms

import (
	"slices"
	"testing"
)

const (
	searchComparisonSize       = 1 << 20
	searchComparisonQueryCount = 4096
)

var searchComparisonSink int64

type searchComparisonAlgorithm struct {
	name   string
	search func([]int64, int64) int
}

type searchComparisonWorkload struct {
	name   string
	data   []int64
	hits   []int64
	misses []int64
}

// BenchmarkSearchComparison compares Go search implementations with the same
// sorted arrays and deterministic hit/miss queries.
func BenchmarkSearchComparison(b *testing.B) {
	less := func(a, b int64) bool { return a < b }
	algorithms := []searchComparisonAlgorithm{
		{name: "SlicesBinarySearch", search: func(data []int64, target int64) int {
			at, found := slices.BinarySearch(data, target)
			if found {
				return at
			}
			return -1
		}},
		{name: "BinarySearch", search: func(data []int64, target int64) int {
			return BinarySearch(data, target, less)
		}},
		{name: "LowerBound", search: func(data []int64, target int64) int {
			at := LowerBound(data, target, less)
			if at < len(data) && data[at] == target {
				return at
			}
			return -1
		}},
		{name: "JumpSearch", search: func(data []int64, target int64) int {
			return JumpSearch(data, target, less)
		}},
		{name: "InterpolationSearch", search: func(data []int64, target int64) int {
			return InterpolationSearch(data, target)
		}},
	}
	workloads := []searchComparisonWorkload{
		newSearchComparisonWorkload("uniform", false),
		newSearchComparisonWorkload("duplicates", true),
	}

	for _, workload := range workloads {
		for _, querySet := range []struct {
			name    string
			queries []int64
			hit     bool
		}{
			{name: "hits", queries: workload.hits, hit: true},
			{name: "misses", queries: workload.misses},
		} {
			for _, algorithm := range algorithms {
				b.Run(workload.name+"/"+querySet.name+"/"+algorithm.name, func(b *testing.B) {
					for _, target := range querySet.queries {
						at := algorithm.search(workload.data, target)
						if querySet.hit {
							if at < 0 || at >= len(workload.data) || workload.data[at] != target {
								b.Fatalf("%s returned %d for present value %d", algorithm.name, at, target)
							}
						} else if at != -1 {
							b.Fatalf("%s returned %d for missing value %d", algorithm.name, at, target)
						}
					}
					b.ReportAllocs()
					b.ResetTimer()
					var sum int64
					for i := 0; i < b.N; i++ {
						sum += int64(algorithm.search(workload.data, querySet.queries[i%len(querySet.queries)]))
					}
					searchComparisonSink = sum
				})
			}
		}
	}
}

func newSearchComparisonWorkload(name string, duplicates bool) searchComparisonWorkload {
	data := make([]int64, searchComparisonSize)
	for index := range data {
		if duplicates {
			data[index] = int64(index / 4 * 3)
		} else {
			data[index] = int64(index * 3)
		}
	}
	hits := make([]int64, searchComparisonQueryCount)
	misses := make([]int64, searchComparisonQueryCount)
	state := uint64(0x534541524348)
	for index := range hits {
		state += 0x9e3779b97f4a7c15
		mixed := state
		mixed = (mixed ^ (mixed >> 30)) * 0xbf58476d1ce4e5b9
		mixed = (mixed ^ (mixed >> 27)) * 0x94d049bb133111eb
		mixed ^= mixed >> 31
		value := data[int(mixed%uint64(len(data)))]
		hits[index] = value
		misses[index] = value + 1
	}
	return searchComparisonWorkload{name: name, data: data, hits: hits, misses: misses}
}
