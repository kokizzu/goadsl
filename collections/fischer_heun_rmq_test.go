package collections

import (
	"math/rand"
	"testing"
)

func TestFischerHeunRMQMatchesBruteForce(t *testing.T) {
	rng := rand.New(rand.NewSource(20261204))
	for trial := 0; trial < 250; trial++ {
		values := make([]int, rng.Intn(401))
		for index := range values {
			values[index] = rng.Intn(31) - 15
		}
		index, err := NewFischerHeunRMQ(values, func(a, b int) bool { return a < b })
		if err != nil {
			t.Fatalf("trial %d: NewFischerHeunRMQ: %v", trial, err)
		}
		if index.Len() != len(values) {
			t.Fatalf("trial %d: Len() = %d, want %d", trial, index.Len(), len(values))
		}
		for query := 0; query < 150 && len(values) > 0; query++ {
			start := rng.Intn(len(values))
			end := start + 1 + rng.Intn(len(values)-start)
			got, ok := index.MinIndex(start, end)
			want := start
			for position := start + 1; position < end; position++ {
				if values[position] < values[want] {
					want = position
				}
			}
			if !ok || got != want {
				t.Fatalf("trial %d MinIndex(%d,%d) = %d, %v; want %d", trial, start, end, got, ok, want)
			}
		}
	}
}

func TestFischerHeunRMQBlockBoundariesAndLeftmostTies(t *testing.T) {
	for length := 1; length <= 256; length++ {
		values := make([]int, length)
		for position := range values {
			values[position] = (position*37 + position/3) % 11
		}
		index, err := NewFischerHeunRMQ(values, func(a, b int) bool { return a < b })
		if err != nil {
			t.Fatalf("length %d: NewFischerHeunRMQ: %v", length, err)
		}
		for start := 0; start < length; start++ {
			for end := start + 1; end <= length; end++ {
				got, ok := index.MinIndex(start, end)
				want := start
				for position := start + 1; position < end; position++ {
					if values[position] < values[want] {
						want = position
					}
				}
				if !ok || got != want {
					t.Fatalf("length %d MinIndex(%d,%d) = %d, %v; want %d", length, start, end, got, ok, want)
				}
			}
		}
	}
}

func TestFischerHeunRMQCopiesValuesAndRejectsInvalidQueries(t *testing.T) {
	values := []int{7, 3, 5, 3, 9}
	index, err := NewFischerHeunRMQ(values, func(a, b int) bool { return a < b })
	if err != nil {
		t.Fatal(err)
	}
	values[1] = 100
	if got, ok := index.MinIndex(0, 5); !ok || got != 1 {
		t.Fatalf("MinIndex after input mutation = %d, %v; want 1, true", got, ok)
	}
	for _, bounds := range [][2]int{{0, 0}, {2, 2}, {-1, 1}, {1, 6}, {4, 3}} {
		if got, ok := index.MinIndex(bounds[0], bounds[1]); ok {
			t.Errorf("MinIndex(%d,%d) = %d, true; want false", bounds[0], bounds[1], got)
		}
	}
	if _, err := NewFischerHeunRMQ([]int{1}, nil); err != ErrFischerHeunRMQLess {
		t.Fatalf("nil comparator error = %v, want %v", err, ErrFischerHeunRMQLess)
	}
	var nilIndex *FischerHeunRMQ[int]
	if got, ok := nilIndex.MinIndex(0, 1); ok || got != 0 {
		t.Fatalf("nil MinIndex = %d, %v; want 0, false", got, ok)
	}
	empty, err := NewFischerHeunRMQ([]int(nil), func(a, b int) bool { return a < b })
	if err != nil || empty.Len() != 0 {
		t.Fatalf("empty index = %v, Len %d", err, empty.Len())
	}
}

func TestFischerHeunRMQUsesGenericValues(t *testing.T) {
	type score struct {
		cost int
		id   string
	}
	values := []score{{cost: 8, id: "a"}, {cost: -2, id: "b"}, {cost: -2, id: "c"}, {cost: 4, id: "d"}}
	index, err := NewFischerHeunRMQ(values, func(a, b score) bool { return a.cost < b.cost })
	if err != nil {
		t.Fatal(err)
	}
	if got, ok := index.MinIndex(1, 4); !ok || got != 1 {
		t.Fatalf("generic MinIndex = %d, %v; want leftmost equal minimum 1, true", got, ok)
	}
}

func TestFischerHeunRMQWideQueryUsesConstantComparisons(t *testing.T) {
	values := make([]int, 100_000)
	for position := range values {
		values[position] = position
	}
	comparisons := 0
	index, err := NewFischerHeunRMQ(values, func(a, b int) bool {
		comparisons++
		return a < b
	})
	if err != nil {
		t.Fatal(err)
	}
	comparisons = 0
	if got, ok := index.MinIndex(0, len(values)); !ok || got != 0 {
		t.Fatalf("wide MinIndex = %d, %v; want 0, true", got, ok)
	}
	if comparisons > 6 {
		t.Fatalf("wide query used %d comparisons; want at most 6", comparisons)
	}
}
