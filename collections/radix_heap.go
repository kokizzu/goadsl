package collections

import (
	"errors"
	"math/bits"
)

var ErrRadixHeapKeyOrder = errors.New("collections: radix heap key is smaller than the last extracted key")

type radixHeapEntry[T any] struct {
	key   uint64
	value T
	next  int
}

// RadixHeap is a monotone integer priority queue. Keys must be nondecreasing
// across pushes relative to the last key returned by Pop. Values are generic.
type RadixHeap[T any] struct {
	last    uint64
	size    int
	heads   [65]int
	entries []radixHeapEntry[T]
	free    []int
}

// NewRadixHeap creates an empty monotone priority queue whose first key may be
// any uint64 value.
func NewRadixHeap[T any]() *RadixHeap[T] {
	heap := &RadixHeap[T]{}
	for i := range heap.heads {
		heap.heads[i] = -1
	}
	return heap
}

func (heap *RadixHeap[T]) Len() int { return heap.size }

func (heap *RadixHeap[T]) Empty() bool { return heap.size == 0 }

// Push inserts value at key. It returns ErrRadixHeapKeyOrder without changing
// the heap when key is below the last key returned by Pop.
func (heap *RadixHeap[T]) Push(key uint64, value T) error {
	if key < heap.last {
		return ErrRadixHeapKeyOrder
	}
	bucket := bits.Len64(key ^ heap.last)
	index := len(heap.entries)
	if free := len(heap.free); free != 0 {
		index = heap.free[free-1]
		heap.free = heap.free[:free-1]
		heap.entries[index] = radixHeapEntry[T]{key: key, value: value, next: heap.heads[bucket]}
	} else {
		heap.entries = append(heap.entries, radixHeapEntry[T]{key: key, value: value, next: heap.heads[bucket]})
	}
	heap.heads[bucket] = index
	heap.size++
	return nil
}

// Pop removes the smallest key and its value. Equal-key values may be returned
// in any order. The boolean is false when the heap is empty.
func (heap *RadixHeap[T]) Pop() (uint64, T, bool) {
	var zero T
	if heap.size == 0 {
		return 0, zero, false
	}
	if heap.heads[0] < 0 {
		heap.refill()
	}
	index := heap.heads[0]
	entry := &heap.entries[index]
	heap.heads[0] = entry.next
	heap.size--
	key, value := entry.key, entry.value
	*entry = radixHeapEntry[T]{next: -1}
	heap.free = append(heap.free, index)
	return key, value, true
}

func (heap *RadixHeap[T]) refill() {
	bucket := 1
	for bucket < len(heap.heads) && heap.heads[bucket] < 0 {
		bucket++
	}
	if bucket == len(heap.heads) {
		panic("collections: radix heap length invariant failed")
	}

	minimum := ^uint64(0)
	for index := heap.heads[bucket]; index >= 0; index = heap.entries[index].next {
		if heap.entries[index].key < minimum {
			minimum = heap.entries[index].key
		}
	}
	heap.last = minimum

	index := heap.heads[bucket]
	heap.heads[bucket] = -1
	for index >= 0 {
		entry := &heap.entries[index]
		next := entry.next
		nextBucket := bits.Len64(entry.key ^ heap.last)
		entry.next = heap.heads[nextBucket]
		heap.heads[nextBucket] = index
		index = next
	}
}
