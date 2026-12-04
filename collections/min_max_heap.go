package collections

import (
	"errors"
	"math/bits"
)

var errInvalidMinMaxHeapOrder = errors.New("min-max heap requires a valid ordering function")

// MinMaxHeap is a double-ended priority queue with a min-max heap layout.
// Less must define a consistent strict weak ordering for inserted values.
type MinMaxHeap[T any] struct {
	items []T
	less  func(T, T) bool
}

// NewMinMaxHeap creates an empty min-max heap ordered by less.
func NewMinMaxHeap[T any](less func(T, T) bool) (*MinMaxHeap[T], error) {
	if less == nil {
		return nil, errInvalidMinMaxHeapOrder
	}
	return &MinMaxHeap[T]{less: less}, nil
}

// Build replaces the heap contents and restores min-max order in O(n) time.
func (heap *MinMaxHeap[T]) Build(values []T) bool {
	if heap == nil || heap.less == nil {
		return false
	}
	heap.items = append(heap.items[:0], values...)
	for index := len(heap.items)/2 - 1; index >= 0; index-- {
		if minMaxLevel(index) {
			heap.trickleDownMin(index)
		} else {
			heap.trickleDownMax(index)
		}
	}
	return true
}

// Push inserts value in O(log n) time.
func (heap *MinMaxHeap[T]) Push(value T) bool {
	if heap == nil || heap.less == nil {
		return false
	}
	index := len(heap.items)
	heap.items = append(heap.items, value)
	if index == 0 {
		return true
	}
	parent := (index - 1) / 2
	if minMaxLevel(index) {
		if heap.less(heap.items[parent], heap.items[index]) {
			heap.items[parent], heap.items[index] = heap.items[index], heap.items[parent]
			heap.bubbleUpMax(parent)
		} else {
			heap.bubbleUpMin(index)
		}
	} else if heap.less(heap.items[index], heap.items[parent]) {
		heap.items[parent], heap.items[index] = heap.items[index], heap.items[parent]
		heap.bubbleUpMin(parent)
	} else {
		heap.bubbleUpMax(index)
	}
	return true
}

// PeekMin returns the smallest item without removing it.
func (heap *MinMaxHeap[T]) PeekMin() (T, bool) {
	if heap == nil || len(heap.items) == 0 {
		var zero T
		return zero, false
	}
	return heap.items[0], true
}

// PeekMax returns the largest item without removing it.
func (heap *MinMaxHeap[T]) PeekMax() (T, bool) {
	if heap == nil || len(heap.items) == 0 {
		var zero T
		return zero, false
	}
	return heap.items[heap.maxIndex()], true
}

// PopMin removes and returns the smallest item.
func (heap *MinMaxHeap[T]) PopMin() (T, bool) {
	if heap == nil || len(heap.items) == 0 {
		var zero T
		return zero, false
	}
	minimum := heap.items[0]
	last := len(heap.items) - 1
	if last == 0 {
		var zero T
		heap.items[0] = zero
		heap.items = heap.items[:0]
		return minimum, true
	}
	heap.items[0] = heap.items[last]
	var zero T
	heap.items[last] = zero
	heap.items = heap.items[:last]
	heap.trickleDownMin(0)
	return minimum, true
}

// PopMax removes and returns the largest item.
func (heap *MinMaxHeap[T]) PopMax() (T, bool) {
	if heap == nil || len(heap.items) == 0 {
		var zero T
		return zero, false
	}
	index := heap.maxIndex()
	maximum := heap.items[index]
	last := len(heap.items) - 1
	if index == last {
		var zero T
		heap.items[last] = zero
		heap.items = heap.items[:last]
		return maximum, true
	}
	heap.items[index] = heap.items[last]
	var zero T
	heap.items[last] = zero
	heap.items = heap.items[:last]
	if heap.less(heap.items[index], heap.items[0]) {
		heap.items[index], heap.items[0] = heap.items[0], heap.items[index]
	}
	heap.trickleDownMax(index)
	return maximum, true
}

