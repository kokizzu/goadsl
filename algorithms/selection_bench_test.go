package algorithms

import (
	"fmt"
	"testing"
)

const selectionWorkloadSize = 32768

var selectionResultSink int64

func selectionBenchmarkInput() []int64 {
	values := make([]int64, selectionWorkloadSize)
	for index := range values {
		values[index] = (int64(index)*1103515245 + 12345) % 2147483648
	}
	return values
}

func BenchmarkSelectNthComparison(b *testing.B) {
	input := selectionBenchmarkInput()
	less := func(a, b int64) bool { return a < b }
	nth := len(input) / 2
	for _, method := range []struct {
		name string
		run  func([]int64) int64
	}{
		{name: "Introselect", run: func(values []int64) int64 {
			if !SelectNth(values, nth, less) {
				panic("SelectNth rejected the benchmark index")
			}
			return values[nth]
		}},
		{name: "PDQ-sort_baseline", run: func(values []int64) int64 {
			PDQSort(values, less)
			return values[nth]
		}},
	} {
		b.Run(fmt.Sprintf("%s_N=%d", method.name, len(input)), func(b *testing.B) {
			values := make([]int64, len(input))
			b.ReportAllocs()
			b.ResetTimer()
			var checksum int64
			for iteration := 0; iteration < b.N; iteration++ {
				copy(values, input)
				checksum ^= method.run(values)
			}
			selectionResultSink = checksum
		})
	}
}
