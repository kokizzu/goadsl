package collections

import (
	"errors"
	"math/rand"
	"slices"
	"testing"
)

func TestWaveletMatrixQueries(t *testing.T) {
	values := []int64{5, 1, 2, 1, 7, 5, 0, -3, 2}
	matrix, err := NewWaveletMatrix(values, func(a, b int64) bool { return a < b })
	if err != nil {
		t.Fatalf("NewWaveletMatrix() error = %v", err)
	}
	values[0] = 99
	if matrix.Len() != 9 {
		t.Fatalf("Len() = %d; want 9", matrix.Len())
	}
	for index, want := range []int64{5, 1, 2, 1, 7, 5, 0, -3, 2} {
		if got, ok := matrix.Access(index); !ok || got != want {
			t.Fatalf("Access(%d) = %d, %t; want %d", index, got, ok, want)
		}
	}
	for start := 0; start <= matrix.Len(); start++ {
		for end := start; end <= matrix.Len(); end++ {
			sorted := slices.Clone([]int64{5, 1, 2, 1, 7, 5, 0, -3, 2}[start:end])
			slices.Sort(sorted)
			for k, want := range sorted {
				if got, ok := matrix.KthSmallest(start, end, k); !ok || got != want {
					t.Fatalf("KthSmallest(%d,%d,%d) = %d, %t; want %d", start, end, k, got, ok, want)
				}
			}
			for value := int64(-5); value <= 9; value++ {
				want := 0
				for _, item := range sorted {
					if item < value {
						want++
					}
				}
				if got, ok := matrix.CountLess(start, end, value); !ok || got != want {
					t.Fatalf("CountLess(%d,%d,%d) = %d, %t; want %d", start, end, value, got, ok, want)
				}
				upper := value + 3
				want = 0
				for _, item := range sorted {
					if item >= value && item < upper {
						want++
					}
				}
				if got, ok := matrix.RangeCount(start, end, value, upper); !ok || got != want {
					t.Fatalf("RangeCount(%d,%d,[%d,%d)) = %d, %t; want %d", start, end, value, upper, got, ok, want)
				}
			}
		}
	}
}

func TestWaveletMatrixAgainstRandomRanges(t *testing.T) {
	rng := rand.New(rand.NewSource(19840602))
	for trial := 0; trial < 200; trial++ {
		values := make([]int32, rng.Intn(60))
		for index := range values {
			values[index] = int32(rng.Intn(101) - 50)
		}
		matrix, err := NewWaveletMatrix(values, func(a, b int32) bool { return a < b })
		if err != nil {
			t.Fatalf("trial %d: NewWaveletMatrix() error = %v", trial, err)
		}
		for query := 0; query < 120; query++ {
			start := rng.Intn(len(values) + 1)
			end := start + rng.Intn(len(values)-start+1)
			wantValues := slices.Clone(values[start:end])
			slices.Sort(wantValues)
			for k, want := range wantValues {
				if got, ok := matrix.KthSmallest(start, end, k); !ok || got != want {
					t.Fatalf("trial %d query %d: KthSmallest(%d,%d,%d) = %d, %t; want %d", trial, query, start, end, k, got, ok, want)
				}
			}
			value := int32(rng.Intn(121) - 60)
			wantLess := 0
			for _, item := range values[start:end] {
				if item < value {
					wantLess++
				}
			}
			if got, ok := matrix.CountLess(start, end, value); !ok || got != wantLess {
				t.Fatalf("trial %d query %d: CountLess(%d,%d,%d) = %d, %t; want %d", trial, query, start, end, value, got, ok, wantLess)
			}
		}
	}
}

func TestWaveletMatrixWordBoundaries(t *testing.T) {
	values := make([]int64, 130)
	for index := range values {
		values[index] = int64((index*37)%71 - 35)
	}
	matrix, err := NewWaveletMatrix(values, func(a, b int64) bool { return a < b })
	if err != nil {
		t.Fatal(err)
	}
	boundaries := []int{0, 1, 63, 64, 65, 127, 128, 129, 130}
	for _, start := range boundaries {
		for _, end := range boundaries {
			if start > end {
				continue
			}
			wantValues := slices.Clone(values[start:end])
			slices.Sort(wantValues)
			for k, want := range wantValues {
				if got, ok := matrix.KthSmallest(start, end, k); !ok || got != want {
					t.Fatalf("KthSmallest(%d,%d,%d) = %d, %t; want %d", start, end, k, got, ok, want)
				}
			}
			for _, value := range []int64{-40, -13, 0, 16, 40} {
				wantLess, wantRange := 0, 0
				for _, item := range values[start:end] {
					if item < value {
						wantLess++
					}
					if item >= value && item < value+17 {
						wantRange++
					}
				}
				if got, ok := matrix.CountLess(start, end, value); !ok || got != wantLess {
					t.Fatalf("CountLess(%d,%d,%d) = %d, %t; want %d", start, end, value, got, ok, wantLess)
				}
				if got, ok := matrix.RangeCount(start, end, value, value+17); !ok || got != wantRange {
					t.Fatalf("RangeCount(%d,%d,[%d,%d)) = %d, %t; want %d", start, end, value, value+17, got, ok, wantRange)
				}
			}
		}
	}
}

func TestWaveletMatrixGenericStringsAndValidation(t *testing.T) {
	values := []string{"pear", "apple", "plum", "apple", "banana"}
	matrix, err := NewWaveletMatrix(values, func(a, b string) bool { return a < b })
	if err != nil {
		t.Fatal(err)
	}
	if got, ok := matrix.KthSmallest(0, 5, 2); !ok || got != "banana" {
		t.Fatalf("KthSmallest string = %q, %t; want banana", got, ok)
	}
	if got, ok := matrix.RangeCount(0, 5, "banana", "plum"); !ok || got != 2 {
		t.Fatalf("RangeCount string = %d, %t; want 2", got, ok)
	}
	if _, err := NewWaveletMatrix([]int{1}, nil); !errors.Is(err, ErrWaveletMatrixOrder) {
		t.Fatalf("nil order error = %v", err)
	}
	if _, ok := matrix.KthSmallest(0, 5, 5); ok {
		t.Error("out-of-range quantile succeeded")
	}
	if _, ok := matrix.CountLess(-1, 2, "a"); ok {
		t.Error("invalid range count succeeded")
	}
	if _, ok := matrix.RangeCount(0, 5, "plum", "apple"); ok {
		t.Error("reversed value interval succeeded")
	}
	var nilMatrix *WaveletMatrix[int]
	if _, ok := nilMatrix.Access(0); ok {
		t.Error("access on nil matrix succeeded")
	}
}
