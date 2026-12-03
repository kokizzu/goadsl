package collections

import (
	"math/rand"
	"reflect"
	"sort"
	"testing"
)

func TestDequeWrapGrowAndClear(t *testing.T) {
	var deque Deque[int]
	for i := 0; i < 8; i++ {
		deque.PushBack(i)
	}
	for i := 0; i < 5; i++ {
		if got, ok := deque.PopFront(); !ok || got != i {
			t.Fatalf("pop front = %d, %v; want %d, true", got, ok, i)
		}
	}
	for i := 8; i < 16; i++ {
		deque.PushBack(i)
	}
	deque.PushFront(-1)
	deque.PushBack(16)
	want := []int{-1, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16}
	if got := dequeValues(&deque); !reflect.DeepEqual(got, want) {
		t.Fatalf("deque values = %v, want %v", got, want)
	}
	for _, value := range want {
		if got, ok := deque.PopFront(); !ok || got != value {
			t.Fatalf("drain = %d, %v; want %d", got, ok, value)
		}
	}
	if _, ok := deque.PopBack(); ok || !deque.Empty() {
		t.Fatal("expected empty deque after drain")
	}
}

func TestQueueFIFO(t *testing.T) {
	var queue Queue[string]
	queue.Enqueue("a")
	queue.Enqueue("b")
	queue.Enqueue("c")
	for _, want := range []string{"a", "b", "c"} {
		if got, ok := queue.Dequeue(); !ok || got != want {
			t.Fatalf("dequeue = %q, %v; want %q", got, ok, want)
		}
	}
	if _, ok := queue.Dequeue(); ok {
		t.Fatal("dequeued from empty queue")
	}
}

func TestHeapOrdering(t *testing.T) {
	heap := NewHeap(func(a, b int) bool { return a < b })
	values := []int{4, 1, 9, -2, 4, 0, 17, 3}
	for _, value := range values {
		heap.Push(value)
	}
	sort.Ints(values)
	for _, want := range values {
		if got, ok := heap.Pop(); !ok || got != want {
			t.Fatalf("pop = %d, %v; want %d", got, ok, want)
		}
	}
	if _, ok := heap.Peek(); ok || !heap.Empty() {
		t.Fatal("expected empty heap")
	}
}

func TestVListCrossesSegments(t *testing.T) {
	var values VList[int]
	for i := 0; i < VListChunkSize*2+9; i++ {
		values.Append(i)
	}
	for _, index := range []int{0, VListChunkSize - 1, VListChunkSize, VListChunkSize*2 + 8} {
		if got, ok := values.At(index); !ok || got != index {
			t.Fatalf("At(%d) = %d, %v", index, got, ok)
		}
	}
	if !values.Set(VListChunkSize, -1) {
		t.Fatal("Set rejected valid index")
	}
	if got, _ := values.At(VListChunkSize); got != -1 {
		t.Fatalf("Set result = %d", got)
	}
	if _, ok := values.At(values.Len()); ok || values.Set(-1, 1) {
		t.Fatal("accepted invalid index")
	}
}

func TestUnrolledListMatchesSlice(t *testing.T) {
	var list UnrolledList[int]
	var want []int
	rng := rand.New(rand.NewSource(19))
	for step := 0; step < 2000; step++ {
		if len(want) == 0 || rng.Intn(3) != 0 {
			index := rng.Intn(len(want) + 1)
			value := rng.Intn(10000)
			if !list.Insert(index, value) {
				t.Fatalf("insert rejected index %d", index)
			}
			want = append(want, 0)
			copy(want[index+1:], want[index:])
			want[index] = value
		} else {
			index := rng.Intn(len(want))
			got, ok := list.Remove(index)
			if !ok || got != want[index] {
				t.Fatalf("remove(%d) = %d, %v; want %d", index, got, ok, want[index])
			}
			want = append(want[:index], want[index+1:]...)
		}
		if list.Len() != len(want) || !reflect.DeepEqual(list.Values(), want) {
			t.Fatalf("step %d: values %v, want %v", step, list.Values(), want)
		}
		for block := list.head; block != nil; block = block.next {
			if len(block.values) == 0 || len(block.values) > UnrolledBlockSize {
				t.Fatalf("invalid block size %d", len(block.values))
			}
			if block.next != nil && block.next.prev != block {
				t.Fatal("broken block links")
			}
		}
	}
}

