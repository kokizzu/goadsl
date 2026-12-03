// Package collections provides generic, zero-value-ready sequences and heaps.
package collections

import "github.com/kokizzu/goadsl/algorithms"

// Deque is a growable ring-buffer deque. Its zero value is ready for use.
type Deque[T any] struct {
	buf  []T
	head int
	size int
}

func (d *Deque[T]) Len() int { return d.size }

func (d *Deque[T]) Empty() bool { return d.size == 0 }

func (d *Deque[T]) PushBack(value T) {
	d.ensureSpace()
	d.buf[(d.head+d.size)%len(d.buf)] = value
	d.size++
}

func (d *Deque[T]) PushFront(value T) {
	d.ensureSpace()
	d.head = headIndex(d.head, len(d.buf))
	d.buf[d.head] = value
	d.size++
}

func (d *Deque[T]) PopFront() (T, bool) {
	var zero T
	if d.size == 0 {
		return zero, false
	}
	value := d.buf[d.head]
	d.buf[d.head] = zero
	d.head = (d.head + 1) % len(d.buf)
	d.size--
	if d.size == 0 {
		d.head = 0
	}
	return value, true
}

func (d *Deque[T]) PopBack() (T, bool) {
	var zero T
	if d.size == 0 {
		return zero, false
	}
	index := (d.head + d.size - 1) % len(d.buf)
	value := d.buf[index]
	d.buf[index] = zero
	d.size--
	if d.size == 0 {
		d.head = 0
	}
	return value, true
}

func (d *Deque[T]) Front() (T, bool) {
	var zero T
	if d.size == 0 {
		return zero, false
	}
	return d.buf[d.head], true
}

func (d *Deque[T]) Back() (T, bool) {
	var zero T
	if d.size == 0 {
		return zero, false
	}
	return d.buf[(d.head+d.size-1)%len(d.buf)], true
}

func (d *Deque[T]) At(index int) (T, bool) {
	var zero T
	if index < 0 || index >= d.size {
		return zero, false
	}
	return d.buf[(d.head+index)%len(d.buf)], true
}

func (d *Deque[T]) ensureSpace() {
	if d.size < len(d.buf) {
		return
	}
	capacity := len(d.buf) * 2
	if capacity == 0 {
		capacity = 8
	}
	next := make([]T, capacity)
	for i := 0; i < d.size; i++ {
		next[i] = d.buf[(d.head+i)%len(d.buf)]
	}
	d.buf = next
	d.head = 0
}

func headIndex(head, capacity int) int {
	if capacity == 0 {
		return 0
	}
	return (head - 1 + capacity) % capacity
}

// Queue is a FIFO queue backed by Deque. Its zero value is ready for use.
type Queue[T any] struct{ deque Deque[T] }

func (q *Queue[T]) Len() int { return q.deque.Len() }
func (q *Queue[T]) Empty() bool { return q.deque.Empty() }
func (q *Queue[T]) Enqueue(value T) { q.deque.PushBack(value) }
func (q *Queue[T]) Dequeue() (T, bool) { return q.deque.PopFront() }
func (q *Queue[T]) Front() (T, bool) { return q.deque.Front() }

// Heap is a binary min-heap according to less. Construct it with NewHeap.
type Heap[T any] struct {
	values []T
	less   algorithms.Less[T]
}

func NewHeap[T any](less algorithms.Less[T]) *Heap[T] {
	if less == nil {
		panic("collections: nil heap ordering")
	}
	return &Heap[T]{less: less}
}

func (h *Heap[T]) Len() int { return len(h.values) }
func (h *Heap[T]) Empty() bool { return len(h.values) == 0 }

func (h *Heap[T]) Peek() (T, bool) {
	var zero T
	if len(h.values) == 0 {
		return zero, false
	}
	return h.values[0], true
}

func (h *Heap[T]) Push(value T) {
	if h.less == nil {
		panic("collections: use NewHeap to set an ordering")
	}
	h.values = append(h.values, value)
	for child := len(h.values) - 1; child > 0; {
		parent := (child - 1) / 2
		if !h.less(h.values[child], h.values[parent]) {
			break
		}
		h.values[parent], h.values[child] = h.values[child], h.values[parent]
		child = parent
	}
}

