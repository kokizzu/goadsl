package collections

import (
	"math/bits"

	"github.com/kokizzu/goadsl/algorithms"
)

// FibonacciHeapHandle identifies a live item in the heap that issued it.
// Handles become invalid when their item is popped or the heap is cleared.
type FibonacciHeapHandle struct {
	index      int
	generation uint64
}

type fibonacciHeapNode[T any] struct {
	value      T
	parent     int
	child      int
	left       int
	right      int
	degree     int
	generation uint64
	mark       bool
	active     bool
}

// FibonacciHeap is a generic min-priority queue. Push is O(1), DecreaseKey is
// O(1) amortized, and Pop is O(log n) amortized. Its zero value is not ready
// for use; create one with NewFibonacciHeap.
type FibonacciHeap[T any] struct {
	minimum int
	size    int
	less    algorithms.Less[T]
	nodes   []fibonacciHeapNode[T]
	free    []int
	degrees []int
}

// NewFibonacciHeap creates an empty Fibonacci heap ordered by less.
func NewFibonacciHeap[T any](less algorithms.Less[T]) *FibonacciHeap[T] {
	if less == nil {
		panic("collections: nil Fibonacci heap ordering")
	}
	return &FibonacciHeap[T]{minimum: -1, less: less}
}

// Len returns the number of live items.
func (heap *FibonacciHeap[T]) Len() int {
	if heap == nil {
		return 0
	}
	return heap.size
}

// Empty reports whether the heap has no live items.
func (heap *FibonacciHeap[T]) Empty() bool { return heap.Len() == 0 }

// Peek returns the minimum item without removing it.
func (heap *FibonacciHeap[T]) Peek() (T, bool) {
	var zero T
	if heap == nil || heap.minimum < 0 {
		return zero, false
	}
	return heap.nodes[heap.minimum].value, true
}

// Push inserts value and returns a handle that can later decrease its key.
func (heap *FibonacciHeap[T]) Push(value T) FibonacciHeapHandle {
	if heap == nil || heap.less == nil {
		panic("collections: use NewFibonacciHeap to set an ordering")
	}
	index := heap.allocate(value)
	heap.addRoot(index)
	heap.size++
	return FibonacciHeapHandle{index: index, generation: heap.nodes[index].generation}
}

// DecreaseKey replaces a live item with a value that is not greater under
// less. It returns false for stale handles or an increased key. Handles must
// only be used with the heap that issued them.
func (heap *FibonacciHeap[T]) DecreaseKey(handle FibonacciHeapHandle, value T) bool {
	index, ok := heap.handleIndex(handle)
	if !ok {
		return false
	}
	old := heap.nodes[index].value
	if heap.less(old, value) {
		return false
	}
	heap.nodes[index].value = value
	parent := heap.nodes[index].parent
	if parent >= 0 && heap.less(value, heap.nodes[parent].value) {
		heap.cut(index, parent)
		heap.cascadingCut(parent)
	}
	if heap.minimum < 0 || heap.less(value, heap.nodes[heap.minimum].value) {
		heap.minimum = index
	}
	return true
}

// Delete removes the item identified by handle without requiring a sentinel
// key. It returns false for stale handles. The operation is O(log n) amortized.
func (heap *FibonacciHeap[T]) Delete(handle FibonacciHeapHandle) (T, bool) {
	var zero T
	index, ok := heap.handleIndex(handle)
	if !ok {
		return zero, false
	}
	if parent := heap.nodes[index].parent; parent >= 0 {
		heap.cut(index, parent)
		heap.cascadingCut(parent)
	}
	heap.minimum = index
	return heap.Pop()
}

// Pop removes and returns the minimum item. Consolidation links equal-degree
// roots and costs O(log n) amortized.
func (heap *FibonacciHeap[T]) Pop() (T, bool) {
	var zero T
	if heap == nil || heap.minimum < 0 {
		return zero, false
	}
	minimum := heap.minimum
	value := heap.nodes[minimum].value

	child := heap.nodes[minimum].child
	childCount := heap.nodes[minimum].degree
	for range childCount {
		next := heap.nodes[child].right
		heap.removeFromList(child)
		heap.addRoot(child)
		child = next
	}
	heap.nodes[minimum].child = -1
	heap.nodes[minimum].degree = 0

	if heap.nodes[minimum].right == minimum {
		heap.minimum = -1
	} else {
		heap.minimum = heap.nodes[minimum].right
		heap.removeFromList(minimum)
		heap.consolidate()
	}
	heap.release(minimum)
	heap.size--
	return value, true
}

// Clear removes every item and invalidates all handles issued for live items.
func (heap *FibonacciHeap[T]) Clear() {
	if heap == nil {
		return
	}
	heap.minimum = -1
	heap.size = 0
	for index := range heap.nodes {
		if heap.nodes[index].active {
			heap.release(index)
		}
	}
}

