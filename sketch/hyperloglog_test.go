package sketch

import (
	"math"
	"testing"
)

func TestHyperLogLogEstimateDuplicatesAndClear(t *testing.T) {
	sketch, err := NewHyperLogLog[int](12, hyperLogLogTestHash)
	if err != nil {
		t.Fatal(err)
	}
	if sketch.Estimate() != 0 || sketch.RegisterCount() != 4096 || sketch.StorageBytes() != 4096 {
		t.Fatalf("new sketch estimate/count/storage = %f/%d/%d", sketch.Estimate(), sketch.RegisterCount(), sketch.StorageBytes())
	}
	if math.Abs(sketch.StandardError()-1.04/math.Sqrt(4096)) > 1e-12 {
		t.Fatalf("standard error = %f", sketch.StandardError())
	}
	for value := 0; value < 100_000; value++ {
		if !sketch.Add(value) {
			t.Fatalf("Add(%d) failed", value)
		}
	}
	estimate := sketch.Estimate()
	if math.Abs(estimate-100_000) > 8_000 {
		t.Fatalf("estimate = %.0f for 100000 distinct values", estimate)
	}
	for value := 0; value < 100_000; value++ {
		sketch.Add(value)
	}
	if sketch.Estimate() != estimate {
		t.Fatalf("adding duplicates changed estimate from %.0f to %.0f", estimate, sketch.Estimate())
	}
	sketch.Clear()
	if sketch.Estimate() != 0 || sketch.Precision() != 12 || sketch.RegisterCount() != 4096 {
		t.Fatal("Clear did not empty registers while preserving configuration")
	}
}

func TestHyperLogLogMergeAndPrecisionValidation(t *testing.T) {
	left, err := NewHyperLogLog[int](12, hyperLogLogTestHash)
	if err != nil {
		t.Fatal(err)
	}
	right, err := NewHyperLogLog[int](12, hyperLogLogTestHash)
	if err != nil {
		t.Fatal(err)
	}
	for value := 0; value < 50_000; value++ {
		left.Add(value)
		right.Add(value + 50_000)
	}
	if err := left.Merge(right); err != nil {
		t.Fatal(err)
	}
	if estimate := left.Estimate(); math.Abs(estimate-100_000) > 8_000 {
		t.Fatalf("merged estimate = %.0f for 100000 distinct values", estimate)
	}
	differentPrecision, err := NewHyperLogLog[int](11, hyperLogLogTestHash)
	if err != nil {
		t.Fatal(err)
	}
	if err := left.Merge(differentPrecision); err == nil {
		t.Fatal("merged sketches with different precision")
	}
	if err := left.Merge(nil); err == nil {
		t.Fatal("merged a nil sketch")
	}
}

func TestHyperLogLogRejectsInvalidConfiguration(t *testing.T) {
	for _, precision := range []uint8{0, 3, 19, 255} {
		if _, err := NewHyperLogLog[int](precision, hyperLogLogTestHash); err == nil {
			t.Fatalf("accepted precision %d", precision)
		}
	}
	if _, err := NewHyperLogLog[int](12, nil); err == nil {
		t.Fatal("accepted a nil hash function")
	}
	var zero HyperLogLog[int]
	if zero.Add(1) || zero.Estimate() != 0 || zero.StandardError() != 0 {
		t.Fatal("zero-value sketch reported an initialized result")
	}
}

func TestHyperLogLogSmallAndLargeRangeCorrections(t *testing.T) {
	low, err := NewHyperLogLog[int](12, hyperLogLogTestHash)
	if err != nil {
		t.Fatal(err)
	}
	for value := 0; value < 100; value++ {
		low.Add(value)
	}
	if estimate := low.Estimate(); math.Abs(estimate-100) > 10 {
		t.Fatalf("small-range estimate = %.2f for 100 values", estimate)
	}

	large, err := NewHyperLogLog[int](12, hyperLogLogTestHash)
	if err != nil {
		t.Fatal(err)
	}
	for index := range large.registers {
		large.registers[index] = 50
	}
	alpha := 0.7213 / (1 + 1.079/float64(large.RegisterCount()))
	raw := alpha * float64(large.RegisterCount()) * math.Exp2(50)
	if estimate := large.Estimate(); estimate <= raw || estimate >= math.Exp2(64) {
		t.Fatalf("large-range estimate = %g, want corrected finite estimate above %g", estimate, raw)
	}
	for index := range large.registers {
		large.registers[index] = 53
	}
	if estimate := large.Estimate(); estimate != math.Exp2(64) {
		t.Fatalf("estimate at the 64-bit hash-space limit = %g, want 2^64", estimate)
	}
}

func hyperLogLogTestHash(value int) uint64 {
	hash := uint64(value) + 0x9e3779b97f4a7c15
	hash = (hash ^ (hash >> 30)) * 0xbf58476d1ce4e5b9
	hash = (hash ^ (hash >> 27)) * 0x94d049bb133111eb
	return hash ^ (hash >> 31)
}