func (h *Heap[T]) Pop() (T, bool) {
	var zero T
	if len(h.values) == 0 {
		return zero, false
	}
	value := h.values[0]
	last := len(h.values) - 1
	h.values[0] = h.values[last]
	h.values[last] = zero
	h.values = h.values[:last]
	if last > 0 {
		h.siftDown(0)
	}
	return value, true
}

func (h *Heap[T]) siftDown(parent int) {
	n := len(h.values)
	for {
		left := parent*2 + 1
		if left >= n {
			return
		}
		best := left
		if right := left + 1; right < n && h.less(h.values[right], h.values[left]) {
			best = right
		}
		if !h.less(h.values[best], h.values[parent]) {
			return
		}
		h.values[parent], h.values[best] = h.values[best], h.values[parent]
		parent = best
	}
}

// VList is a segmented vector. Append never copies existing elements, while
// indexed access is O(1). Chunks are allocated lazily in fixed-size segments.
type VList[T any] struct {
	chunks [][]T
	size   int
}

const VListChunkSize = 256

func (v *VList[T]) Len() int { return v.size }

func (v *VList[T]) Append(value T) {
	chunk := v.size / VListChunkSize
	if chunk == len(v.chunks) {
		v.chunks = append(v.chunks, make([]T, 0, VListChunkSize))
	}
	v.chunks[chunk] = append(v.chunks[chunk], value)
	v.size++
}

func (v *VList[T]) At(index int) (T, bool) {
	var zero T
	if index < 0 || index >= v.size {
		return zero, false
	}
	return v.chunks[index/VListChunkSize][index%VListChunkSize], true
}

func (v *VList[T]) Set(index int, value T) bool {
	if index < 0 || index >= v.size {
		return false
	}
	v.chunks[index/VListChunkSize][index%VListChunkSize] = value
	return true
}

// UnrolledList stores small contiguous runs in linked blocks, reducing per-
// element pointer overhead while keeping indexed insertion and removal.
type UnrolledList[T any] struct {
	head *unrolledBlock[T]
	tail *unrolledBlock[T]
	size int
}

const UnrolledBlockSize = 32

type unrolledBlock[T any] struct {
	values []T
	prev   *unrolledBlock[T]
	next   *unrolledBlock[T]
}

func (l *UnrolledList[T]) Len() int { return l.size }

func (l *UnrolledList[T]) Append(value T) { l.Insert(l.size, value) }

func (l *UnrolledList[T]) Prepend(value T) { l.Insert(0, value) }

func (l *UnrolledList[T]) At(index int) (T, bool) {
	var zero T
	block, offset, ok := l.locate(index)
	if !ok {
		return zero, false
	}
	return block.values[offset], true
}

func (l *UnrolledList[T]) Set(index int, value T) bool {
	block, offset, ok := l.locate(index)
	if !ok {
		return false
	}
	block.values[offset] = value
	return true
}

// Insert inserts before index. It returns false when index is outside [0, Len()].
func (l *UnrolledList[T]) Insert(index int, value T) bool {
	if index < 0 || index > l.size {
		return false
	}
	if l.head == nil {
		l.head = &unrolledBlock[T]{}
		l.tail = l.head
	}
	block, offset := l.insertionPoint(index)
	block.values = append(block.values, value)
	copy(block.values[offset+1:], block.values[offset:])
	block.values[offset] = value
	l.size++
	if len(block.values) > UnrolledBlockSize {
		l.split(block)
	}
	return true
}

func (l *UnrolledList[T]) Remove(index int) (T, bool) {
	var zero T
	block, offset, ok := l.locate(index)
	if !ok {
		return zero, false
	}
	value := block.values[offset]
	copy(block.values[offset:], block.values[offset+1:])
	block.values[len(block.values)-1] = zero
	block.values = block.values[:len(block.values)-1]
	l.size--
	l.rebalance(block)
	return value, true
}

func (l *UnrolledList[T]) Values() []T {
	values := make([]T, 0, l.size)
	for block := l.head; block != nil; block = block.next {
		values = append(values, block.values...)
	}
	return values
}

func (l *UnrolledList[T]) locate(index int) (*unrolledBlock[T], int, bool) {
	if index < 0 || index >= l.size {
		return nil, 0, false
	}
	block, offset := l.insertionPoint(index)
	return block, offset, true
}

