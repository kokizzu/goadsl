package bitmap

import (
	"math/bits"
	"math/rand"
	"sort"
	"testing"
)

func TestRoaringBoundariesPromotionAndDemotion(t *testing.T) {
	var bitmap RoaringBitmap
	for _, value := range []uint32{0, 65535, 65536, 131071, ^uint32(0)} {
		if !bitmap.Add(value) || bitmap.Add(value) {
			t.Fatalf("duplicate or missing insertion for %d", value)
		}
	}
	if bitmap.Len() != 5 {
		t.Fatalf("Len() = %d, want 5", bitmap.Len())
	}
	assertRoaringValues(t, &bitmap, []uint32{0, 65535, 65536, 131071, ^uint32(0)})
	checkRoaringInvariant(t, &bitmap)

	var dense RoaringBitmap
	for value := uint32(0); value <= roaringArrayLimit; value++ {
		dense.Add(value)
	}
	if dense.containers[0].bitmap == nil || dense.containers[0].cardinality != roaringArrayLimit+1 {
		t.Fatal("array container did not promote above 4096 values")
	}
	if !dense.Remove(0) || dense.Remove(0) {
		t.Fatal("remove behavior mismatch at promotion boundary")
	}
	if dense.containers[0].bitmap != nil || len(dense.containers[0].array) != roaringArrayLimit {
		t.Fatal("bitmap container did not demote at 4096 values")
	}
	if !dense.Contains(roaringArrayLimit) || dense.Contains(0) {
		t.Fatal("membership mismatch after demotion")
	}
	checkRoaringInvariant(t, &dense)
}

func TestRoaringSetOperationsAgainstReference(t *testing.T) {
	left, right := &RoaringBitmap{}, &RoaringBitmap{}
	leftWant, rightWant := map[uint32]bool{}, map[uint32]bool{}
	for value := uint32(0); value < 7200; value++ {
		if value%3 != 0 {
			left.Add(value)
			leftWant[value] = true
		}
		if value%5 != 0 {
			right.Add(value)
			rightWant[value] = true
		}
	}
	rng := rand.New(rand.NewSource(1402))
	for i := 0; i < 2500; i++ {
		value := uint32(rng.Intn(1<<16))<<16 | uint32(rng.Intn(1<<16))
		if rng.Intn(2) == 0 {
			left.Add(value)
			leftWant[value] = true
		} else {
			right.Add(value)
			rightWant[value] = true
		}
	}
	left.Add(^uint32(0))
	leftWant[^uint32(0)] = true

	unionWant, intersectionWant, differenceWant := map[uint32]bool{}, map[uint32]bool{}, map[uint32]bool{}
	for value := range leftWant {
		unionWant[value] = true
		if rightWant[value] {
			intersectionWant[value] = true
		} else {
			differenceWant[value] = true
		}
	}
	for value := range rightWant {
		unionWant[value] = true
	}

	union := left.Union(right)
	intersection := left.Intersection(right)
	difference := left.Difference(right)
	assertRoaringValues(t, union, sortedReference(unionWant))
	assertRoaringValues(t, intersection, sortedReference(intersectionWant))
	assertRoaringValues(t, difference, sortedReference(differenceWant))
	checkRoaringInvariant(t, union)
	checkRoaringInvariant(t, intersection)
	checkRoaringInvariant(t, difference)
	if !left.Contains(^uint32(0)) || right.Contains(^uint32(0)) {
		t.Fatal("set operation mutated an input bitmap")
	}
}

func TestRoaringClearAndEmptyOperations(t *testing.T) {
	var empty RoaringBitmap
	if !empty.IsEmpty() || empty.Union(&RoaringBitmap{}).Len() != 0 || empty.Intersection(&RoaringBitmap{}).Len() != 0 {
		t.Fatal("empty bitmap behavior mismatch")
	}
	var bitmap RoaringBitmap
	bitmap.Add(8)
	bitmap.Add(9)
	bitmap.Clear()
	if !bitmap.IsEmpty() || bitmap.Len() != 0 || len(bitmap.Values()) != 0 {
		t.Fatal("Clear did not empty bitmap")
	}
}

func TestRoaringMixedArrayAndBitmapOperations(t *testing.T) {
	var sparse, dense RoaringBitmap
	for value := uint32(0); value < 400; value += 2 {
		sparse.Add(value)
	}
	for value := uint32(0); value <= 6000; value++ {
		dense.Add(value)
	}
	if dense.containers[0].bitmap == nil || sparse.containers[0].bitmap != nil {
		t.Fatal("mixed-operation fixtures did not use array and bitmap containers")
	}
	if got := sparse.Union(&dense).Len(); got != 6001 {
		t.Fatalf("array ∪ bitmap cardinality = %d, want 6001", got)
	}
	if got := sparse.Intersection(&dense).Len(); got != 200 {
		t.Fatalf("array ∩ bitmap cardinality = %d, want 200", got)
	}
	if got := dense.Difference(&sparse).Len(); got != 5801 {
		t.Fatalf("bitmap \\ array cardinality = %d, want 5801", got)
	}
}

func assertRoaringValues(t *testing.T, bitmap *RoaringBitmap, want []uint32) {
	t.Helper()
	got := bitmap.Values()
	if len(got) != len(want) {
		t.Fatalf("values length = %d, want %d", len(got), len(want))
	}
	for i := range want {
		if got[i] != want[i] {
			t.Fatalf("values[%d] = %d, want %d", i, got[i], want[i])
		}
	}
}

func sortedReference(values map[uint32]bool) []uint32 {
	result := make([]uint32, 0, len(values))
	for value := range values {
		result = append(result, value)
	}
	sort.Slice(result, func(i, j int) bool { return result[i] < result[j] })
	return result
}

func checkRoaringInvariant(t *testing.T, bitmap *RoaringBitmap) {
	t.Helper()
	var cardinality uint64
	for index, container := range bitmap.containers {
		if container.cardinality <= 0 {
			t.Fatalf("container %d is empty", index)
		}
		if index > 0 && bitmap.containers[index-1].key >= container.key {
			t.Fatalf("container keys are not increasing at %d", index)
		}
		if container.bitmap == nil {
			if len(container.array) != container.cardinality || container.cardinality > roaringArrayLimit {
				t.Fatalf("array container %d has invalid cardinality %d", index, container.cardinality)
			}
			for i := 1; i < len(container.array); i++ {
				if container.array[i-1] >= container.array[i] {
					t.Fatalf("array container %d is not strictly ordered", index)
				}
			}
		} else {
			if len(container.bitmap) != roaringWordsPerContainer || container.array != nil || container.cardinality <= roaringArrayLimit {
				t.Fatalf("bitmap container %d has invalid representation", index)
			}
			count := 0
			for _, word := range container.bitmap {
				count += bits.OnesCount64(word)
			}
			if count != container.cardinality {
				t.Fatalf("bitmap container %d has %d bits, cardinality %d", index, count, container.cardinality)
			}
		}
		cardinality += uint64(container.cardinality)
	}
	if bitmap.cardinality != cardinality {
		t.Fatalf("bitmap cardinality = %d, containers total %d", bitmap.cardinality, cardinality)
	}
}