func TestLinkedListInsertRemoveAndMove(t *testing.T) {
	var list LinkedList[int]
	list.PushBack(2)
	list.PushFront(1)
	list.PushBack(4)
	if !list.Insert(2, 3) || !reflect.DeepEqual(list.Values(), []int{1, 2, 3, 4}) {
		t.Fatalf("insert result: %v", list.Values())
	}
	if !list.MoveToFront(2) || !reflect.DeepEqual(list.Values(), []int{3, 1, 2, 4}) {
		t.Fatalf("move front result: %v", list.Values())
	}
	if got, ok := list.Remove(2); !ok || got != 2 {
		t.Fatalf("remove = %d, %v", got, ok)
	}
	if got, ok := list.PopBack(); !ok || got != 4 {
		t.Fatalf("pop back = %d, %v", got, ok)
	}
	if got, ok := list.PopFront(); !ok || got != 3 {
		t.Fatalf("pop front = %d, %v", got, ok)
	}
	if list.Len() != 1 || list.head != list.tail || list.head.prev != nil || list.tail.next != nil {
		t.Fatal("single-element linked-list invariant failed")
	}
}

func TestCircularListRotationAndRemoval(t *testing.T) {
	var list CircularList[int]
	list.PushBack(1)
	list.PushBack(2)
	list.PushBack(3)
	if !list.RotateForward() || !reflect.DeepEqual(list.Values(), []int{2, 3, 1}) {
		t.Fatalf("forward rotation = %v", list.Values())
	}
	if !list.RotateBackward() || !reflect.DeepEqual(list.Values(), []int{1, 2, 3}) {
		t.Fatalf("backward rotation = %v", list.Values())
	}
	if got, ok := list.PopBack(); !ok || got != 3 {
		t.Fatalf("pop back = %d, %v", got, ok)
	}
	if got, ok := list.PopFront(); !ok || got != 1 {
		t.Fatalf("pop front = %d, %v", got, ok)
	}
	if got, ok := list.PopFront(); !ok || got != 2 || !list.Empty() {
		t.Fatalf("last pop = %d, %v; list len %d", got, ok, list.Len())
	}
	if _, ok := list.PopBack(); ok {
		t.Fatal("popped from empty circular list")
	}
}

func TestSinglyLinkedListMutationAndReuse(t *testing.T) {
	var list SinglyLinkedList[string]
	list.PushBack("b")
	list.PushFront("a")
	list.PushBack("d")
	if !list.Insert(2, "c") || !reflect.DeepEqual(list.Values(), []string{"a", "b", "c", "d"}) {
		t.Fatalf("insert result: %v", list.Values())
	}
	if got, ok := list.Remove(2); !ok || got != "c" {
		t.Fatalf("remove = %q, %v", got, ok)
	}
	if got, ok := list.PopFront(); !ok || got != "a" {
		t.Fatalf("pop front = %q, %v", got, ok)
	}
	if got, ok := list.PopFront(); !ok || got != "b" {
		t.Fatalf("pop front = %q, %v", got, ok)
	}
	if got, ok := list.PopFront(); !ok || got != "d" || !list.Empty() || list.tail != nil {
		t.Fatalf("last pop = %q, %v; len %d", got, ok, list.Len())
	}
	if _, ok := list.PopFront(); ok {
		t.Fatal("popped from empty singly linked list")
	}
}

func TestCircularSinglyListRotationsAndEnds(t *testing.T) {
	var list CircularSinglyList[int]
	list.PushBack(1)
	list.PushBack(2)
	list.PushFront(0)
	if !reflect.DeepEqual(list.Values(), []int{0, 1, 2}) || list.tail.next != list.head {
		t.Fatalf("initial ring = %v", list.Values())
	}
	if !list.RotateForward() || !reflect.DeepEqual(list.Values(), []int{1, 2, 0}) {
		t.Fatalf("forward rotation = %v", list.Values())
	}
	if !list.RotateBackward() || !reflect.DeepEqual(list.Values(), []int{0, 1, 2}) {
		t.Fatalf("backward rotation = %v", list.Values())
	}
	if got, ok := list.PopBack(); !ok || got != 2 || list.tail.next != list.head {
		t.Fatalf("pop back = %d, %v", got, ok)
	}
	if got, ok := list.PopFront(); !ok || got != 0 {
		t.Fatalf("pop front = %d, %v", got, ok)
	}
	if got, ok := list.PopBack(); !ok || got != 1 || !list.Empty() {
		t.Fatalf("last pop = %d, %v", got, ok)
	}
	if _, ok := list.PopBack(); ok {
		t.Fatal("popped from empty singly circular list")
	}
}

func dequeValues[T any](d *Deque[T]) []T {
	values := make([]T, 0, d.Len())
	for i := 0; i < d.Len(); i++ {
		value, _ := d.At(i)
		values = append(values, value)
	}
	return values
}
