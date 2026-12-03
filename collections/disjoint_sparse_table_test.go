package collections

import (
	"errors"
	"math/rand"
	"testing"
)

func TestDisjointSparseTableOrderedQueries(t *testing.T) {
	values := []string{"a", "b", "c", "d", "e", "f", "g"}
	table, err := NewDisjointSparseTable(values, "", func(left, right string) string { return left + right })
	if err != nil {
		t.Fatalf("NewDisjointSparseTable() error = %v", err)
	}
	values[0] = "changed"
	if table.Len() != 7 {
		t.Fatalf("Len() = %d; want 7", table.Len())
	}
	for start := 0; start <= table.Len(); start++ {
		for end := start; end <= table.Len(); end++ {
			want := ""
			for index := start; index < end; index++ {
				want += string(rune('a' + index))
			}
			if got, ok := table.Query(start, end); !ok || got != want {
				t.Fatalf("Query(%d,%d) = %q, %t; want %q", start, end, got, ok, want)
			}
		}
	}
}

func TestDisjointSparseTableAgainstDirectFolds(t *testing.T) {
	rng := rand.New(rand.NewSource(19840601))
	for trial := 0; trial < 300; trial++ {
		values := make([]int64, rng.Intn(100))
		for index := range values {
			values[index] = int64(rng.Intn(2001) - 1000)
		}
		table, err := NewDisjointSparseTable(values, int64(0), func(a, b int64) int64 { return a + b })
		if err != nil {
			t.Fatalf("trial %d: NewDisjointSparseTable() error = %v", trial, err)
		}
		for start := 0; start <= len(values); start++ {
			var want int64
			for end := start; end <= len(values); end++ {
				if end > start {
					want += values[end-1]
				}
				if got, ok := table.Query(start, end); !ok || got != want {
					t.Fatalf("trial %d: Query(%d,%d) = %d, %t; want %d", trial, start, end, got, ok, want)
				}
			}
		}
	}
}

func TestDisjointSparseTableValidation(t *testing.T) {
	if table, err := NewDisjointSparseTable([]int{1}, 0, nil); !errors.Is(err, ErrDisjointSparseTableOperation) || table != nil {
		t.Fatalf("nil combine = %v, %v", table, err)
	}
	if table, err := NewDisjointSparseTable([]int{}, 17, func(a, b int) int { return a + b }); err != nil {
		t.Fatalf("empty table = %v, %v", table, err)
	} else if got, ok := table.Query(0, 0); !ok || got != 17 {
		t.Fatalf("empty Query = %d, %t; want identity 17", got, ok)
	}
	table, err := NewDisjointSparseTable([]int{1, 2}, 0, func(a, b int) int { return a + b })
	if err != nil {
		t.Fatal(err)
	}
	for _, bounds := range [][2]int{{-1, 0}, {0, 3}, {2, 1}} {
		if _, ok := table.Query(bounds[0], bounds[1]); ok {
			t.Errorf("Query(%d,%d) unexpectedly succeeded", bounds[0], bounds[1])
		}
	}
	var nilTable *DisjointSparseTable[int]
	if _, ok := nilTable.Query(0, 0); ok {
		t.Error("query on nil table succeeded")
	}
}
