package collections

import (
	"errors"
	"math/rand"
	"sort"
	"testing"
)

func TestRadixHeapOrdersWideAndDuplicateKeys(t *testing.T) {
	heap := NewRadixHeap[int]()
	rng := rand.New(rand.NewSource(45291))
	keys := []uint64{^uint64(0), 0, 1, 1, 1 << 63, 1 << 32, 255, 256}
	for i := 0; i < 1500; i++ {
		keys = append(keys, rng.Uint64())
	}
	for value, key := range keys {
		if err := heap.Push(key, value); err != nil {
			t.Fatalf("Push(%d) failed: %v", key, err)
		}
	}
	want := append([]uint64(nil), keys...)
	sort.Slice(want, func(i, j int) bool { return want[i] < want[j] })
	seenValues := make([]bool, len(keys))
	for i, expected := range want {
		key, value, ok := heap.Pop()
		if !ok || key != expected {
			t.Fatalf("Pop() = %d, %v; want key %d at %d", key, ok, expected, i)
		}
		if value < 0 || value >= len(seenValues) || seenValues[value] {
			t.Fatalf("Pop() returned invalid or repeated value %d", value)
		}
		if keys[value] != key {
			t.Fatalf("Pop() paired key %d with value %d for input key %d", key, value, keys[value])
		}
		seenValues[value] = true
	}
	if !heap.Empty() || heap.Len() != 0 {
		t.Fatalf("heap length after drain = %d", heap.Len())
	}
	if _, _, ok := heap.Pop(); ok {
		t.Fatal("Pop() on empty heap succeeded")
	}
}

func TestRadixHeapRejectsKeysBelowLastPopWithoutMutation(t *testing.T) {
	heap := NewRadixHeap[string]()
	if err := heap.Push(9, "nine"); err != nil {
		t.Fatal(err)
	}
	key, value, ok := heap.Pop()
	if !ok || key != 9 || value != "nine" {
		t.Fatalf("Pop() = %d, %q, %v", key, value, ok)
	}
	if err := heap.Push(8, "too small"); !errors.Is(err, ErrRadixHeapKeyOrder) {
		t.Fatalf("Push below last key returned %v", err)
	}
	if heap.Len() != 0 {
		t.Fatalf("failed Push changed length to %d", heap.Len())
	}
	if err := heap.Push(9, "equal is allowed"); err != nil {
		t.Fatalf("Push equal to last key failed: %v", err)
	}
	if key, value, ok = heap.Pop(); !ok || key != 9 || value != "equal is allowed" {
		t.Fatalf("second Pop() = %d, %q, %v", key, value, ok)
	}
}
