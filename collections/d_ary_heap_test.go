package collections

import (
	"math/rand"
	"slices"
	"testing"
)

func TestDAryHeapBuildPushPop(t *testing.T) {
	rng := rand.New(rand.NewSource(20261205))
	input := make([]int64, 513)
	for index := range input {
		input[index] = int64(rng.Intn(257) - 128)
	}
	input[0], input[1], input[2] = -128, -128, 127
	expected := slices.Clone(input)
	slices.Sort(expected)

	for _, testCase := range []struct {
		name  string
		arity int
	}{
		{name: "binary", arity: 2},
		{name: "ternary", arity: 3},
		{name: "4-ary", arity: 4},
		{name: "8-ary", arity: 8},
		{name: "64-ary", arity: 64},
		{name: "wide", arity: 1 << 20},
	} {
		t.Run(testCase.name, func(t *testing.T) {
			heap, err := NewDAryHeap(testCase.arity, func(left, right int64) bool { return left < right })
			if err != nil {
				t.Fatal(err)
			}
			source := slices.Clone(input)
			if !heap.Build(source) || !dAryHeapValid(heap) {
				t.Fatal("Build did not create a valid heap")
			}
			source[0] = 1000
			heap.Push(-129)
			expectedWithPush := slices.Clone(expected)
			expectedWithPush = append(expectedWithPush, -129)
			slices.Sort(expectedWithPush)
			for index, want := range expectedWithPush {
				got, ok := heap.Pop()
				if !ok || got != want {
					t.Fatalf("Pop() at %d = %d, %v; want %d", index, got, ok, want)
				}
			}
			if _, ok := heap.Pop(); ok || !heap.Empty() {
				t.Fatal("empty heap pop did not report failure")
			}
		})
	}
}

func TestDAryHeapRejectsInvalidConfigurationAndSupportsMaxOrder(t *testing.T) {
	for _, arity := range []int{0, 1, -1} {
		if heap, err := NewDAryHeap(arity, func(left, right int) bool { return left < right }); err == nil || heap != nil {
			t.Fatalf("NewDAryHeap(%d) = %v, %v; want an error", arity, heap, err)
		}
	}
	if heap, err := NewDAryHeap[int](4, nil); err == nil || heap != nil {
		t.Fatalf("NewDAryHeap with nil ordering = %v, %v; want an error", heap, err)
	}

	heap, err := NewDAryHeap(3, func(left, right int) bool { return left > right })
	if err != nil {
		t.Fatal(err)
	}
	for _, value := range []int{2, 9, 4, 9, -1} {
		heap.Push(value)
	}
	for _, want := range []int{9, 9, 4, 2, -1} {
		if got, ok := heap.Pop(); !ok || got != want {
			t.Fatalf("max-heap Pop() = %d, %v; want %d", got, ok, want)
		}
	}
	heap.Push(1)
	capacity := cap(heap.values)
	heap.Clear()
	if !heap.Empty() || cap(heap.values) != capacity {
		t.Fatal("Clear did not empty the heap while retaining its capacity")
	}
}

func dAryHeapValid[T any](heap *DAryHeap[T]) bool {
	for child := 1; child < len(heap.values); child++ {
		parent := (child - 1) / heap.arity
		if heap.less(heap.values[child], heap.values[parent]) {
			return false
		}
	}
	return true
}