func (l *UnrolledList[T]) insertionPoint(index int) (*unrolledBlock[T], int) {
	if index == l.size {
		return l.tail, len(l.tail.values)
	}
	base := 0
	for block := l.head; block != nil; block = block.next {
		if index < base+len(block.values) {
			return block, index - base
		}
		base += len(block.values)
	}
	panic("collections: inconsistent unrolled-list length")
}

func (l *UnrolledList[T]) split(block *unrolledBlock[T]) {
	middle := len(block.values) / 2
	right := &unrolledBlock[T]{values: append([]T(nil), block.values[middle:]...), prev: block, next: block.next}
	block.values = block.values[:middle]
	if right.next != nil {
		right.next.prev = right
	} else {
		l.tail = right
	}
	block.next = right
}

func (l *UnrolledList[T]) rebalance(block *unrolledBlock[T]) {
	if len(block.values) == 0 {
		if block.prev != nil || block.next != nil {
			l.unlink(block)
		} else {
			l.head, l.tail = nil, nil
		}
		return
	}
	if block.next != nil && len(block.values)+len(block.next.values) <= UnrolledBlockSize {
		next := block.next
		block.values = append(block.values, next.values...)
		l.unlink(next)
		return
	}
	if block.prev != nil && len(block.prev.values)+len(block.values) <= UnrolledBlockSize {
		prev := block.prev
		prev.values = append(prev.values, block.values...)
		l.unlink(block)
	}
}

func (l *UnrolledList[T]) unlink(block *unrolledBlock[T]) {
	if block.prev != nil {
		block.prev.next = block.next
	} else {
		l.head = block.next
	}
	if block.next != nil {
		block.next.prev = block.prev
	} else {
		l.tail = block.prev
	}
	block.prev, block.next = nil, nil
}

// LinkedList is a generic doubly linked list. Its zero value is ready for use.
type LinkedList[T any] struct {
	head *listNode[T]
	tail *listNode[T]
	size int
}

type listNode[T any] struct {
	value      T
	prev, next *listNode[T]
}

func (l *LinkedList[T]) Len() int { return l.size }
func (l *LinkedList[T]) Empty() bool { return l.size == 0 }

func (l *LinkedList[T]) PushFront(value T) {
	node := &listNode[T]{value: value, next: l.head}
	if l.head == nil {
		l.tail = node
	} else {
		l.head.prev = node
	}
	l.head = node
	l.size++
}

func (l *LinkedList[T]) PushBack(value T) {
	node := &listNode[T]{value: value, prev: l.tail}
	if l.tail == nil {
		l.head = node
	} else {
		l.tail.next = node
	}
	l.tail = node
	l.size++
}

func (l *LinkedList[T]) PopFront() (T, bool) {
	var zero T
	if l.head == nil {
		return zero, false
	}
	return l.removeNode(l.head), true
}

func (l *LinkedList[T]) PopBack() (T, bool) {
	var zero T
	if l.tail == nil {
		return zero, false
	}
	return l.removeNode(l.tail), true
}

func (l *LinkedList[T]) At(index int) (T, bool) {
	var zero T
	node := l.nodeAt(index)
	if node == nil {
		return zero, false
	}
	return node.value, true
}

func (l *LinkedList[T]) Insert(index int, value T) bool {
	if index < 0 || index > l.size {
		return false
	}
	if index == 0 {
		l.PushFront(value)
		return true
	}
	if index == l.size {
		l.PushBack(value)
		return true
	}
	next := l.nodeAt(index)
	node := &listNode[T]{value: value, prev: next.prev, next: next}
	next.prev.next = node
	next.prev = node
	l.size++
	return true
}

func (l *LinkedList[T]) Remove(index int) (T, bool) {
	node := l.nodeAt(index)
	if node == nil {
		var zero T
		return zero, false
	}
	return l.removeNode(node), true
}

func (l *LinkedList[T]) MoveToFront(index int) bool {
	node := l.nodeAt(index)
	if node == nil {
		return false
	}
	if node == l.head {
		return true
	}
	value := l.removeNode(node)
	l.PushFront(value)
	return true
}

func (l *LinkedList[T]) MoveToBack(index int) bool {
	node := l.nodeAt(index)
	if node == nil {
		return false
	}
	if node == l.tail {
		return true
	}
	value := l.removeNode(node)
	l.PushBack(value)
	return true
}

