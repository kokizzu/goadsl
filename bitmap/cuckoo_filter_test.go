package bitmap

import (
	"math"
	"testing"
)

func TestCuckooFilterSizingMembershipAndFalsePositiveRate(t *testing.T) {
	filter, err := NewCuckooFilter[uint64](1000, 0.01, bloomTestHash)
	if err != nil {
		t.Fatal(err)
	}
	if filter.FingerprintBits() != 10 || filter.Capacity() < 1000 || filter.BucketCount()&(filter.BucketCount()-1) != 0 {
		t.Fatalf("sizing = %d buckets, %d slots, %d fingerprint bits", filter.BucketCount(), filter.Capacity(), filter.FingerprintBits())
	}
	if rate := filter.MaximumFalsePositiveRate(); rate > 0.01 || rate <= 0 {
		t.Fatalf("maximum false-positive rate = %f, want in (0, 0.01]", rate)
	}
	for value := uint64(0); value < 1000; value++ {
		if !filter.Insert(value) {
			t.Fatalf("Insert(%d) failed below the configured load", value)
		}
	}
	for value := uint64(0); value < 1000; value++ {
		if !filter.MayContain(value) {
			t.Fatalf("false negative for inserted value %d", value)
		}
	}
	falsePositives := 0
	for value := uint64(1) << 32; value < (uint64(1)<<32)+10000; value++ {
		if filter.MayContain(value) {
			falsePositives++
		}
	}
	if falsePositives > 250 {
		t.Fatalf("observed %d false positives in 10000 absent queries", falsePositives)
	}
	if filter.Len() != 1000 {
		t.Fatalf("len = %d, want 1000", filter.Len())
	}
}

func TestCuckooFilterDuplicateDeletionAndClear(t *testing.T) {
	filter, err := NewCuckooFilter[int](1, 0.5, func(int) uint64 { return 7 })
	if err != nil {
		t.Fatal(err)
	}
	if !filter.Insert(42) || !filter.Insert(42) || filter.Len() != 2 {
		t.Fatal("duplicate Insert did not store two occurrences")
	}
	if !filter.Delete(42) || filter.Len() != 1 || !filter.MayContain(42) {
		t.Fatal("first Delete removed more than one duplicate")
	}
	if !filter.Delete(42) || filter.Len() != 0 || filter.MayContain(42) {
		t.Fatal("second Delete did not remove the last duplicate")
	}
	capacity := filter.Capacity()
	if filter.Delete(42) {
		t.Fatal("Delete reported a fingerprint in an empty filter")
	}
	if !filter.Insert(9) {
		t.Fatal("Insert failed after the filter was cleared")
	}
	filter.Clear()
	if filter.Len() != 0 || filter.Capacity() != capacity || filter.MayContain(9) {
		t.Fatal("Clear did not reset fingerprints while retaining sizing")
	}
}

func TestCuckooFilterFailedInsertRollsBack(t *testing.T) {
	filter, err := NewCuckooFilter[int](1, 0.5, func(int) uint64 { return 7 })
	if err != nil {
		t.Fatal(err)
	}
	for value := 0; value < filter.Capacity(); value++ {
		if !filter.Insert(value) {
			t.Fatalf("Insert(%d) failed before all slots were occupied", value)
		}
	}
	before := append([][cuckooFilterBucketSize]uint16(nil), filter.buckets...)
	if filter.Insert(100) {
		t.Fatal("Insert succeeded after all candidate slots were full")
	}
	if filter.Len() != filter.Capacity() {
		t.Fatalf("failed insert changed len to %d, want %d", filter.Len(), filter.Capacity())
	}
	for index := range before {
		if filter.buckets[index] != before[index] {
			t.Fatalf("failed insert changed bucket %d", index)
		}
	}
	for value := 0; value < filter.Capacity(); value++ {
		if !filter.MayContain(value) {
			t.Fatalf("failed insert lost a stored fingerprint at value %d", value)
		}
	}
}

func TestCuckooFilterRejectsInvalidConfiguration(t *testing.T) {
	for _, config := range []struct {
		expected uint64
		rate     float64
		hash     func(uint64) uint64
	}{
		{expected: 0, rate: 0.01, hash: bloomTestHash},
		{expected: 10, rate: 0, hash: bloomTestHash},
		{expected: 10, rate: 1, hash: bloomTestHash},
		{expected: 10, rate: math.NaN(), hash: bloomTestHash},
		{expected: 10, rate: 0.01},
		{expected: 10, rate: 1e-20, hash: bloomTestHash},
		{expected: ^uint64(0), rate: 0.01, hash: bloomTestHash},
	} {
		if _, err := NewCuckooFilter(config.expected, config.rate, config.hash); err == nil {
			t.Fatalf("accepted invalid config: %+v", config)
		}
	}
	var zero CuckooFilter[int]
	if zero.Insert(1) || zero.MayContain(1) || zero.Delete(1) || zero.MaximumFalsePositiveRate() != 0 {
		t.Fatal("zero-value filter reported an initialized result")
	}
}
