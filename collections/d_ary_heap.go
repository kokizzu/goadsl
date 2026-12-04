package collections

import (
	"errors"

	"github.com/kokizzu/goadsl/algorithms"
)

var errInvalidDAryHeap = errors.New("collections: d-ary heap requires arity >= 2 and a valid ordering")

// DAryHeap is a generic min-heap with configurable arity. Its zero value is
// not ready for use; create one with NewDAryHeap. The common 4-ary variant
// reduces the number of levels while keeping child scans small and contiguous.
type DAryHeap[T any] struct {
	values []T
	less   algorithms.Less[T]
	arity  int
}

// NewDAryHeap creates an empty min-heap with at least two children per node.
func NewDAryHeap[T any](arity int, less algorithms.Less[T]) (*DAryHeap[T], error) {
	if arity < 2 || less == nil {
		return nil, errInvalidDAryHeap
	}
	return &DAryHeap[T]{less: less, arity: arity}, nil
}

// Build replaces the heap contents and restores heap order in O(n) time.
func (heap *DAryHeap[T]) Build(values []T) bool {
	if heap == nil || heap.arity < 2 || heap.less == nil {
		return false
	}
	heap.values = append(heap.values[:0], values...)
	if len(heap.values) < 2 {
		return true
	}
	for parent := (len(heap.values) - 2) / heap.arity; parent >= 0; parent-- {
		heap.siftDown(parent)
	}
	return true
}

// Len returns the number of queued values.
func (heap *DAryHeap[T]) Len() int {
	if heap == nil {
		return 0
	}
	return len(heap.values)
}

// Empty reports whether the heap contains no values.
func (heap *DAryHeap[T]) Empty() bool { return heap.Len() == 0 }

// Peek returns the smallest value without removing it.
func (heap *DAryHeap[T]) Peek() (T, bool) {
	var zero T
	if heap == nil || len(heap.values) == 0 {
		return zero, false
	}
	return heap.values[0], true
}

// Push inserts a value in O(log_d n) amortized time.
func (heap *DAryHeap[T]) Push(value T) {
	if heap == nil || heap.less == nil || heap.arity < 2 {
		panic("collections: use NewDAryHeap to set an ordering and arity")
	}
	child := len(heap.values)
	heap.values = append(heap.values, value)
	for child > 0 {
		parent := (child - 1) / heap.arity
		if !heap.less(heap.values[child], heap.values[parent]) {
			break
		}
		heap.values[parent], heap.values[child] = heap.values[child], heap.values[parent]
		child = parent
	}
}

// Pop removes and returns the smallest value in O(d log_d n) time because it
// inspects up to d children at each level.
func (heap *DAryHeap[T]) Pop() (T, bool) {
	var zero T
	if heap == nil || len(heap.values) == 0 {
		return zero, false
	}
	minimum := heap.values[0]
	last := len(heap.values) - 1
	heap.values[0] = heap.values[last]
	heap.values[last] = zero
	heap.values = heap.values[:last]
	if last > 0 {
		heap.siftDown(0)
	}
	return minimum, true
}

// Clear removes all values while retaining the heap's allocated capacity.
func (heap *DAryHeap[T]) Clear() {
	if heap == nil {
		return
	}
	var zero T
	for index := range heap.values {
		heap.values[index] = zero
	}
	heap.values = heap.values[:0]
}

func (heap *DAryHeap[T]) siftDown(parent int) {
	n := len(heap.values)
	for n > 1 && parent <= (n-2)/heap.arity {
		firstChild := parent*heap.arity + 1
		childCount := heap.arity
		if available := n - firstChild; childCount > available {
			childCount = available
		}
		best := firstChild
		for child := firstChild + 1; child < firstChild+childCount; child++ {
			if heap.less(heap.values[child], heap.values[best]) {
				best = child
			}
		}
		if !heap.less(heap.values[best], heap.values[parent]) {
			return
		}
		heap.values[parent], heap.values[best] = heap.values[best], heap.values[parent]
		parent = best
	}
}
