package sketch

import (
	"math"
	"testing"
)

func TestSpaceSavingWeightedUpdatesMatchRepeatedItems(t *testing.T) {
	hash := func(value int) uint64 { return uint64(value) }
	equal := func(left, right int) bool { return left == right }
	weighted, err := NewSpaceSaving[int](3, hash, equal)
	if err != nil {
		t.Fatal(err)
	}
	repeated, err := NewSpaceSaving[int](3, hash, equal)
	if err != nil {
		t.Fatal(err)
	}
	for _, update := range []struct {
		value int
		count uint64
	}{{1, 8}, {2, 6}, {3, 4}, {4, 10}, {5, 1}, {1, 5}} {
		if !weighted.AddN(update.value, update.count) {
			t.Fatalf("AddN(%d,%d) failed", update.value, update.count)
		}
		for range update.count {
			if !repeated.Add(update.value) {
				t.Fatalf("Add(%d) failed", update.value)
			}
		}
	}
	if weighted.TotalCount() != repeated.TotalCount() || weighted.CandidateCount() != repeated.CandidateCount() {
		t.Fatalf("weighted totals/candidates=%d/%d; repeated=%d/%d", weighted.TotalCount(), weighted.CandidateCount(), repeated.TotalCount(), repeated.CandidateCount())
	}
	for value := 0; value < 8; value++ {
		left, leftOK := weighted.Estimate(value)
		right, rightOK := repeated.Estimate(value)
		if leftOK != rightOK || left != right {
			t.Fatalf("Estimate(%d): weighted=(%+v,%t), repeated=(%+v,%t)", value, left, leftOK, right, rightOK)
		}
	}
}

func TestSpaceSavingBoundsAndTopOrder(t *testing.T) {
	hash := func(value int) uint64 { return uint64(value) }
	equal := func(left, right int) bool { return left == right }
	sketch, err := NewSpaceSaving[int](5, hash, equal)
	if err != nil {
		t.Fatal(err)
	}
	actual := make(map[int]uint64)
	for _, item := range []struct {
		value int
		count uint64
	}{{0, 500}, {1, 400}, {2, 300}, {3, 200}, {4, 100}, {5, 100}, {6, 100}, {7, 100}, {8, 100}, {9, 100}} {
		if !sketch.AddN(item.value, item.count) {
			t.Fatalf("AddN(%d,%d) failed", item.value, item.count)
		}
		actual[item.value] += item.count
	}
	if sketch.TotalCount() != 2000 || sketch.CandidateCount() != 5 {
		t.Fatalf("total/candidate count=%d/%d", sketch.TotalCount(), sketch.CandidateCount())
	}
	for _, entry := range sketch.Top(5) {
		if entry.Count < entry.Error || entry.Count-entry.Error > actual[entry.Value] || actual[entry.Value] > entry.Count {
			t.Fatalf("candidate %d estimate/error=%d/%d, actual=%d", entry.Value, entry.Count, entry.Error, actual[entry.Value])
		}
	}
	zero, zeroOK := sketch.Estimate(0)
	one, oneOK := sketch.Estimate(1)
	if !zeroOK || zero.Count == 0 || !oneOK || one.Count == 0 {
		t.Fatal("frequent items were not retained")
	}
	for _, limit := range []int{1, 3, 5, 50} {
		top := sketch.Top(limit)
		want := min(limit, sketch.CandidateCount())
		if len(top) != want {
			t.Fatalf("Top(%d) returned %d items, want %d", limit, len(top), want)
		}
		for index := 1; index < len(top); index++ {
			if top[index-1].Count < top[index].Count {
				t.Fatalf("Top(%d) is not sorted descending: %+v", limit, top)
			}
		}
	}
	if len(sketch.Top(0)) != 0 || len(sketch.Top(-1)) != 0 {
		t.Fatal("Top accepted a non-positive limit")
	}
}

