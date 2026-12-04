package algorithms

import (
	"math/rand"
	"slices"
	"sort"
	"testing"
)

const sortComparisonSize = 4096

var sortComparisonSink int64

type sortComparisonAlgorithm struct {
	name string
	sort func([]int64)
}

// BenchmarkSortComparison compares the Go sorting implementations on the
// same deterministic inputs. Input restoration is outside the timed region.
func BenchmarkSortComparison(b *testing.B) {
	less := func(a, b int64) bool { return a < b }
	algorithms := []sortComparisonAlgorithm{
		{name: "GoSlicesSort", sort: func(data []int64) { slices.Sort(data) }},
		{name: "InsertionSort", sort: func(data []int64) { InsertionSort(data, less) }},
		{name: "CocktailSort", sort: func(data []int64) { CocktailSort(data, less) }},
		{name: "CombSort", sort: func(data []int64) { CombSort(data, less) }},
		{name: "ShellSort", sort: func(data []int64) { ShellSort(data, less) }},
		{name: "HeapSort", sort: func(data []int64) { HeapSort(data, less) }},
		{name: "QuickSort", sort: func(data []int64) { QuickSort(data, less) }},
		{name: "PDQSort", sort: func(data []int64) { PDQSort(data, less) }},
		{name: "TimSort", sort: func(data []int64) { TimSort(data, less) }},
		{name: "StableMergeSort", sort: func(data []int64) { StableMergeSort(data, less) }},
		{name: "InPlaceMergeSort", sort: func(data []int64) { InPlaceMergeSort(data, less) }},
		{name: "RadixSortInt64", sort: func(data []int64) { RadixSortInt64(data, func(value int64) int64 { return value }) }},
	}

	for _, pattern := range []string{"random", "sorted", "reverse", "duplicates"} {
		input := sortComparisonInput(pattern, sortComparisonSize)
		b.Run(pattern, func(b *testing.B) {
			for _, algorithm := range algorithms {
				b.Run(algorithm.name, func(b *testing.B) {
					check := slices.Clone(input)
					algorithm.sort(check)
					if !slices.IsSorted(check) {
						b.Fatalf("%s did not sort the %s input", algorithm.name, pattern)
					}
					data := make([]int64, len(input))
					b.ReportAllocs()
					b.SetBytes(int64(len(input)) * 8)
					b.ResetTimer()
					for range b.N {
						b.StopTimer()
						copy(data, input)
						b.StartTimer()
						algorithm.sort(data)
					}
					sortComparisonSink = data[len(data)/2]
				})
			}
		})
	}
}

func sortComparisonInput(pattern string, length int) []int64 {
	rng := rand.New(rand.NewSource(0x534f5254))
	data := make([]int64, length)
	for index := range data {
		if pattern == "duplicates" {
			data[index] = int64(rng.Intn(32) - 16)
		} else {
			data[index] = int64(rng.Uint64())
		}
	}
	if pattern == "sorted" || pattern == "reverse" {
		sort.Slice(data, func(i, j int) bool { return data[i] < data[j] })
		if pattern == "reverse" {
			for left, right := 0, len(data)-1; left < right; left, right = left+1, right-1 {
				data[left], data[right] = data[right], data[left]
			}
		}
	}
	return data
}
