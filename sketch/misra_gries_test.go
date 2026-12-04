package sketch

import (
	"math"
	"testing"
)

func TestMisraGriesWeightedUpdatesMatchRepeatedItems(t *testing.T) {
	weighted, err := NewMisraGries[int](3, func(left, right int) bool { return left == right })
	if err != nil {
		t.Fatal(err)
	}
	repeated, err := NewMisraGries[int](3, func(left, right int) bool { return left == right })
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
	if weighted.TotalCount() != repeated.TotalCount() || weighted.ErrorBound() != repeated.ErrorBound() {
		t.Fatalf("weighted totals/error=%d/%d; repeated=%d/%d", weighted.TotalCount(), weighted.ErrorBound(), repeated.TotalCount(), repeated.ErrorBound())
	}
	for value := 0; value < 8; value++ {
		if got, want := weighted.Estimate(value), repeated.Estimate(value); got != want {
			t.Fatalf("Estimate(%d): weighted=%d, repeated=%d", value, got, want)
		}
	}
}

func TestMisraGriesHeavyHittersAndMergeBounds(t *testing.T) {
	newSketch := func() *MisraGries[int] {
		sketch, err := NewMisraGries[int](5, func(left, right int) bool { return left == right })
		if err != nil {
			t.Fatal(err)
		}
		return sketch
	}
	left, right := newSketch(), newSketch()
	actual := make(map[int]uint64)
	for _, part := range []struct {
		sketch   *MisraGries[int]
		values   [][2]int
		noiseLow int
		noiseHi  int
	}{{left, [][2]int{{0, 250}, {1, 200}}, 10, 16}, {right, [][2]int{{0, 250}, {1, 200}}, 16, 21}} {
		for _, item := range part.values {
			if !part.sketch.AddN(item[0], uint64(item[1])) {
				t.Fatalf("AddN(%d,%d) failed", item[0], item[1])
			}
			actual[item[0]] += uint64(item[1])
		}
		for value := part.noiseLow; value < part.noiseHi; value++ {
			if !part.sketch.AddN(value, 100) {
				t.Fatalf("AddN(%d,100) failed", value)
			}
			actual[value] += 100
		}
	}
	if err := left.Merge(right); err != nil {
		t.Fatal(err)
	}
	if left.TotalCount() != 2000 || len(left.Candidates()) > left.Capacity() {
		t.Fatalf("merged count/candidate count = %d/%d", left.TotalCount(), len(left.Candidates()))
	}
	if left.ErrorBound() > left.TotalCount()/uint64(left.Capacity()+1) {
		t.Fatalf("error bound %d exceeds N/(k+1)=%d", left.ErrorBound(), left.TotalCount()/uint64(left.Capacity()+1))
	}
	for value, count := range actual {
		estimate := left.Estimate(value)
		if estimate > count || count-estimate > left.ErrorBound() {
			t.Fatalf("value %d: estimate=%d, actual=%d, error bound=%d", value, estimate, count, left.ErrorBound())
		}
	}
	for _, value := range []int{0, 1} {
		if left.Estimate(value) == 0 {
			t.Fatalf("heavy hitter %d was dropped", value)
		}
	}
}

func TestMisraGriesGenericEqualityAndReset(t *testing.T) {
	type key struct {
		name string
		data []byte
	}
	sketch, err := NewMisraGries[key](2, func(left, right key) bool { return left.name == right.name })
	if err != nil {
		t.Fatal(err)
	}
	if !sketch.Add(key{name: "same", data: []byte{1}}) || !sketch.Add(key{name: "same", data: []byte{2}}) {
		t.Fatal("Add failed for a non-comparable generic value")
	}
	if estimate := sketch.Estimate(key{name: "same"}); estimate != 2 {
		t.Fatalf("equivalent key estimate=%d, want 2", estimate)
	}
	entries := sketch.Candidates()
	entries[0].Count = 0
	if sketch.Estimate(key{name: "same"}) != 2 {
		t.Fatal("Candidates exposed mutable counter storage")
	}
	sketch.Clear()
	if sketch.TotalCount() != 0 || sketch.ErrorBound() != 0 || len(sketch.Candidates()) != 0 || sketch.Capacity() != 2 {
		t.Fatal("Clear did not reset state while retaining configuration")
	}
}

func TestMisraGriesRejectsInvalidConfigAndRollsBackOverflow(t *testing.T) {
	equal := func(left, right int) bool { return left == right }
	for _, config := range []struct {
		capacity int
		equal    func(int, int) bool
	}{{0, equal}, {maxMisraGriesCandidates + 1, equal}, {2, nil}} {
		if _, err := NewMisraGries(config.capacity, config.equal); err == nil {
			t.Fatalf("accepted invalid config: %+v", config)
		}
	}
	var zero MisraGries[int]
	if zero.Add(1) || zero.Estimate(1) != 0 || zero.Capacity() != 0 {
		t.Fatal("zero-value sketch reported an initialized result")
	}

	sketch, err := NewMisraGries[int](2, equal)
	if err != nil {
		t.Fatal(err)
	}
	if !sketch.Add(7) {
		t.Fatal("initial Add failed")
	}
	sketch.total = math.MaxUint64
	before := sketch.Candidates()
	if sketch.AddN(7, 1) {
		t.Fatal("AddN succeeded despite stream-count overflow")
	}
	if sketch.TotalCount() != math.MaxUint64 || sketch.Estimate(7) != before[0].Count {
		t.Fatal("failed AddN changed sketch state")
	}

	other, err := NewMisraGries[int](2, equal)
	if err != nil {
		t.Fatal(err)
	}
	if !other.Add(9) {
		t.Fatal("source Add failed")
	}
	before = sketch.Candidates()
	if err := sketch.Merge(other); err == nil {
		t.Fatal("Merge succeeded despite stream-count overflow")
	}
	if sketch.TotalCount() != math.MaxUint64 || sketch.Estimate(7) != before[0].Count || sketch.Estimate(9) != 0 {
		t.Fatal("failed Merge changed sketch state")
	}

	different, err := NewMisraGries[int](3, equal)
	if err != nil {
		t.Fatal(err)
	}
	if err := other.Merge(different); err == nil {
		t.Fatal("Merge accepted a different candidate capacity")
	}
}