func (l *LinkedList[T]) Values() []T {
	values := make([]T, 0, l.size)
	for node := l.head; node != nil; node = node.next {
		values = append(values, node.value)
	}
	return values
}

func (l *LinkedList[T]) nodeAt(index int) *listNode[T] {
	if index < 0 || index >= l.size {
		return nil
	}
	if index < l.size/2 {
		node := l.head
		for i := 0; i < index; i++ {
			node = node.next
		}
		return node
	}
	node := l.tail
	for i := l.size - 1; i > index; i-- {
		node = node.prev
	}
	return node
}

func (l *LinkedList[T]) removeNode(node *listNode[T]) T {
	if node.prev != nil {
		node.prev.next = node.next
	} else {
		l.head = node.next
	}
	if node.next != nil {
		node.next.prev = node.prev
	} else {
		l.tail = node.prev
	}
	value := node.value
	var zero T
	node.value = zero
	node.prev, node.next = nil, nil
	l.size--
	return value
}

// CircularList is a doubly linked circular list. Its zero value is ready for use.
type CircularList[T any] struct {
	head *circularNode[T]
	size int
}

type circularNode[T any] struct {
	value      T
	prev, next *circularNode[T]
}

// SinglyLinkedList is a zero-value-ready singly linked sequence.
type SinglyLinkedList[T any] struct {
	head *singlyNode[T]
	tail *singlyNode[T]
	size int
}

type singlyNode[T any] struct {
	value T
	next  *singlyNode[T]
}

func (l *SinglyLinkedList[T]) Len() int { return l.size }
func (l *SinglyLinkedList[T]) Empty() bool { return l.size == 0 }

func (l *SinglyLinkedList[T]) PushFront(value T) {
	node := &singlyNode[T]{value: value, next: l.head}
	l.head = node
	if l.tail == nil {
		l.tail = node
	}
	l.size++
}

func (l *SinglyLinkedList[T]) PushBack(value T) {
	node := &singlyNode[T]{value: value}
	if l.tail == nil {
		l.head = node
	} else {
		l.tail.next = node
	}
	l.tail = node
	l.size++
}

func (l *SinglyLinkedList[T]) PopFront() (T, bool) {
	var zero T
	if l.head == nil {
		return zero, false
	}
	node := l.head
	l.head = node.next
	if l.head == nil {
		l.tail = nil
	}
	l.size--
	value := node.value
	node.value, node.next = zero, nil
	return value, true
}

func (l *SinglyLinkedList[T]) At(index int) (T, bool) {
	var zero T
	if index < 0 || index >= l.size {
		return zero, false
	}
	node := l.head
	for i := 0; i < index; i++ {
		node = node.next
	}
	return node.value, true
}

// Insert inserts before index and reports whether index was valid.
func (l *SinglyLinkedList[T]) Insert(index int, value T) bool {
	if index < 0 || index > l.size {
		return false
	}
	if index == 0 {
		l.PushFront(value)
		return true
	}
	if index == l.size {
		l.PushBack(value)
		return true
	}
	prev := l.head
	for i := 1; i < index; i++ {
		prev = prev.next
	}
	prev.next = &singlyNode[T]{value: value, next: prev.next}
	l.size++
	return true
}

func (l *SinglyLinkedList[T]) Remove(index int) (T, bool) {
	var zero T
	if index < 0 || index >= l.size {
		return zero, false
	}
	if index == 0 {
		return l.PopFront()
	}
	prev := l.head
	for i := 1; i < index; i++ {
		prev = prev.next
	}
	node := prev.next
	prev.next = node.next
	if node == l.tail {
		l.tail = prev
	}
	l.size--
	value := node.value
	node.value, node.next = zero, nil
	return value, true
}

func (l *SinglyLinkedList[T]) Values() []T {
	values := make([]T, 0, l.size)
	for node := l.head; node != nil; node = node.next {
		values = append(values, node.value)
	}
	return values
}

// CircularSinglyList is a zero-value-ready singly linked ring.
type CircularSinglyList[T any] struct {
	head *singlyNode[T]
	tail *singlyNode[T]
	size int
}

func (l *CircularSinglyList[T]) Len() int { return l.size }
func (l *CircularSinglyList[T]) Empty() bool { return l.size == 0 }

func (l *CircularSinglyList[T]) PushFront(value T) {
	node := &singlyNode[T]{value: value}
	if l.head == nil {
		node.next = node
		l.head, l.tail = node, node
	} else {
		node.next = l.head
		l.tail.next = node
		l.head = node
	}
	l.size++
}

