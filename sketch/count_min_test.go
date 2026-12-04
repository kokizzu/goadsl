package sketch

import (
	"math"
	"testing"
)

func TestCountMinSizingFrequencyAndMerge(t *testing.T) {
	sketch, err := NewCountMinSketch[int](0.01, 0.001, countMinTestHash)
	if err != nil {
		t.Fatal(err)
	}
	if sketch.Width() != 272 || sketch.Depth() != 7 || sketch.StorageBytes() != 272*7*8 {
		t.Fatalf("dimensions/storage = %dx%d/%d, want 272x7/%d", sketch.Width(), sketch.Depth(), sketch.StorageBytes(), 272*7*8)
	}
	for value := 0; value < 10_000; value++ {
		if !sketch.Add(value) {
			t.Fatalf("Add(%d) failed", value)
		}
	}
	if !sketch.AddN(0, 90_000) || sketch.TotalCount() != 100_000 {
		t.Fatal("weighted update failed")
	}
	if estimate := sketch.Estimate(0); estimate < 90_001 || float64(estimate-90_001) > sketch.ErrorBound() {
		t.Fatalf("heavy-item estimate %d violates one-sided error bound %.0f", estimate, sketch.ErrorBound())
	}
	for value := 0; value < 10_000; value++ {
		estimate := sketch.Estimate(value)
		actual := uint64(1)
		if value == 0 {
			actual = 90_001
		}
		if estimate < actual || float64(estimate-actual) > sketch.ErrorBound() {
			t.Fatalf("estimate(%d)=%d, actual=%d, error bound=%.0f", value, estimate, actual, sketch.ErrorBound())
		}
	}

	left, err := NewCountMinSketch[int](0.01, 0.001, countMinTestHash)
	if err != nil {
		t.Fatal(err)
	}
	right, err := NewCountMinSketch[int](0.01, 0.001, countMinTestHash)
	if err != nil {
		t.Fatal(err)
	}
	for value := 0; value < 5000; value++ {
		left.Add(value)
		right.Add(value + 5000)
	}
	if err := left.Merge(right); err != nil || left.TotalCount() != 10_000 {
		t.Fatalf("Merge total=%d, err=%v", left.TotalCount(), err)
	}
	for value := 0; value < 10_000; value++ {
		if left.Estimate(value) < 1 {
			t.Fatalf("merged sketch underestimated key %d", value)
		}
	}
	left.Clear()
	if left.TotalCount() != 0 || left.Estimate(1) != 0 || left.Width() != 272 {
		t.Fatal("Clear did not reset counters while retaining dimensions")
	}
}

func TestCountMinRejectsInvalidInputsAndRollsBackOverflow(t *testing.T) {
	for _, config := range []struct {
		epsilon float64
		delta   float64
		hash    func(int) uint64
	}{
		{epsilon: 0, delta: 0.1, hash: countMinTestHash},
		{epsilon: 1, delta: 0.1, hash: countMinTestHash},
		{epsilon: math.NaN(), delta: 0.1, hash: countMinTestHash},
		{epsilon: 0.01, delta: 0, hash: countMinTestHash},
		{epsilon: 0.01, delta: 1, hash: countMinTestHash},
		{epsilon: 0.01, delta: math.NaN(), hash: countMinTestHash},
		{epsilon: 0.01, delta: 0.1},
		{epsilon: 1e-12, delta: 0.1, hash: countMinTestHash},
	} {
		if _, err := NewCountMinSketch(config.epsilon, config.delta, config.hash); err == nil {
			t.Fatalf("accepted invalid config: %+v", config)
		}
	}
	var zero CountMinSketch[int]
	if zero.Add(1) || zero.AddN(1, 0) || zero.Estimate(1) != 0 || zero.ErrorBound() != 0 {
		t.Fatal("zero-value sketch reported an initialized result")
	}

	sketch, err := NewCountMinSketch[int](0.1, 0.1, countMinTestHash)
	if err != nil {
		t.Fatal(err)
	}
	hash := sketch.hash(7)
	indices := make([]int, sketch.depth)
	for row := 0; row < sketch.depth; row++ {
		indices[row] = countMinCell(hash, uint64(row), sketch.width) + row*sketch.width
		sketch.counters[indices[row]] = math.MaxUint64
	}
	before := append([]uint64(nil), sketch.counters...)
	if sketch.Add(7) {
		t.Fatal("Add succeeded after its counter reached MaxUint64")
	}
	for index := range before {
		if sketch.counters[index] != before[index] {
			t.Fatalf("failed add changed cell %d", index)
		}
	}

	mergeTarget, err := NewCountMinSketch[int](0.1, 0.1, countMinTestHash)
	if err != nil {
		t.Fatal(err)
	}
	mergeSource, err := NewCountMinSketch[int](0.1, 0.1, countMinTestHash)
	if err != nil {
		t.Fatal(err)
	}
	if !mergeSource.Add(7) {
		t.Fatal("source Add failed")
	}
	lastRow := mergeTarget.depth - 1
	lastIndex := lastRow*mergeTarget.width + countMinCell(countMinTestHash(7), uint64(lastRow), mergeTarget.width)
	mergeTarget.counters[lastIndex] = math.MaxUint64
	mergeBefore := append([]uint64(nil), mergeTarget.counters...)
	if err := mergeTarget.Merge(mergeSource); err == nil {
		t.Fatal("Merge succeeded despite a counter overflow")
	}
	for index := range mergeBefore {
		if mergeTarget.counters[index] != mergeBefore[index] {
			t.Fatalf("failed merge changed cell %d", index)
		}
	}
	if mergeTarget.TotalCount() != 0 {
		t.Fatalf("failed merge changed total to %d", mergeTarget.TotalCount())
	}
}

func countMinTestHash(value int) uint64 {
	hash := uint64(value) + 0x9e3779b97f4a7c15
	hash = (hash ^ (hash >> 30)) * 0xbf58476d1ce4e5b9
	hash = (hash ^ (hash >> 27)) * 0x94d049bb133111eb
	return hash ^ (hash >> 31)
}
