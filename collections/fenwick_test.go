package collections

import (
	"errors"
	"math/rand"
	"testing"
)

func TestFenwickPrefixRangeAndBounds(t *testing.T) {
	tree, err := NewFenwick(8, int64(0), func(a, b int64) int64 { return a + b }, func(a, b int64) int64 { return a - b })
	if err != nil {
		t.Fatal(err)
	}
	if tree.Len() != 8 {
		t.Fatalf("Len() = %d, want 8", tree.Len())
	}
	for index, value := range []int64{1, 2, 3, 4, 5, 6, 7, 8} {
		if !tree.Add(index, value) {
			t.Fatalf("Add(%d) rejected", index)
		}
	}
	for end, want := range []int64{0, 1, 3, 6, 10, 15, 21, 28, 36} {
		if got, ok := tree.Prefix(end); !ok || got != want {
			t.Errorf("Prefix(%d) = %d, %v; want %d, true", end, got, ok, want)
		}
	}
	if got, ok := tree.Range(2, 5); !ok || got != 12 {
		t.Errorf("Range(2, 5) = %d, %v; want 12, true", got, ok)
	}
	if got, ok := tree.Range(5, 5); !ok || got != 0 {
		t.Errorf("Range(5, 5) = %d, %v; want 0, true", got, ok)
	}
	if !tree.Add(1, -2) {
		t.Fatal("Add rejected a valid negative delta")
	}
	if got, ok := tree.Range(1, 3); !ok || got != 3 {
		t.Errorf("Range after negative delta = %d, %v; want 3, true", got, ok)
	}
	for _, index := range []int{-1, 8} {
		if tree.Add(index, 1) {
			t.Errorf("Add(%d) accepted an invalid index", index)
		}
	}
	for _, end := range []int{-1, 9} {
		if _, ok := tree.Prefix(end); ok {
			t.Errorf("Prefix(%d) accepted an invalid end", end)
		}
	}
	for _, bounds := range [][2]int{{-1, 1}, {3, 2}, {0, 9}} {
		if _, ok := tree.Range(bounds[0], bounds[1]); ok {
			t.Errorf("Range(%d, %d) accepted invalid bounds", bounds[0], bounds[1])
		}
	}
}

func TestFenwickAgainstSlice(t *testing.T) {
	const length = 97
	tree, err := NewFenwick(length, int64(0), func(a, b int64) int64 { return a + b }, func(a, b int64) int64 { return a - b })
	if err != nil {
		t.Fatal(err)
	}
	want := make([]int64, length)
	rng := rand.New(rand.NewSource(82731))
	for step := 0; step < 600; step++ {
		index := rng.Intn(length)
		delta := int64(rng.Intn(2001) - 1000)
		if !tree.Add(index, delta) {
			t.Fatalf("step %d: Add(%d) rejected", step, index)
		}
		want[index] += delta
		for end := 0; end <= length; end++ {
			var sum int64
			for i := 0; i < end; i++ {
				sum += want[i]
			}
			if got, ok := tree.Prefix(end); !ok || got != sum {
				t.Fatalf("step %d Prefix(%d) = %d, %v; want %d", step, end, got, ok, sum)
			}
		}
		start := rng.Intn(length + 1)
		end := start + rng.Intn(length-start+1)
		var sum int64
		for i := start; i < end; i++ {
			sum += want[i]
		}
		if got, ok := tree.Range(start, end); !ok || got != sum {
			t.Fatalf("step %d Range(%d, %d) = %d, %v; want %d", step, start, end, got, ok, sum)
		}
	}
}

func TestFenwickConstructorValidation(t *testing.T) {
	add := func(a, b int) int { return a + b }
	subtract := func(a, b int) int { return a - b }
	if _, err := NewFenwick(-1, 0, add, subtract); !errors.Is(err, ErrFenwickLength) {
		t.Fatalf("negative length error = %v", err)
	}
	if _, err := NewFenwick(1, 0, nil, subtract); !errors.Is(err, ErrFenwickOperations) {
		t.Fatalf("nil combine error = %v", err)
	}
	if _, err := NewFenwick(1, 0, add, nil); !errors.Is(err, ErrFenwickOperations) {
		t.Fatalf("nil subtract error = %v", err)
	}
	zero, err := NewFenwick(0, 0, add, subtract)
	if err != nil {
		t.Fatal(err)
	}
	if got, ok := zero.Prefix(0); !ok || got != 0 || zero.Add(0, 1) {
		t.Fatalf("zero-length tree: Prefix(0) = %d, %v; Add accepted", got, ok)
	}
}
