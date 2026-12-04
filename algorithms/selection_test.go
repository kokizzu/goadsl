package algorithms

import "testing"

func TestSelectNthMatchesSortedReferenceAndPartitions(t *testing.T) {
	less := func(a, b int64) bool { return a < b }
	fixtures := [][]int64{
		{5, 1, 5, 3, 9, 3, 0, 5, -2, 9, 1},
		makeSelectionFixture(257, false),
		makeSelectionFixture(257, true),
		make([]int64, 65),
	}
	for fixtureIndex, fixture := range fixtures {
		for nth := range fixture {
			sorted := append([]int64(nil), fixture...)
			QuickSort(sorted, less)
			for _, budget := range []int{-1, 2 * len(fixture)} {
				data := append([]int64(nil), fixture...)
				if !selectNthWithBudget(data, nth, budget, less) {
					t.Fatalf("fixture %d nth %d: selection failed", fixtureIndex, nth)
				}
				if data[nth] != sorted[nth] {
					t.Fatalf("fixture %d nth %d = %d, want %d", fixtureIndex, nth, data[nth], sorted[nth])
				}
				for index := 0; index < nth; index++ {
					if less(data[nth], data[index]) {
						t.Fatalf("fixture %d nth %d has larger value %d before selection", fixtureIndex, nth, data[index])
					}
				}
				for index := nth + 1; index < len(data); index++ {
					if less(data[index], data[nth]) {
						t.Fatalf("fixture %d nth %d has smaller value %d after selection", fixtureIndex, nth, data[index])
					}
				}
			}
		}
	}
}

func TestSelectNthDescendingAndInvalidInputs(t *testing.T) {
	less := func(a, b int) bool { return a > b }
	values := []int{4, 1, 9, 2, 7, 4, 9}
	if !SelectNth(values, 2, less) || values[2] != 7 {
		t.Fatalf("SelectNth descending rank 2 = %d; want 7", values[2])
	}
	if SelectNth([]int{1}, -1, func(a, b int) bool { return a < b }) {
		t.Fatal("SelectNth accepted a negative index")
	}
	if SelectNth([]int{1}, 1, func(a, b int) bool { return a < b }) {
		t.Fatal("SelectNth accepted an index past the end")
	}
	if SelectNth([]int{1}, 0, nil) {
		t.Fatal("SelectNth accepted a nil ordering")
	}
}

func makeSelectionFixture(length int, descending bool) []int64 {
	values := make([]int64, length)
	for index := range values {
		value := (int64(index)*1103515245 + 12345) % 2147483648
		if descending {
			value = int64(length - index)
		}
		values[index] = value
	}
	return values
}
