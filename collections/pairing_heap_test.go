package collections

import (
	"math/rand"
	"testing"
)

type pairingTestItem struct {
	priority int
	id       int
}

func pairingTestLess(left, right pairingTestItem) bool {
	if left.priority != right.priority {
		return left.priority < right.priority
	}
	return left.id < right.id
}

func TestPairingHeapRandomizedDecreaseKeyAndPop(t *testing.T) {
	rng := rand.New(rand.NewSource(20261204))
	heap := NewPairingHeap(pairingTestLess)
	live := make(map[PairingHeapHandle]pairingTestItem)
	for step := 0; step < 6000; step++ {
		action := rng.Intn(100)
		if len(live) == 0 || action < 45 {
			item := pairingTestItem{priority: rng.Intn(201) - 100, id: step}
			handle := heap.Push(item)
			live[handle] = item
		} else if action < 75 {
			handle, item := randomPairingHeapItem(rng, live)
			if rng.Intn(4) == 0 {
				increased := item
				increased.priority++
				if heap.DecreaseKey(handle, increased) {
					t.Fatal("DecreaseKey accepted an increased key")
				}
			} else {
				decreased := item
				decreased.priority -= rng.Intn(31) + 1
				if !heap.DecreaseKey(handle, decreased) {
					t.Fatal("DecreaseKey rejected a lower key")
				}
				live[handle] = decreased
			}
		} else {
			want := pairingHeapModelMinimum(live)
			got, ok := heap.Pop()
			if !ok || got != want {
				t.Fatalf("Pop() = %+v, %v; want %+v", got, ok, want)
			}
			var stale PairingHeapHandle
			found := false
			for handle, item := range live {
				if item == got {
					stale = handle
					delete(live, handle)
					found = true
					break
				}
			}
			if !found {
				t.Fatal("popped value was absent from the model")
			}
			if heap.DecreaseKey(stale, pairingTestItem{priority: got.priority - 1, id: got.id}) {
				t.Fatal("DecreaseKey accepted a popped handle")
			}
		}
		if heap.Len() != len(live) || !pairingHeapValid(heap) {
			t.Fatalf("heap invariant failed after step %d (size %d, model %d)", step, heap.Len(), len(live))
		}
		got, ok := heap.Peek()
		if len(live) == 0 {
			if ok {
				t.Fatalf("Peek() = %+v, true on empty heap", got)
			}
		} else if want := pairingHeapModelMinimum(live); !ok || got != want {
			t.Fatalf("Peek() = %+v, %v; want %+v", got, ok, want)
		}
	}
	for len(live) > 0 {
		want := pairingHeapModelMinimum(live)
		got, ok := heap.Pop()
		if !ok || got != want {
			t.Fatalf("drain Pop() = %+v, %v; want %+v", got, ok, want)
		}
		for handle, item := range live {
			if item == got {
				delete(live, handle)
				break
			}
		}
		if !pairingHeapValid(heap) {
			t.Fatal("heap invariant failed while draining")
		}
	}
	if _, ok := heap.Pop(); ok || !heap.Empty() {
		t.Fatal("empty heap pop did not report failure")
	}
}

func TestPairingHeapClearAndHandleReuse(t *testing.T) {
	heap := NewPairingHeap(func(left, right int) bool { return left < right })
	stale := heap.Push(10)
	if value, ok := heap.Pop(); !ok || value != 10 {
		t.Fatalf("Pop() = %d, %v; want 10, true", value, ok)
	}
	reused := heap.Push(20)
	if reused.index != stale.index || reused.generation == stale.generation {
		t.Fatalf("slot was not safely reused: old=%+v new=%+v", stale, reused)
	}
	if heap.DecreaseKey(stale, 1) {
		t.Fatal("stale handle remained valid after slot reuse")
	}
	live := heap.Push(30)
	heap.Clear()
	if heap.Len() != 0 || heap.DecreaseKey(live, 1) || heap.DecreaseKey(reused, 1) {
		t.Fatal("Clear did not empty the heap and invalidate handles")
	}
	if value, ok := heap.Peek(); ok {
		t.Fatalf("Peek() = %d, true after Clear", value)
	}
	maxHeap := NewPairingHeap(func(left, right int) bool { return left > right })
	for _, value := range []int{2, 9, 4, 9, -1} {
		maxHeap.Push(value)
	}
	for _, want := range []int{9, 9, 4, 2, -1} {
		if got, ok := maxHeap.Pop(); !ok || got != want {
			t.Fatalf("max-heap Pop() = %d, %v; want %d", got, ok, want)
		}
	}
}

func randomPairingHeapItem(rng *rand.Rand, live map[PairingHeapHandle]pairingTestItem) (PairingHeapHandle, pairingTestItem) {
	index := rng.Intn(len(live))
	for handle, item := range live {
		if index == 0 {
			return handle, item
		}
		index--
	}
	panic("random pairing heap item selection failed")
}

func pairingHeapModelMinimum(live map[PairingHeapHandle]pairingTestItem) pairingTestItem {
	var minimum pairingTestItem
	first := true
	for _, item := range live {
		if first || pairingTestLess(item, minimum) {
			minimum = item
			first = false
		}
	}
	return minimum
}

func pairingHeapValid[T any](heap *PairingHeap[T]) bool {
	if heap == nil || heap.less == nil {
		return false
	}
	seen := make(map[int]bool, heap.size)
	stack := make([]int, 0, heap.size)
	if heap.root >= 0 {
		if heap.nodes[heap.root].parent != -1 || heap.nodes[heap.root].previousSibling != -1 || heap.nodes[heap.root].nextSibling != -1 {
			return false
		}
		stack = append(stack, heap.root)
	}
	for len(stack) > 0 {
		last := len(stack) - 1
		index := stack[last]
		stack = stack[:last]
		if index < 0 || index >= len(heap.nodes) || seen[index] || !heap.nodes[index].active {
			return false
		}
		seen[index] = true
		previous := -1
		for child := heap.nodes[index].firstChild; child >= 0; child = heap.nodes[child].nextSibling {
			if child >= len(heap.nodes) || heap.nodes[child].parent != index || heap.nodes[child].previousSibling != previous || heap.less(heap.nodes[child].value, heap.nodes[index].value) {
				return false
			}
			stack = append(stack, child)
			previous = child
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
	return active == heap.size && ((heap.root < 0) == (heap.size == 0))
}
