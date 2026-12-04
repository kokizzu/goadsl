package algorithms

import (
	"math/rand"
	"slices"
	"sort"
	"testing"
)

var intLess = func(a, b int) bool { return a < b }

func TestSortsAgainstStandardLibrary(t *testing.T) {
	algorithms := map[string]func([]int, Less[int]){
		"insertion": InsertionSort[int],
		"cocktail":  CocktailSort[int],
		"comb":      CombSort[int],
		"shell":     ShellSort[int],
		"heap":      HeapSort[int],
		"quick":     QuickSort[int],
		"pdq":       PDQSort[int],
		"tim":       TimSort[int],
		"stable":    StableMergeSort[int],
		"in-place":  InPlaceMergeSort[int],
	}
	for name, algorithm := range algorithms {
		t.Run(name, func(t *testing.T) {
			for size := 0; size < 96; size++ {
				input := make([]int, size)
				rng := rand.New(rand.NewSource(int64(size)))
				for i := range input {
					input[i] = rng.Intn(17) - 8
				}
				want := slices.Clone(input)
				sort.Ints(want)
				algorithm(input, intLess)
				if !slices.Equal(input, want) {
					t.Fatalf("size %d: got %v, want %v", size, input, want)
				}
			}
		})
	}
}

func TestRadixSortUint64StabilityAndKeyCaching(t *testing.T) {
	type item struct {
		key   uint64
		order int
	}
	data := []item{
		{key: ^uint64(0), order: 0},
		{key: 0x1200000000000001, order: 1},
		{key: 7, order: 2},
		{key: 0x1200000000000001, order: 3},
		{key: 0, order: 4},
		{key: 7, order: 5},
		{key: 1 << 63, order: 6},
	}
	want := slices.Clone(data)
	sort.SliceStable(want, func(a, b int) bool { return want[a].key < want[b].key })
	keyCalls := 0
	RadixSortUint64(data, func(value item) uint64 {
		keyCalls++
		return value.key
	})
	if keyCalls != len(data) {
		t.Fatalf("key function called %d times, want once per item (%d)", keyCalls, len(data))
	}
	if !slices.Equal(data, want) {
		t.Fatalf("got %v, want stable order %v", data, want)
	}
}

func TestRadixSortInt64StableAndRandomized(t *testing.T) {
	type item struct {
		key   int64
		order int
	}
	data := []item{
		{key: 1<<63 - 1, order: 0},
		{key: -1, order: 1},
		{key: 0, order: 2},
		{key: -1 << 63, order: 3},
		{key: 1, order: 4},
		{key: -1, order: 5},
	}
	want := slices.Clone(data)
	sort.SliceStable(want, func(a, b int) bool { return want[a].key < want[b].key })
	RadixSortInt64(data, func(value item) int64 { return value.key })
	if !slices.Equal(data, want) {
		t.Fatalf("signed extremes: got %v, want %v", data, want)
	}

	rng := rand.New(rand.NewSource(20261204))
	data = make([]item, 4096)
	for index := range data {
		data[index] = item{key: int64(rng.Intn(129) - 64), order: index}
	}
	want = slices.Clone(data)
	sort.SliceStable(want, func(a, b int) bool { return want[a].key < want[b].key })
	RadixSortInt64(data, func(value item) int64 { return value.key })
	if !slices.Equal(data, want) {
		t.Fatal("randomized signed result differs from stable reference")
	}
}

func TestRadixSortEmptySingletonAndEqualKeys(t *testing.T) {
	RadixSortUint64([]int(nil), func(value int) uint64 { return uint64(value) })
	one := []int{17}
	RadixSortUint64(one, func(value int) uint64 { return uint64(value) })
	if !slices.Equal(one, []int{17}) {
		t.Fatalf("singleton changed: %v", one)
	}
	equal := []int{4, 2, 9, 1}
	RadixSortUint64(equal, func(int) uint64 { return 5 })
	if !slices.Equal(equal, []int{4, 2, 9, 1}) {
		t.Fatalf("equal keys lost their stable order: %v", equal)
	}
}

func TestTimSortStabilityAndNaturalRuns(t *testing.T) {
	type item struct {
		key, order int
	}
	data := make([]item, 256)
	for i := range data {
		data[i] = item{key: (i*73 + i/9) % 17, order: i}
	}
	TimSort(data, func(a, b item) bool { return a.key < b.key })
	for i := 1; i < len(data); i++ {
		if data[i-1].key > data[i].key {
			t.Fatalf("keys are out of order at %d: %v", i, data)
		}
		if data[i-1].key == data[i].key && data[i-1].order > data[i].order {
			t.Fatalf("equal keys lost input order at %d: %v", i, data)
		}
	}
}

func TestTimSortAdversarialShapes(t *testing.T) {
	const size = 10000
	shapes := []struct {
		name string
		fill func([]int)
	}{
		{"ascending", func(data []int) {
			for i := range data {
				data[i] = i
			}
		}},
		{"descending", func(data []int) {
			for i := range data {
				data[i] = len(data) - i
			}
		}},
		{"equal", func(data []int) {
			for i := range data {
				data[i] = 7
			}
		}},
		{"organ pipe", func(data []int) {
			for i := range data {
				if i <= len(data)/2 {
					data[i] = i
				} else {
					data[i] = len(data) - i
				}
			}
		}},
		{"sawtooth", func(data []int) {
			for i := range data {
				data[i] = i % 97
			}
		}},
		{"few values", func(data []int) {
			for i := range data {
				data[i] = (i*7919 + i/7) % 19
			}
		}},
		{"sparse inversions", func(data []int) {
			for i := range data {
				data[i] = i
			}
			for i := 257; i+1 < len(data); i += 509 {
				data[i], data[i+1] = data[i+1], data[i]
			}
		}},
		{"deterministic permutation", func(data []int) {
			for i := range data {
				data[i] = (i * 7919) % len(data)
			}
		}},
	}
	for _, shape := range shapes {
		t.Run(shape.name, func(t *testing.T) {
			data := make([]int, size)
			shape.fill(data)
			want := slices.Clone(data)
			sort.Ints(want)
			TimSort(data, intLess)
			if !slices.Equal(data, want) {
				t.Fatalf("result differs from standard sort for %s", shape.name)
			}
		})
	}
}