func TestSpaceSavingHashCollisionsAndGenericEquality(t *testing.T) {
	type key struct {
		name string
		data []byte
	}
	sketch, err := NewSpaceSaving[key](2, func(key) uint64 { return 7 }, func(left, right key) bool { return left.name == right.name })
	if err != nil {
		t.Fatal(err)
	}
	if !sketch.AddN(key{name: "same", data: []byte{1}}, 4) || !sketch.Add(key{name: "other"}) || !sketch.Add(key{name: "same", data: []byte{2}}) {
		t.Fatal("Add failed for colliding hashes or non-comparable values")
	}
	entry, ok := sketch.Estimate(key{name: "same"})
	if !ok || entry.Count != 5 || entry.Error != 0 {
		t.Fatalf("equivalent key estimate=(%+v,%t), want count 5 and zero error", entry, ok)
	}
	if _, ok := sketch.Estimate(key{name: "missing"}); ok {
		t.Fatal("Estimate found an absent key under a colliding hash")
	}

	replacements, err := NewSpaceSaving[int](4, func(int) uint64 { return 7 }, func(left, right int) bool { return left == right })
	if err != nil {
		t.Fatal(err)
	}
	for value := 0; value < 200; value++ {
		if !replacements.AddN(value, uint64(value%5+1)) {
			t.Fatalf("collision replacement AddN(%d) failed", value)
		}
		if value%10 == 0 {
			assertSpaceSavingInvariants(t, replacements)
			for _, candidate := range replacements.Top(replacements.Capacity()) {
				if estimated, ok := replacements.Estimate(candidate.Value); !ok || estimated != candidate {
					t.Fatalf("colliding lookup for %d returned (%+v,%t), want %+v", candidate.Value, estimated, ok, candidate)
				}
			}
		}
	}
}

func TestSpaceSavingClearAndOverflowRollback(t *testing.T) {
	hash := func(value int) uint64 { return uint64(value) }
	equal := func(left, right int) bool { return left == right }
	if _, err := NewSpaceSaving[int](0, hash, equal); err == nil {
		t.Fatal("accepted zero capacity")
	}
	if _, err := NewSpaceSaving[int](maxSpaceSavingCounters+1, hash, equal); err == nil {
		t.Fatal("accepted excessive capacity")
	}
	if _, err := NewSpaceSaving[int](4, nil, equal); err == nil {
		t.Fatal("accepted nil hash")
	}
	var zero SpaceSaving[int]
	if zero.Add(1) || zero.CandidateCount() != 0 {
		t.Fatal("zero-value sketch reported an initialized result")
	}
	sketch, err := NewSpaceSaving[int](2, hash, equal)
	if err != nil {
		t.Fatal(err)
	}
	if !sketch.Add(1) || !sketch.Add(2) {
		t.Fatal("initial Add failed")
	}
	sketch.total = math.MaxUint64 - 5
	entry, ok := sketch.Estimate(1)
	if !ok {
		t.Fatal("expected existing estimate")
	}
	sketch.counters[0].Count = math.MaxUint64 - 2
	if sketch.AddN(1, 4) || sketch.TotalCount() != math.MaxUint64-5 {
		t.Fatal("overflowing AddN changed total")
	}
	if got, _ := sketch.Estimate(1); got.Count != math.MaxUint64-2 || got.Error != entry.Error {
		t.Fatal("overflowing AddN changed counter")
	}
	sketch.Clear()
	if sketch.TotalCount() != 0 || sketch.CandidateCount() != 0 || sketch.Capacity() != 2 {
		t.Fatal("Clear did not reset items while retaining configuration")
	}
	if !sketch.Add(9) {
		t.Fatal("Add failed after Clear")
	}
}

func assertSpaceSavingInvariants[T any](t *testing.T, sketch *SpaceSaving[T]) {
	t.Helper()
	if len(sketch.heap) != sketch.active || sketch.active > sketch.capacity {
		t.Fatalf("active/heap/capacity=%d/%d/%d", sketch.active, len(sketch.heap), sketch.capacity)
	}
	for position, index := range sketch.heap {
		if index < 0 || index >= sketch.active || sketch.counters[index].HeapPosition != position {
			t.Fatalf("heap position %d references invalid counter %d", position, index)
		}
		left := position*2 + 1
		right := left + 1
		if left < len(sketch.heap) && sketch.less(sketch.heap[left], index) {
			t.Fatalf("heap property violated at position %d", position)
		}
		if right < len(sketch.heap) && sketch.less(sketch.heap[right], index) {
			t.Fatalf("heap property violated at position %d", position)
		}
	}
	used := 0
	mask := len(sketch.index) - 1
	for position, slot := range sketch.index {
		if !slot.Used {
			continue
		}
		used++
		home := int(slot.Hash & uint64(mask))
		if (position-home+len(sketch.index))&mask != slot.Distance {
			t.Fatalf("index slot %d has distance %d, inconsistent with home %d", position, slot.Distance, home)
		}
		counter := sketch.counters[slot.Index]
		if found, ok := sketch.Estimate(counter.Value); !ok || found.Count != counter.Count || found.Error != counter.Error {
			t.Fatalf("index failed to find candidate at slot %d", position)
		}
	}
	if used != sketch.active {
		t.Fatalf("index has %d used slots for %d candidates", used, sketch.active)
	}
}