func (l *CircularSinglyList[T]) PushBack(value T) {
	node := &singlyNode[T]{value: value}
	if l.head == nil {
		node.next = node
		l.head, l.tail = node, node
	} else {
		node.next = l.head
		l.tail.next = node
		l.tail = node
	}
	l.size++
}

func (l *CircularSinglyList[T]) PopFront() (T, bool) {
	var zero T
	if l.head == nil {
		return zero, false
	}
	node := l.head
	if l.size == 1 {
		l.head, l.tail = nil, nil
	} else {
		l.head = node.next
		l.tail.next = l.head
	}
	l.size--
	value := node.value
	node.value, node.next = zero, nil
	return value, true
}

func (l *CircularSinglyList[T]) PopBack() (T, bool) {
	var zero T
	if l.tail == nil {
		return zero, false
	}
	if l.size == 1 {
		return l.PopFront()
	}
	prev := l.head
	for prev.next != l.tail {
		prev = prev.next
	}
	node := l.tail
	l.tail = prev
	l.tail.next = l.head
	l.size--
	value := node.value
	node.value, node.next = zero, nil
	return value, true
}

func (l *CircularSinglyList[T]) At(index int) (T, bool) {
	var zero T
	if index < 0 || index >= l.size {
		return zero, false
	}
	node := l.head
	for i := 0; i < index; i++ {
		node = node.next
	}
	return node.value, true
}

func (l *CircularSinglyList[T]) RotateForward() bool {
	if l.head == nil {
		return false
	}
	l.head, l.tail = l.head.next, l.tail.next
	return true
}

func (l *CircularSinglyList[T]) RotateBackward() bool {
	if l.tail == nil {
		return false
	}
	prev := l.head
	for prev.next != l.tail {
		prev = prev.next
	}
	l.tail, l.head = prev, l.tail
	return true
}

func (l *CircularSinglyList[T]) Values() []T {
	values := make([]T, 0, l.size)
	if l.head == nil {
		return values
	}
	for node, i := l.head, 0; i < l.size; node, i = node.next, i+1 {
		values = append(values, node.value)
	}
	return values
}

func (l *CircularList[T]) Len() int { return l.size }
func (l *CircularList[T]) Empty() bool { return l.size == 0 }

func (l *CircularList[T]) PushFront(value T) {
	node := &circularNode[T]{value: value}
	if l.head == nil {
		node.prev, node.next = node, node
		l.head = node
	} else {
		tail := l.head.prev
		node.prev, node.next = tail, l.head
		tail.next, l.head.prev = node, node
		l.head = node
	}
	l.size++
}

func (l *CircularList[T]) PushBack(value T) {
	node := &circularNode[T]{value: value}
	if l.head == nil {
		node.prev, node.next = node, node
		l.head = node
	} else {
		tail := l.head.prev
		node.prev, node.next = tail, l.head
		tail.next, l.head.prev = node, node
	}
	l.size++
}

func (l *CircularList[T]) PopFront() (T, bool) {
	var zero T
	if l.head == nil {
		return zero, false
	}
	return l.remove(l.head), true
}

func (l *CircularList[T]) PopBack() (T, bool) {
	var zero T
	if l.head == nil {
		return zero, false
	}
	return l.remove(l.head.prev), true
}

func (l *CircularList[T]) RotateForward() bool {
	if l.head == nil {
		return false
	}
	l.head = l.head.next
	return true
}

func (l *CircularList[T]) RotateBackward() bool {
	if l.head == nil {
		return false
	}
	l.head = l.head.prev
	return true
}

func (l *CircularList[T]) Values() []T {
	values := make([]T, 0, l.size)
	if l.head == nil {
		return values
	}
	node := l.head
	for i := 0; i < l.size; i++ {
		values = append(values, node.value)
		node = node.next
	}
	return values
}

func (l *CircularList[T]) remove(node *circularNode[T]) T {
	value := node.value
	if l.size == 1 {
		l.head = nil
	} else {
		node.prev.next = node.next
		node.next.prev = node.prev
		if node == l.head {
			l.head = node.next
		}
	}
	var zero T
	node.value = zero
	node.prev, node.next = nil, nil
	l.size--
	return value
}
