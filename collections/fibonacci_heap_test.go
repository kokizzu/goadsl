package collections

import (
	"math/rand"
	"testing"
)

type fibonacciTestItem struct {
	priority int
	id       int
}

func fibonacciTestLess(left, right fibonacciTestItem) bool {
	if left.priority != right.priority {
		return left.priority < right.priority
	}
	return left.id < right.id
}

func TestFibonacciHeapRandomizedDecreaseKeyAndPop(t *testing.T) {
	rng := rand.New(rand.NewSource(20261205))
	heap := NewFibonacciHeap(fibonacciTestLess)
	live := make(map[FibonacciHeapHandle]fibonacciTestItem)
	for step := 0; step < 7000; step++ {
		action := rng.Intn(100)
		if len(live) == 0 || action < 45 {
			item := fibonacciTestItem{priority: rng.Intn(301) - 150, id: step}
			handle := heap.Push(item)
			live[handle] = item
		} else if action < 76 {
			handle, item := randomFibonacciHeapItem(rng, live)
			if rng.Intn(4) == 0 {
				increased := item
				increased.priority++
				if heap.DecreaseKey(handle, increased) {
					t.Fatal("DecreaseKey accepted an increased key")
				}
			} else {
				decreased := item
				decreased.priority -= rng.Intn(41) + 1
				if !heap.DecreaseKey(handle, decreased) {
					t.Fatal("DecreaseKey rejected a lower key")
				}
				live[handle] = decreased
			}
		} else {
			want := fibonacciHeapModelMinimum(live)
			got, ok := heap.Pop()
			if !ok || got != want {
				t.Fatalf("Pop() = %+v, %v; want %+v", got, ok, want)
			}
			handle, found := fibonacciHeapHandleFor(live, got)
			if !found {
				t.Fatal("popped value was absent from the model")
			}
			delete(live, handle)
			if heap.DecreaseKey(handle, fibonacciTestItem{priority: got.priority - 1, id: got.id}) {
				t.Fatal("DecreaseKey accepted a popped handle")
			}
		}
		if heap.Len() != len(live) || !fibonacciHeapValid(heap) {
			t.Fatalf("heap invariant failed after step %d (size %d, model %d)", step, heap.Len(), len(live))
		}
		got, ok := heap.Peek()
		if len(live) == 0 {
			if ok {
				t.Fatalf("Peek() = %+v, true on empty heap", got)
			}
		} else if want := fibonacciHeapModelMinimum(live); !ok || got != want {
			t.Fatalf("Peek() = %+v, %v; want %+v", got, ok, want)
		}
	}
	for len(live) > 0 {
		want := fibonacciHeapModelMinimum(live)
		got, ok := heap.Pop()
		if !ok || got != want {
			t.Fatalf("drain Pop() = %+v, %v; want %+v", got, ok, want)
		}
		handle, found := fibonacciHeapHandleFor(live, got)
		if !found {
			t.Fatal("drained value was absent from the model")
		}
		delete(live, handle)
		if !fibonacciHeapValid(heap) {
			t.Fatal("heap invariant failed while draining")
		}
	}
	if _, ok := heap.Pop(); ok || !heap.Empty() {
		t.Fatal("empty heap pop did not report failure")
	}
}