func TestPDQSortAdversarialShapes(t *testing.T) {
	const size = 10000
	shapes := []struct {
		name string
		fill func([]int)
	}{
		{"ascending", func(data []int) {
			for i := range data {
				data[i] = i
			}
		}},
		{"descending", func(data []int) {
			for i := range data {
				data[i] = len(data) - i
			}
		}},
		{"all equal", func(data []int) {
			for i := range data {
				data[i] = 7
			}
		}},
		{"organ pipe", func(data []int) {
			for i := range data {
				if i <= len(data)/2 {
					data[i] = i
				} else {
					data[i] = len(data) - i
				}
			}
		}},
		{"few values", func(data []int) {
			for i := range data {
				data[i] = (i*7919 + i/7) % 19
			}
		}},
		{"sawtooth", func(data []int) {
			for i := range data {
				data[i] = i % 97
			}
		}},
		{"sorted with sparse inversions", func(data []int) {
			for i := range data {
				data[i] = i
			}
			for i := 257; i+1 < len(data); i += 509 {
				data[i], data[i+1] = data[i+1], data[i]
			}
		}},
		{"deterministic permutation", func(data []int) {
			for i := range data {
				data[i] = (i * 7919) % len(data)
			}
		}},
	}
	for _, shape := range shapes {
		t.Run(shape.name, func(t *testing.T) {
			data := make([]int, size)
			shape.fill(data)
			want := slices.Clone(data)
			sort.Ints(want)
			PDQSort(data, intLess)
			if !slices.Equal(data, want) {
				t.Fatalf("result differs from standard sort for %s", shape.name)
			}
		})
	}
}

func TestQuickSortAdversarialShapes(t *testing.T) {
	for _, shape := range []struct {
		name string
		fill func([]int)
	}{
		{"ascending", func(a []int) {
			for i := range a {
				a[i] = i
			}
		}},
		{"descending", func(a []int) {
			for i := range a {
				a[i] = len(a) - i
			}
		}},
		{"equal", func(a []int) {
			for i := range a {
				a[i] = 3
			}
		}},
	} {
		t.Run(shape.name, func(t *testing.T) {
			data := make([]int, 10000)
			shape.fill(data)
			QuickSort(data, intLess)
			if !sort.IntsAreSorted(data) {
				t.Fatal("result is not sorted")
			}
		})
	}
}

func TestStableSortsPreserveEqualOrder(t *testing.T) {
	type item struct{ key, sequence int }
	less := func(a, b item) bool { return a.key < b.key }
	for name, algorithm := range map[string]func([]item, Less[item]){
		"insertion": InsertionSort[item],
		"cocktail":  CocktailSort[item],
		"merge":     StableMergeSort[item],
		"in-place":  InPlaceMergeSort[item],
	} {
		t.Run(name, func(t *testing.T) {
			data := []item{{1, 0}, {0, 1}, {1, 2}, {0, 3}, {1, 4}, {0, 5}}
			algorithm(data, less)
			for i := 1; i < len(data); i++ {
				if data[i-1].key > data[i].key || (data[i-1].key == data[i].key && data[i-1].sequence > data[i].sequence) {
					t.Fatalf("stability/order violated: %+v", data)
				}
			}
		})
	}
}

func TestSearchAlgorithms(t *testing.T) {
	data := []int{-10, -4, -4, 0, 3, 3, 3, 9, 20}
	for i, value := range data {
		for name, search := range map[string]func([]int, int, Less[int]) int{
			"binary": BinarySearch[int],
			"jump":   JumpSearch[int],
		} {
			got := search(data, value, intLess)
			if got < 0 || data[got] != value {
				t.Errorf("%s search of %d failed: %d", name, value, got)
			}
		}
		if got := LowerBound(data, value, intLess); data[got] != value {
			t.Errorf("lower bound of %d at position %d", value, got)
		}
		if i > 0 && data[i] < data[i-1] {
			t.Fatal("bad fixture")
		}
	}
	for _, missing := range []int{-11, -3, 1, 21} {
		if BinarySearch(data, missing, intLess) != -1 || JumpSearch(data, missing, intLess) != -1 {
			t.Errorf("found absent value %d", missing)
		}
	}
}

func TestInterpolationSearchHandlesSignedExtremesAndDuplicates(t *testing.T) {
	data := []int64{-1 << 63, -7, -7, 0, 1, (1 << 62) - 1, 1<<63 - 1}
	for _, value := range data {
		got := InterpolationSearch(data, value)
		if got < 0 || data[got] != value {
			t.Errorf("search(%d) = %d", value, got)
		}
	}
	if got := InterpolationSearch(data, 2); got != -1 {
		t.Errorf("absent target returned %d", got)
	}
}
