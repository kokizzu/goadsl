package collections

import (
	"math/rand"
	"slices"
	"testing"
)

func TestMinMaxHeapBuildAndEndpoints(t *testing.T) {
	heap, err := NewMinMaxHeap[int](func(left, right int) bool { return left < right })
	if err != nil {
		t.Fatal(err)
	}
	values := []int{7, 1, 9, 2, 8, 2, 5, -4, 100, 0}
	if !heap.Build(values) {
		t.Fatal("Build failed")
	}
	values[0] = 999
	if got, ok := heap.PeekMin(); !ok || got != -4 {
		t.Fatalf("PeekMin()=(%d,%t), want -4", got, ok)
	}
	if got, ok := heap.PeekMax(); !ok || got != 100 {
		t.Fatalf("PeekMax()=(%d,%t), want 100", got, ok)
	}
	for len(heap.items) > 0 {
		minimum, minOK := heap.PopMin()
		if !minOK {
			t.Fatal("PopMin failed before heap emptied")
		}
		if len(heap.items) > 0 {
			next, _ := heap.PeekMin()
			if minimum > next {
				t.Fatalf("PopMin order decreased: %d then %d", minimum, next)
			}
		}
	}
	if _, ok := heap.PopMin(); ok {
		t.Fatal("PopMin succeeded on an empty heap")
	}
	if _, ok := heap.PeekMax(); ok {
		t.Fatal("PeekMax succeeded on an empty heap")
	}
	if !heap.Build([]int{7, 1, 9, 2, 8, 2, 5, -4, 100, 0}) {
		t.Fatal("Build failed after draining")
	}
	for len(heap.items) > 0 {
		maximum, maxOK := heap.PopMax()
		if !maxOK {
			t.Fatal("PopMax failed before heap emptied")
		}
		if len(heap.items) > 0 {
			next, _ := heap.PeekMax()
			if maximum < next {
				t.Fatalf("PopMax order increased: %d then %d", maximum, next)
			}
		}
	}
}

func TestMinMaxHeapRandomOperationsMatchSortedModel(t *testing.T) {
	heap, err := NewMinMaxHeap[int](func(left, right int) bool { return left < right })
	if err != nil {
		t.Fatal(err)
	}
	model := make([]int, 0)
	rng := rand.New(rand.NewSource(120425))
	for step := 0; step < 5000; step++ {
		op := rng.Intn(4)
		if len(model) == 0 || op < 2 {
			value := rng.Intn(201) - 100
			if !heap.Push(value) {
				t.Fatalf("step %d: Push(%d) failed", step, value)
			}
			model = append(model, value)
		} else if op == 2 {
			sorted := append([]int(nil), model...)
			slices.Sort(sorted)
			got, ok := heap.PopMin()
			if !ok || got != sorted[0] {
				t.Fatalf("step %d: PopMin()=(%d,%t), want %d", step, got, ok, sorted[0])
			}
			model = removeOneInt(model, sorted[0])
		} else {
			sorted := append([]int(nil), model...)
			slices.Sort(sorted)
			want := sorted[len(sorted)-1]
			got, ok := heap.PopMax()
			if !ok || got != want {
				t.Fatalf("step %d: PopMax()=(%d,%t), want %d", step, got, ok, want)
			}
			model = removeOneInt(model, want)
		}
		assertMinMaxHeapMatches(t, heap, model, step)
	}
	for len(model) > 0 {
		sorted := append([]int(nil), model...)
		slices.Sort(sorted)
		got, ok := heap.PopMin()
		if !ok || got != sorted[0] {
			t.Fatalf("final PopMin()=(%d,%t), want %d", got, ok, sorted[0])
		}
		model = removeOneInt(model, sorted[0])
	}
	if heap.Len() != 0 {
		t.Fatal("heap did not drain")
	}
}