func TestFibonacciHeapCascadingCutsAndHandleReuse(t *testing.T) {
	heap := NewFibonacciHeap(fibonacciTestLess)
	handles := make([]FibonacciHeapHandle, 256)
	for id := range handles {
		handles[id] = heap.Push(fibonacciTestItem{priority: id, id: id})
	}
	if got, ok := heap.Pop(); !ok || got.id != 0 {
		t.Fatalf("first Pop() = %+v, %v; want id 0", got, ok)
	}

	var child, parent, sibling int
	found := false
	for index, node := range heap.nodes {
		if !node.active || node.parent < 0 || heap.nodes[node.parent].parent < 0 || heap.nodes[node.parent].degree < 2 {
			continue
		}
		parent = node.parent
		child = index
		sibling = heap.nodes[parent].child
		for range heap.nodes[parent].degree {
			if sibling != child {
				found = true
				break
			}
			sibling = heap.nodes[sibling].right
		}
		if found {
			break
		}
	}
	if !found {
		t.Fatal("consolidation did not produce a parent with two children and a grandparent")
	}

	childHandle := handles[heap.nodes[child].value.id]
	childValue := heap.nodes[child].value
	childValue.priority = -1000
	if !heap.DecreaseKey(childHandle, childValue) || !heap.nodes[parent].mark {
		t.Fatal("first child cut did not mark its non-root parent")
	}
	siblingHandle := handles[heap.nodes[sibling].value.id]
	siblingValue := heap.nodes[sibling].value
	siblingValue.priority = -2000
	if !heap.DecreaseKey(siblingHandle, siblingValue) || heap.nodes[parent].parent != -1 || heap.nodes[parent].mark {
		t.Fatal("second child cut did not cascade the marked parent to the root list")
	}
	if !fibonacciHeapValid(heap) {
		t.Fatal("heap invariant failed after cascading cuts")
	}

	stale := handles[255]
	heap.Clear()
	if heap.Len() != 0 || heap.DecreaseKey(stale, fibonacciTestItem{priority: -1, id: 1}) {
		t.Fatal("Clear did not empty the heap and invalidate handles")
	}
	reused := heap.Push(fibonacciTestItem{priority: 9, id: 999})
	if reused.index != stale.index || reused.generation == stale.generation || heap.DecreaseKey(stale, fibonacciTestItem{priority: -100, id: 1}) {
		t.Fatal("reused slot accepted a stale handle")
	}
	maxHeap := NewFibonacciHeap(func(left, right int) bool { return left > right })
	for _, value := range []int{2, 9, 4, 9, -1} {
		maxHeap.Push(value)
	}
	for _, want := range []int{9, 9, 4, 2, -1} {
		if got, ok := maxHeap.Pop(); !ok || got != want {
			t.Fatalf("max-heap Pop() = %d, %v; want %d", got, ok, want)
		}
	}
}

func TestFibonacciHeapReusesConsolidationScratch(t *testing.T) {
	heap := NewFibonacciHeap(func(left, right int) bool { return left < right })
	for value := 0; value < 512; value++ {
		heap.Push(value)
	}
	if value, ok := heap.Pop(); !ok || value != 0 {
		t.Fatalf("first Pop() = %d, %v; want 0", value, ok)
	}
	if len(heap.degrees) == 0 {
		t.Fatal("first consolidation did not initialize its degree table")
	}
	scratch := &heap.degrees[0]
	capacity := cap(heap.degrees)
	for expected := 1; expected < 65; expected++ {
		if value, ok := heap.Pop(); !ok || value != expected {
			t.Fatalf("Pop() = %d, %v; want %d", value, ok, expected)
		}
		if &heap.degrees[0] != scratch || cap(heap.degrees) != capacity {
			t.Fatal("Fibonacci heap reallocated its consolidation degree table")
		}
	}
}

