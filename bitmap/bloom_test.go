package bitmap

import (
	"math"
	"testing"
)

func TestBloomSizingMembershipAndClear(t *testing.T) {
	filter, err := NewBloomFilter[uint64](1000, 0.01, bloomTestHash)
	if err != nil {
		t.Fatal(err)
	}
	if filter.BitCount() < 9500 || filter.BitCount() > 9700 || filter.HashCount() != 7 {
		t.Fatalf("sizing = %d bits, %d hashes; want about 9590 bits and 7 hashes", filter.BitCount(), filter.HashCount())
	}
	for value := uint64(0); value < 1000; value++ {
		filter.Add(value)
	}
	for value := uint64(0); value < 1000; value++ {
		if !filter.MayContain(value) {
			t.Fatalf("false negative for inserted value %d", value)
		}
	}
	if rate := filter.EstimatedFalsePositiveRate(1000); math.Abs(rate-0.01) > 0.002 {
		t.Fatalf("estimated false-positive rate = %f, want about 0.01", rate)
	}
	falsePositives := 0
	for value := uint64(1) << 32; value < (uint64(1)<<32)+10000; value++ {
		if filter.MayContain(value) {
			falsePositives++
		}
	}
	if falsePositives > 300 {
		t.Fatalf("observed %d false positives in 10000 absent queries", falsePositives)
	}
	if filter.SetBitCount() == 0 {
		t.Fatal("Add did not set any bits")
	}
	filter.Clear()
	if filter.SetBitCount() != 0 || filter.MayContain(0) {
		t.Fatal("Clear left bits set")
	}
	if filter.BitCount() == 0 || filter.HashCount() != 7 {
		t.Fatal("Clear discarded filter configuration")
	}
}

func TestBloomGenericValuesAndInvalidConfiguration(t *testing.T) {
	type item struct {
		group string
		id    int
	}
	itemHash := func(value item) uint64 {
		return uint64(value.id)*0x9e3779b97f4a7c15 ^ uint64(len(value.group))
	}
	filter, err := NewBloomFilter[item](20, 0.05, itemHash)
	if err != nil {
		t.Fatal(err)
	}
	key := item{group: "students", id: 42}
	filter.Add(key)
	if !filter.MayContain(key) {
		t.Fatal("generic key produced a false negative")
	}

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
	} {
		if _, err := NewBloomFilter(config.expected, config.rate, config.hash); err == nil {
			t.Fatalf("accepted invalid config: %+v", config)
		}
	}
}

func bloomTestHash(value uint64) uint64 {
	value += 0x9e3779b97f4a7c15
	value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
	value = (value ^ (value >> 27)) * 0x94d049bb133111eb
	return value ^ (value >> 31)
}