func TestMinMaxHeapClearAndInvalidConfiguration(t *testing.T) {
	if _, err := NewMinMaxHeap[int](nil); err == nil {
		t.Fatal("accepted nil ordering function")
	}
	var zero MinMaxHeap[int]
	if zero.Push(1) || zero.Len() != 0 {
		t.Fatal("zero-value heap reported initialized state")
	}
	heap, err := NewMinMaxHeap[int](func(left, right int) bool { return left < right })
	if err != nil {
		t.Fatal(err)
	}
	if !heap.Build([]int{4, 1, 9}) {
		t.Fatal("Build failed")
	}
	heap.Clear()
	if heap.Len() != 0 || len(heap.items) != 0 {
		t.Fatal("Clear did not remove all items")
	}
	if got, ok := heap.PopMax(); ok || got != 0 {
		t.Fatalf("PopMax on empty heap=(%d,%t)", got, ok)
	}
}

func TestMinMaxHeapCustomGenericOrdering(t *testing.T) {
	type priorityItem struct {
		priority int
		name     string
	}
	heap, err := NewMinMaxHeap[priorityItem](func(left, right priorityItem) bool {
		return left.priority < right.priority
	})
	if err != nil {
		t.Fatal(err)
	}
	for _, item := range []priorityItem{{4, "four"}, {1, "one"}, {9, "nine"}, {3, "three"}} {
		if !heap.Push(item) {
			t.Fatalf("Push(%+v) failed", item)
		}
	}
	if item, ok := heap.PeekMin(); !ok || item.priority != 1 || item.name != "one" {
		t.Fatalf("PeekMin()=(%+v,%t)", item, ok)
	}
	if item, ok := heap.PopMax(); !ok || item.priority != 9 || item.name != "nine" {
		t.Fatalf("PopMax()=(%+v,%t)", item, ok)
	}
}

func assertMinMaxHeapMatches(t *testing.T, heap *MinMaxHeap[int], model []int, step int) {
	t.Helper()
	assertMinMaxHeapInvariant(t, heap, step)
	if heap.Len() != len(model) {
		t.Fatalf("step %d: Len()=%d, model=%d", step, heap.Len(), len(model))
	}
	if len(model) == 0 {
		if _, ok := heap.PeekMin(); ok {
			t.Fatalf("step %d: empty heap has a minimum", step)
		}
		if _, ok := heap.PeekMax(); ok {
			t.Fatalf("step %d: empty heap has a maximum", step)
		}
		return
	}
	minimum, maximum := model[0], model[0]
	for _, value := range model[1:] {
		minimum = min(minimum, value)
		maximum = max(maximum, value)
	}
	if got, ok := heap.PeekMin(); !ok || got != minimum {
		t.Fatalf("step %d: PeekMin()=(%d,%t), want %d", step, got, ok, minimum)
	}
	if got, ok := heap.PeekMax(); !ok || got != maximum {
		t.Fatalf("step %d: PeekMax()=(%d,%t), want %d", step, got, ok, maximum)
	}
}

func assertMinMaxHeapInvariant(t *testing.T, heap *MinMaxHeap[int], step int) {
	t.Helper()
	for index, value := range heap.items {
		minimumLevel := minMaxLevel(index)
		firstChild := index*2 + 1
		for descendant := firstChild; descendant <= firstChild+1 && descendant < len(heap.items); descendant++ {
			if (minimumLevel && heap.items[descendant] < value) || (!minimumLevel && heap.items[descendant] > value) {
				t.Fatalf("step %d: min-max heap child invariant at %d -> %d", step, index, descendant)
			}
		}
		firstGrandchild := index*4 + 3
		for descendant := firstGrandchild; descendant <= firstGrandchild+3 && descendant < len(heap.items); descendant++ {
			if (minimumLevel && heap.items[descendant] < value) || (!minimumLevel && heap.items[descendant] > value) {
				t.Fatalf("step %d: min-max heap grandchild invariant at %d -> %d", step, index, descendant)
			}
		}
	}
}

func removeOneInt(values []int, target int) []int {
	for index, value := range values {
		if value == target {
			return append(values[:index], values[index+1:]...)
		}
	}
	return values
}