func TestFibonacciHeapDeleteArbitraryItem(t *testing.T) {
	heap := NewFibonacciHeap(fibonacciTestLess)
	handles := make([]FibonacciHeapHandle, 64)
	for id := range handles {
		handles[id] = heap.Push(fibonacciTestItem{priority: id, id: id})
	}
	if got, ok := heap.Pop(); !ok || got.id != 0 {
		t.Fatalf("first Pop() = %+v, %v; want id 0", got, ok)
	}
	index := -1
	for candidate, node := range heap.nodes {
		if node.active && node.parent >= 0 {
			index = candidate
			break
		}
	}
	if index < 0 {
		t.Fatal("consolidation did not create a non-root item")
	}
	target := heap.nodes[index].value
	got, ok := heap.Delete(handles[target.id])
	if !ok || got != target {
		t.Fatalf("Delete(%d) = %+v, %v; want %+v", target.id, got, ok, target)
	}
	if heap.DecreaseKey(handles[target.id], target) || !fibonacciHeapValid(heap) {
		t.Fatal("Delete did not invalidate the handle or preserve heap invariants")
	}
	live := make(map[FibonacciHeapHandle]fibonacciTestItem)
	for id, handle := range handles {
		if id != 0 && id != target.id {
			live[handle] = fibonacciTestItem{priority: id, id: id}
		}
	}
	want := fibonacciHeapModelMinimum(live)
	if minimum, found := heap.Peek(); !found || minimum != want {
		t.Fatalf("Peek() after Delete = %+v, %v; want %+v", minimum, found, want)
	}
}

func randomFibonacciHeapItem(rng *rand.Rand, live map[FibonacciHeapHandle]fibonacciTestItem) (FibonacciHeapHandle, fibonacciTestItem) {
	index := rng.Intn(len(live))
	for handle, item := range live {
		if index == 0 {
			return handle, item
		}
		index--
	}
	panic("random Fibonacci heap item selection failed")
}

func fibonacciHeapHandleFor(live map[FibonacciHeapHandle]fibonacciTestItem, target fibonacciTestItem) (FibonacciHeapHandle, bool) {
	for handle, item := range live {
		if item == target {
			return handle, true
		}
	}
	return FibonacciHeapHandle{}, false
}

func fibonacciHeapModelMinimum(live map[FibonacciHeapHandle]fibonacciTestItem) fibonacciTestItem {
	var minimum fibonacciTestItem
	first := true
	for _, item := range live {
		if first || fibonacciTestLess(item, minimum) {
			minimum = item
			first = false
		}
	}
	return minimum
}

func fibonacciHeapValid[T any](heap *FibonacciHeap[T]) bool {
	if heap == nil || heap.less == nil || (heap.minimum < 0) != (heap.size == 0) {
		return false
	}
	seen := make(map[int]bool, heap.size)
	stack := make([]int, 0, heap.size)
	if heap.minimum >= 0 {
		if heap.nodes[heap.minimum].parent != -1 || heap.nodes[heap.minimum].mark {
			return false
		}
	}
	visitRing := func(start, parent int) ([]int, bool) {
		if start < 0 {
			return nil, true
		}
		members := make([]int, 0)
		current := start
		for {
			if current < 0 || current >= len(heap.nodes) || len(members) > heap.size {
				return nil, false
			}
			node := heap.nodes[current]
			if !node.active || node.parent != parent || parent < 0 && node.mark || node.left < 0 || node.left >= len(heap.nodes) || node.right < 0 || node.right >= len(heap.nodes) ||
				heap.nodes[node.left].right != current || heap.nodes[node.right].left != current || seen[current] {
				return nil, false
			}
			if parent >= 0 && heap.less(node.value, heap.nodes[parent].value) {
				return nil, false
			}
			seen[current] = true
			members = append(members, current)
			current = node.right
			if current == start {
				return members, true
			}
		}
	}

	roots, ok := visitRing(heap.minimum, -1)
	if !ok {
		return false
	}
	for _, root := range roots {
		if heap.less(heap.nodes[root].value, heap.nodes[heap.minimum].value) {
			return false
		}
		stack = append(stack, root)
	}
	for len(stack) > 0 {
		last := len(stack) - 1
		parent := stack[last]
		stack = stack[:last]
		children, valid := visitRing(heap.nodes[parent].child, parent)
		if !valid || len(children) != heap.nodes[parent].degree {
			return false
		}
		for _, child := range children {
			stack = append(stack, child)
		}
	}
	active := 0
	for index, node := range heap.nodes {
		if node.active {
			active++
			if !seen[index] {
				return false
			}
		}
	}
	return active == heap.size
}
