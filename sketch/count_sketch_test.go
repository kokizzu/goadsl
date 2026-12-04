package sketch

import (
	"math"
	"testing"
)

func TestCountSketchSignedFrequencyAndMerge(t *testing.T) {
	sketch, err := NewCountSketch[int](2048, 9, countSketchTestHash)
	if err != nil {
		t.Fatal(err)
	}
	if sketch.Width() != 2048 || sketch.Depth() != 9 || sketch.StorageBytes() != 2048*9*8 {
		t.Fatalf("dimensions/storage = %dx%d/%d", sketch.Width(), sketch.Depth(), sketch.StorageBytes())
	}
	for value := 2; value < 1002; value++ {
		if !sketch.Update(value, 1) {
			t.Fatalf("Update(%d,+1) failed", value)
		}
	}
	if !sketch.Update(0, 5000) || !sketch.Update(1, -2000) {
		t.Fatal("signed heavy-item updates failed")
	}
	if estimate := sketch.Estimate(0); absInt64(estimate-5000) > 400 {
		t.Fatalf("positive frequency estimate = %d, want about 5000", estimate)
	}
	if estimate := sketch.Estimate(1); absInt64(estimate+2000) > 400 {
		t.Fatalf("negative frequency estimate = %d, want about -2000", estimate)
	}
	if !sketch.Update(42, -1) || !sketch.Update(42, 1) || sketch.Estimate(42) < -400 || sketch.Estimate(42) > 401 {
		t.Fatalf("cancelling signed updates produced %d", sketch.Estimate(42))
	}

	left, err := NewCountSketch[int](4096, 9, countSketchTestHash)
	if err != nil {
		t.Fatal(err)
	}
	right, err := NewCountSketch[int](4096, 9, countSketchTestHash)
	if err != nil {
		t.Fatal(err)
	}
	left.Update(7, 200)
	right.Update(7, 300)
	if err := left.Merge(right); err != nil || left.Estimate(7) != 500 {
		t.Fatalf("merged estimate=%d, err=%v", left.Estimate(7), err)
	}
	left.Clear()
	if left.Estimate(7) != 0 || left.Width() != 4096 {
		t.Fatal("Clear did not reset rows while retaining dimensions")
	}
}

func TestCountSketchRejectsInvalidDimensionsAndRollsBackOverflow(t *testing.T) {
	for _, config := range []struct {
		width int
		depth int
		hash  func(int) uint64
	}{
		{width: 0, depth: 3, hash: countSketchTestHash},
		{width: 10, depth: 0, hash: countSketchTestHash},
		{width: 10, depth: 2, hash: countSketchTestHash},
		{width: 1 << 24, depth: 3, hash: countSketchTestHash},
		{width: 10, depth: 3},
	} {
		if _, err := NewCountSketch(config.width, config.depth, config.hash); err == nil {
			t.Fatalf("accepted invalid config: %+v", config)
		}
	}
	var zero CountSketch[int]
	if zero.Update(1, 1) || zero.Estimate(1) != 0 {
		t.Fatal("zero-value sketch reported an initialized result")
	}

	sketch, err := NewCountSketch[int](8, 3, countSketchTestHash)
	if err != nil {
		t.Fatal(err)
	}
	if sketch.Update(7, math.MinInt64) {
		t.Fatal("Update accepted a delta that cannot be represented after a sign flip")
	}
	for index, value := range sketch.counters {
		if value != 0 {
			t.Fatalf("rejected minimum delta changed cell %d", index)
		}
	}
	hash := sketch.hash(7)
	lastRow := sketch.depth - 1
	lastIndex := lastRow*sketch.width + countSketchBucket(hash, uint64(lastRow), sketch.width)
	if countSketchSign(hash, uint64(lastRow)) > 0 {
		sketch.counters[lastIndex] = math.MaxInt64
	} else {
		sketch.counters[lastIndex] = -math.MaxInt64
	}
	before := append([]int64(nil), sketch.counters...)
	if sketch.Update(7, 1) {
		t.Fatal("Update succeeded despite a signed counter overflow")
	}
	for index := range before {
		if sketch.counters[index] != before[index] {
			t.Fatalf("failed update changed cell %d", index)
		}
	}

	mergeTarget, err := NewCountSketch[int](8, 3, countSketchTestHash)
	if err != nil {
		t.Fatal(err)
	}
	mergeSource, err := NewCountSketch[int](8, 3, countSketchTestHash)
	if err != nil {
		t.Fatal(err)
	}
	mergeSource.Update(7, 1)
	if countSketchSign(hash, uint64(lastRow)) > 0 {
		mergeTarget.counters[lastIndex] = math.MaxInt64
	} else {
		mergeTarget.counters[lastIndex] = -math.MaxInt64
	}
	mergeBefore := append([]int64(nil), mergeTarget.counters...)
	if err := mergeTarget.Merge(mergeSource); err == nil {
		t.Fatal("Merge succeeded despite a signed counter overflow")
	}
	for index := range mergeBefore {
		if mergeTarget.counters[index] != mergeBefore[index] {
			t.Fatalf("failed merge changed cell %d", index)
		}
	}
}

func countSketchTestHash(value int) uint64 {
	hash := uint64(value) + 0x9e3779b97f4a7c15
	hash = (hash ^ (hash >> 30)) * 0xbf58476d1ce4e5b9
	hash = (hash ^ (hash >> 27)) * 0x94d049bb133111eb
	return hash ^ (hash >> 31)
}

func absInt64(value int64) int64 {
	if value < 0 {
		return -value
	}
	return value
}
