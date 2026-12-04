package collections

import "github.com/kokizzu/goadsl/algorithms"

// PairingHeapHandle identifies one live item in the heap that issued it.
// Handles become invalid when their item is popped or the heap is cleared.
type PairingHeapHandle struct {
	index      int
	generation uint64
}

type pairingHeapNode[T any] struct {
	value           T
	parent          int
	firstChild      int
	previousSibling int
	nextSibling     int
	generation      uint64
	active          bool
}

// PairingHeap is a min-priority queue with decrease-key handles. Its zero
// value is not ready for use; create it with NewPairingHeap.
type PairingHeap[T any] struct {
	root      int
	size      int
	less      algorithms.Less[T]
	nodes     []pairingHeapNode[T]
	free      []int
	pairRoots []int
}

// NewPairingHeap creates an empty pairing heap ordered by less.
func NewPairingHeap[T any](less algorithms.Less[T]) *PairingHeap[T] {
	if less == nil {
		panic("collections: nil pairing heap ordering")
	}
	return &PairingHeap[T]{root: -1, less: less}
}

// Len returns the number of live items.
func (heap *PairingHeap[T]) Len() int {
	if heap == nil {
		return 0
	}
	return heap.size
}

// Empty reports whether the heap has no live items.
func (heap *PairingHeap[T]) Empty() bool { return heap.Len() == 0 }

// Peek returns the minimum item without removing it.
func (heap *PairingHeap[T]) Peek() (T, bool) {
	var zero T
	if heap == nil || heap.root < 0 {
		return zero, false
	}
	return heap.nodes[heap.root].value, true
}

// Push inserts value and returns a handle that can later decrease its key.
func (heap *PairingHeap[T]) Push(value T) PairingHeapHandle {
	if heap == nil || heap.less == nil {
		panic("collections: use NewPairingHeap to set an ordering")
	}
	index := heap.allocate(value)
	heap.root = heap.link(heap.root, index)
	heap.size++
	return PairingHeapHandle{index: index, generation: heap.nodes[index].generation}
}

// DecreaseKey replaces a live item with a value that is not greater under
// less. It returns false for stale handles or for an increased key. Handles
// must only be used with the heap that issued them.
func (heap *PairingHeap[T]) DecreaseKey(handle PairingHeapHandle, value T) bool {
	index, ok := heap.handleIndex(handle)
	if !ok {
		return false
	}
	old := heap.nodes[index].value
	if heap.less(old, value) {
		return false
	}
	if !heap.less(value, old) {
		heap.nodes[index].value = value
		return true
	}
	heap.nodes[index].value = value
	if index != heap.root {
		heap.cut(index)
		heap.root = heap.link(heap.root, index)
	}
	return true
}

// Pop removes and returns the minimum item. Delete-min uses two-pass pairing
// and is amortized O(log n); Push and DecreaseKey perform O(1) structural work.
func (heap *PairingHeap[T]) Pop() (T, bool) {
	var zero T
	if heap == nil || heap.root < 0 {
		return zero, false
	}
	root := heap.root
	value := heap.nodes[root].value
	children := heap.nodes[root].firstChild
	heap.nodes[root].firstChild = -1
	heap.root = heap.pairChildren(children)
	if heap.root >= 0 {
		heap.nodes[heap.root].parent = -1
	}
	heap.release(root)
	heap.size--
	return value, true
}

// Clear removes every item and invalidates all handles issued for live items.
func (heap *PairingHeap[T]) Clear() {
	if heap == nil {
		return
	}
	heap.root = -1
	heap.size = 0
	heap.pairRoots = heap.pairRoots[:0]
	for index := range heap.nodes {
		if heap.nodes[index].active {
			heap.release(index)
		}
	}
}

func (heap *PairingHeap[T]) allocate(value T) int {
	if last := len(heap.free) - 1; last >= 0 {
		index := heap.free[last]
		heap.free = heap.free[:last]
		generation := heap.nodes[index].generation
		heap.nodes[index] = pairingHeapNode[T]{
			value: value, parent: -1, firstChild: -1,
			previousSibling: -1, nextSibling: -1,
			generation: generation, active: true,
		}
		return index
	}
	index := len(heap.nodes)
	heap.nodes = append(heap.nodes, pairingHeapNode[T]{
		value: value, parent: -1, firstChild: -1,
		previousSibling: -1, nextSibling: -1,
		generation: 1, active: true,
	})
	return index
}

func (heap *PairingHeap[T]) release(index int) {
	node := &heap.nodes[index]
	var zero T
	node.value = zero
	node.parent = -1
	node.firstChild = -1
	node.previousSibling = -1
	node.nextSibling = -1
	node.active = false
	if node.generation != ^uint64(0) {
		node.generation++
		heap.free = append(heap.free, index)
	}
}

func (heap *PairingHeap[T]) handleIndex(handle PairingHeapHandle) (int, bool) {
	if handle.index < 0 || handle.index >= len(heap.nodes) {
		return 0, false
	}
	node := heap.nodes[handle.index]
	return handle.index, node.active && node.generation == handle.generation
}

func (heap *PairingHeap[T]) link(left, right int) int {
	if left < 0 {
		return right
	}
	if right < 0 {
		return left
	}
	if heap.less(heap.nodes[right].value, heap.nodes[left].value) {
		left, right = right, left
	}
	heap.nodes[right].parent = left
	heap.nodes[right].previousSibling = -1
	heap.nodes[right].nextSibling = heap.nodes[left].firstChild
	if child := heap.nodes[left].firstChild; child >= 0 {
		heap.nodes[child].previousSibling = right
	}
	heap.nodes[left].firstChild = right
	return left
}

func (heap *PairingHeap[T]) cut(index int) {
	node := &heap.nodes[index]
	parent, previous, next := node.parent, node.previousSibling, node.nextSibling
	if previous >= 0 {
		heap.nodes[previous].nextSibling = next
	} else {
		heap.nodes[parent].firstChild = next
	}
	if next >= 0 {
		heap.nodes[next].previousSibling = previous
	}
	node.parent = -1
	node.previousSibling = -1
	node.nextSibling = -1
}

func (heap *PairingHeap[T]) pairChildren(first int) int {
	heap.pairRoots = heap.pairRoots[:0]
	for first >= 0 {
		left := first
		right := heap.nodes[left].nextSibling
		nextPair := -1
		if right >= 0 {
			nextPair = heap.nodes[right].nextSibling
		}
		heap.detachRoot(left)
		if right >= 0 {
			heap.detachRoot(right)
			heap.pairRoots = append(heap.pairRoots, heap.link(left, right))
		} else {
			heap.pairRoots = append(heap.pairRoots, left)
		}
		first = nextPair
	}
	root := -1
	for index := len(heap.pairRoots) - 1; index >= 0; index-- {
		root = heap.link(heap.pairRoots[index], root)
	}
	return root
}

func (heap *PairingHeap[T]) detachRoot(index int) {
	heap.nodes[index].parent = -1
	heap.nodes[index].previousSibling = -1
	heap.nodes[index].nextSibling = -1
}
