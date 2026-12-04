package sketch

import (
	"math"
	"testing"
)

func TestKLLExactSmallStreamAndDeterministicSeed(t *testing.T) {
	less := func(left, right int) bool { return left < right }
	first, err := NewKLL[int](16, less, 42)
	if err != nil {
		t.Fatal(err)
	}
	second, err := NewKLL[int](16, less, 42)
	if err != nil {
		t.Fatal(err)
	}
	for _, value := range []int{8, 1, 5, 3, 9, 2} {
		if !first.Add(value) || !second.Add(value) {
			t.Fatal("Add failed")
		}
	}
	if got := first.RetainedCount(); got != 6 {
		t.Fatalf("retained count=%d, want 6", got)
	}
	if got := kllRetainedWeight(first); got != first.TotalCount() {
		t.Fatalf("retained weight=%d, want total %d", got, first.TotalCount())
	}
	for rank, want := range []int{1, 2, 3, 5, 8, 9} {
		if got, ok := first.QuantileAt(uint64(rank)); !ok || got != want {
			t.Fatalf("QuantileAt(%d)=(%d,%t), want %d", rank, got, ok, want)
		}
	}
	if rank := first.Rank(5); rank != 4 {
		t.Fatalf("Rank(5)=%d, want 4", rank)
	}
	for level := range first.levels {
		if len(first.levels[level]) != len(second.levels[level]) {
			t.Fatalf("seeded sketches differ at level %d", level)
		}
		for index := range first.levels[level] {
			if first.levels[level][index] != second.levels[level][index] {
				t.Fatalf("seeded sketches differ at level %d item %d", level, index)
			}
		}
	}
	if _, ok := first.Quantile(math.NaN()); ok {
		t.Fatal("Quantile accepted NaN")
	}
}

func TestKLLApproximateQuantilesAcrossSeeds(t *testing.T) {
	const count = 50000
	const capacity = 128
	quantileRanks := []uint64{0, 500, 5000, 12500, 25000, 37500, 45000, 49500, count - 1}
	maxRankError := uint64(count / 20)
	for seed := uint64(1); seed <= 12; seed++ {
		sketch, err := NewKLL[int](capacity, func(left, right int) bool { return left < right }, seed)
		if err != nil {
			t.Fatal(err)
		}
		for value := 0; value < count; value++ {
			if !sketch.Add(value) {
				t.Fatalf("seed %d: Add(%d) failed", seed, value)
			}
		}
		if sketch.TotalCount() != count || sketch.RetainedCount() > capacity*8 {
			t.Fatalf("seed %d: total/retained=%d/%d", seed, sketch.TotalCount(), sketch.RetainedCount())
		}
		if got := kllRetainedWeight(sketch); got != sketch.TotalCount() {
			t.Fatalf("seed %d: retained weight=%d, want %d", seed, got, sketch.TotalCount())
		}
		for _, target := range quantileRanks {
			value, ok := sketch.QuantileAt(target)
			if !ok || absInt64(int64(value)-int64(target)) > int64(maxRankError) {
				t.Fatalf("seed %d: quantile rank %d returned %d (ok=%t), allowed error %d", seed, target, value, ok, maxRankError)
			}
		}
		for _, value := range []int{1000, 10000, 25000, 40000, 49000} {
			if rank := sketch.Rank(value); absInt64(int64(rank)-int64(value+1)) > int64(maxRankError) {
				t.Fatalf("seed %d: Rank(%d)=%d, want %d ± %d", seed, value, rank, value+1, maxRankError)
			}
		}
	}
}

func TestKLLMergeAndClear(t *testing.T) {
	less := func(left, right int) bool { return left < right }
	left, err := NewKLL[int](128, less, 11)
	if err != nil {
		t.Fatal(err)
	}
	right, err := NewKLL[int](128, less, 22)
	if err != nil {
		t.Fatal(err)
	}
	for value := 0; value < 25000; value++ {
		if !left.Add(value) {
			t.Fatalf("left Add(%d) failed", value)
		}
	}
	for value := 25000; value < 50000; value++ {
		if !right.Add(value) {
			t.Fatalf("right Add(%d) failed", value)
		}
	}
	if err := left.Merge(right); err != nil {
		t.Fatal(err)
	}
	if left.TotalCount() != 50000 {
		t.Fatalf("merged total=%d, want 50000", left.TotalCount())
	}
	if got := kllRetainedWeight(left); got != left.TotalCount() {
		t.Fatalf("merged retained weight=%d, want %d", got, left.TotalCount())
	}
	for _, target := range []uint64{500, 5000, 12500, 25000, 37500, 49500} {
		value, ok := left.QuantileAt(target)
		if !ok || absInt64(int64(value)-int64(target)) > 3000 {
			t.Fatalf("merged quantile rank %d returned %d (ok=%t)", target, value, ok)
		}
	}
	left.Clear()
	if left.TotalCount() != 0 || left.RetainedCount() != 0 || left.Capacity() != 128 {
		t.Fatal("Clear did not reset items while retaining configuration")
	}
	if _, ok := left.Quantile(0.5); ok {
		t.Fatal("empty sketch returned a quantile")
	}
	if !left.Add(5) || !left.Add(1) {
		t.Fatal("Add failed after Clear")
	}
	if value, ok := left.Quantile(0.5); !ok || value != 1 {
		t.Fatalf("quantile after Clear=(%d,%t), want 1", value, ok)
	}
	self, err := NewKLL[int](16, less, 33)
	if err != nil {
		t.Fatal(err)
	}
	for value := 0; value < 100; value++ {
		if !self.Add(value) {
			t.Fatalf("self-merge setup Add(%d) failed", value)
		}
	}
	if err := self.Merge(self); err != nil || self.TotalCount() != 200 || kllRetainedWeight(self) != 200 {
		t.Fatalf("self-merge count/weight=%d/%d, err=%v", self.TotalCount(), kllRetainedWeight(self), err)
	}
}

func TestKLLRejectsInvalidConfigAndCountOverflow(t *testing.T) {
	less := func(left, right int) bool { return left < right }
	for _, config := range []struct {
		capacity int
		less     func(int, int) bool
	}{{1, less}, {maxKLLCapacity + 1, less}, {8, nil}} {
		if _, err := NewKLL(config.capacity, config.less, 1); err == nil {
			t.Fatalf("accepted invalid config: %+v", config)
		}
	}
	var zero KLL[int]
	if zero.Add(1) || zero.RetainedCount() != 0 {
		t.Fatal("zero-value sketch reported an initialized result")
	}
	sketch, err := NewKLL[int](8, less, 1)
	if err != nil {
		t.Fatal(err)
	}
	if !sketch.Add(7) {
		t.Fatal("initial Add failed")
	}
	sketch.count = math.MaxUint64
	if sketch.Add(8) || sketch.RetainedCount() != 1 {
		t.Fatal("overflowing Add changed retained values")
	}
	other, err := NewKLL[int](16, less, 2)
	if err != nil {
		t.Fatal(err)
	}
	if err := sketch.Merge(other); err == nil {
		t.Fatal("Merge accepted an incompatible capacity")
	}
	sketch.capacity = 8
	sketch.count = math.MaxUint64
	before := sketch.RetainedCount()
	if err := sketch.Merge(sketch); err == nil || sketch.RetainedCount() != before {
		t.Fatal("overflowing self-merge changed the sketch")
	}
}

func kllRetainedWeight[T any](sketch *KLL[T]) uint64 {
	var total uint64
	for level, items := range sketch.levels {
		total += uint64(len(items)) * (uint64(1) << level)
	}
	return total
}