func (heap *FibonacciHeap[T]) allocate(value T) int {
	if last := len(heap.free) - 1; last >= 0 {
		index := heap.free[last]
		heap.free = heap.free[:last]
		generation := heap.nodes[index].generation
		heap.nodes[index] = fibonacciHeapNode[T]{
			value: value, parent: -1, child: -1, left: index, right: index,
			generation: generation, active: true,
		}
		return index
	}
	index := len(heap.nodes)
	heap.nodes = append(heap.nodes, fibonacciHeapNode[T]{
		value: value, parent: -1, child: -1, left: index, right: index,
		generation: 1, active: true,
	})
	return index
}

func (heap *FibonacciHeap[T]) release(index int) {
	node := &heap.nodes[index]
	var zero T
	node.value = zero
	node.parent = -1
	node.child = -1
	node.left = index
	node.right = index
	node.degree = 0
	node.mark = false
	node.active = false
	if node.generation != ^uint64(0) {
		node.generation++
		heap.free = append(heap.free, index)
	}
}

func (heap *FibonacciHeap[T]) handleIndex(handle FibonacciHeapHandle) (int, bool) {
	if handle.index < 0 || handle.index >= len(heap.nodes) {
		return 0, false
	}
	node := heap.nodes[handle.index]
	return handle.index, node.active && node.generation == handle.generation
}

func (heap *FibonacciHeap[T]) addRoot(index int) {
	node := &heap.nodes[index]
	node.parent = -1
	node.mark = false
	if heap.minimum < 0 {
		node.left = index
		node.right = index
		heap.minimum = index
		return
	}
	minimum := heap.minimum
	next := heap.nodes[minimum].right
	node.left = minimum
	node.right = next
	heap.nodes[next].left = index
	heap.nodes[minimum].right = index
	if heap.less(node.value, heap.nodes[minimum].value) {
		heap.minimum = index
	}
}

func (heap *FibonacciHeap[T]) removeFromList(index int) {
	left, right := heap.nodes[index].left, heap.nodes[index].right
	if left != index {
		heap.nodes[left].right = right
		heap.nodes[right].left = left
	}
	heap.nodes[index].left = index
	heap.nodes[index].right = index
}

func (heap *FibonacciHeap[T]) cut(index, parent int) {
	if heap.nodes[parent].child == index {
		if heap.nodes[index].right == index {
			heap.nodes[parent].child = -1
		} else {
			heap.nodes[parent].child = heap.nodes[index].right
		}
	}
	heap.removeFromList(index)
	heap.nodes[parent].degree--
	heap.addRoot(index)
}

func (heap *FibonacciHeap[T]) cascadingCut(index int) {
	for {
		parent := heap.nodes[index].parent
		if parent < 0 {
			return
		}
		if !heap.nodes[index].mark {
			heap.nodes[index].mark = true
			return
		}
		heap.cut(index, parent)
		index = parent
	}
}

func (heap *FibonacciHeap[T]) link(child, parent int) {
	heap.removeFromList(child)
	heap.nodes[child].parent = parent
	heap.nodes[child].mark = false
	if first := heap.nodes[parent].child; first < 0 {
		heap.nodes[parent].child = child
	} else {
		next := heap.nodes[first].right
		heap.nodes[child].left = first
		heap.nodes[child].right = next
		heap.nodes[next].left = child
		heap.nodes[first].right = child
	}
	heap.nodes[parent].degree++
}

func (heap *FibonacciHeap[T]) consolidate() {
	degreeCount := 2*bits.Len(uint(heap.size)) + 2
	if cap(heap.degrees) < degreeCount {
		heap.degrees = make([]int, degreeCount)
	} else {
		heap.degrees = heap.degrees[:degreeCount]
	}
	degrees := heap.degrees
	for i := range degrees {
		degrees[i] = -1
	}
	root := heap.minimum
	heap.minimum = -1
	for root >= 0 {
		nextRoot := heap.nodes[root].right
		lastRoot := nextRoot == root
		heap.removeFromList(root)
		current := root
		degree := heap.nodes[current].degree
		for degrees[degree] >= 0 {
			other := degrees[degree]
			if heap.less(heap.nodes[other].value, heap.nodes[current].value) {
				current, other = other, current
			}
			heap.link(other, current)
			degrees[degree] = -1
			degree = heap.nodes[current].degree
		}
		degrees[degree] = current
		if lastRoot {
			break
		}
		root = nextRoot
	}

	for _, root := range degrees {
		if root >= 0 {
			heap.nodes[root].left = root
			heap.nodes[root].right = root
			heap.addRoot(root)
		}
	}
}