// Len returns the number of queued items, including duplicates.
func (heap *MinMaxHeap[T]) Len() int {
	if heap == nil {
		return 0
	}
	return len(heap.items)
}

// Clear removes all items while retaining the backing storage.
func (heap *MinMaxHeap[T]) Clear() {
	if heap == nil {
		return
	}
	var zero T
	for index := range heap.items {
		heap.items[index] = zero
	}
	heap.items = heap.items[:0]
}

func (heap *MinMaxHeap[T]) maxIndex() int {
	if len(heap.items) == 1 {
		return 0
	}
	if len(heap.items) == 2 || !heap.less(heap.items[1], heap.items[2]) {
		return 1
	}
	return 2
}

func minMaxLevel(index int) bool {
	return (bits.Len(uint(index+1))-1)%2 == 0
}

func (heap *MinMaxHeap[T]) bubbleUpMin(index int) {
	for index >= 3 {
		grandparent := (index - 3) / 4
		if !heap.less(heap.items[index], heap.items[grandparent]) {
			return
		}
		heap.items[index], heap.items[grandparent] = heap.items[grandparent], heap.items[index]
		index = grandparent
	}
}

func (heap *MinMaxHeap[T]) bubbleUpMax(index int) {
	for index >= 3 {
		grandparent := (index - 3) / 4
		if !heap.less(heap.items[grandparent], heap.items[index]) {
			return
		}
		heap.items[index], heap.items[grandparent] = heap.items[grandparent], heap.items[index]
		index = grandparent
	}
}

func (heap *MinMaxHeap[T]) trickleDownMin(index int) {
	for {
		candidate, grandchild := heap.smallestDescendant(index)
		if candidate < 0 || !heap.less(heap.items[candidate], heap.items[index]) {
			return
		}
		heap.items[candidate], heap.items[index] = heap.items[index], heap.items[candidate]
		if !grandchild {
			return
		}
		parent := (candidate - 1) / 2
		if heap.less(heap.items[parent], heap.items[candidate]) {
			heap.items[parent], heap.items[candidate] = heap.items[candidate], heap.items[parent]
		}
		index = candidate
	}
}

func (heap *MinMaxHeap[T]) trickleDownMax(index int) {
	for {
		candidate, grandchild := heap.largestDescendant(index)
		if candidate < 0 || !heap.less(heap.items[index], heap.items[candidate]) {
			return
		}
		heap.items[candidate], heap.items[index] = heap.items[index], heap.items[candidate]
		if !grandchild {
			return
		}
		parent := (candidate - 1) / 2
		if heap.less(heap.items[candidate], heap.items[parent]) {
			heap.items[parent], heap.items[candidate] = heap.items[candidate], heap.items[parent]
		}
		index = candidate
	}
}

func (heap *MinMaxHeap[T]) smallestDescendant(index int) (int, bool) {
	return heap.extremeDescendant(index, true)
}

func (heap *MinMaxHeap[T]) largestDescendant(index int) (int, bool) {
	return heap.extremeDescendant(index, false)
}

func (heap *MinMaxHeap[T]) extremeDescendant(index int, minimum bool) (int, bool) {
	best := -1
	bestIsGrandchild := false
	firstChild := index*2 + 1
	for candidate := firstChild; candidate <= firstChild+1 && candidate < len(heap.items); candidate++ {
		if best < 0 || heap.better(candidate, best, minimum) {
			best = candidate
			bestIsGrandchild = false
		}
	}
	firstGrandchild := index*4 + 3
	for candidate := firstGrandchild; candidate <= firstGrandchild+3 && candidate < len(heap.items); candidate++ {
		if best < 0 || heap.better(candidate, best, minimum) {
			best = candidate
			bestIsGrandchild = true
		}
	}
	return best, bestIsGrandchild
}

func (heap *MinMaxHeap[T]) better(left, right int, minimum bool) bool {
	if minimum {
		return heap.less(heap.items[left], heap.items[right])
	}
	return heap.less(heap.items[right], heap.items[left])
}
