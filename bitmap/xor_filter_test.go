package bitmap

import (
	"math"
	"testing"
)

func TestXorFilterMembershipSizingAndFalsePositiveRate(t *testing.T) {
	keys := make([]uint64, 1000)
	for i := range keys {
		keys[i] = uint64(i)
	}
	filter, err := NewXorFilter(keys, 0.01, bloomTestHash)
	if err != nil {
		t.Fatal(err)
	}
	if filter.Len() != len(keys) || filter.FingerprintBits() != 7 {
		t.Fatalf("filter has %d keys and %d fingerprint bits", filter.Len(), filter.FingerprintBits())
	}
	if rate := filter.MaximumFalsePositiveRate(); rate > 0.01 || rate <= 0 {
		t.Fatalf("maximum false-positive rate = %f, want in (0, 0.01]", rate)
	}
	if filter.TableSize() < len(keys) || filter.TableSize() > int(math.Ceil(1.23*float64(len(keys))+32))+2 {
		t.Fatalf("table size = %d, want about 1.23 times the distinct key count", filter.TableSize())
	}
	if filter.StorageBytes() != len(filter.fingerprints)*8 || filter.StorageBytes() >= filter.TableSize()*2 {
		t.Fatalf("packed table uses %d bytes for %d slots at %d bits", filter.StorageBytes(), filter.TableSize(), filter.FingerprintBits())
	}
	for _, key := range keys {
		if !filter.MayContain(key) {
			t.Fatalf("false negative for inserted key %d", key)
		}
	}
	falsePositives := 0
	for key := uint64(1) << 32; key < (uint64(1)<<32)+10000; key++ {
		if filter.MayContain(key) {
			falsePositives++
		}
	}
	if falsePositives > 250 {
		t.Fatalf("observed %d false positives in 10000 absent queries", falsePositives)
	}
}

func TestXorFilterDeduplicatesHashesAndSupportsEmptySets(t *testing.T) {
	constantHash := func(int) uint64 { return 7 }
	filter, err := NewXorFilter([]int{1, 2, 1, 3}, 0.1, constantHash)
	if err != nil {
		t.Fatal(err)
	}
	if filter.Len() != 1 || !filter.MayContain(1) || !filter.MayContain(2) {
		t.Fatalf("identical hashes were not represented as one filter key: len=%d", filter.Len())
	}

	empty, err := NewXorFilter([]uint64{}, 0.01, bloomTestHash)
	if err != nil || empty.Len() != 0 || empty.TableSize() != 0 || empty.MayContain(42) {
		t.Fatalf("empty filter = %#v, err=%v", empty, err)
	}
	var zero XorFilter[uint64]
	if zero.MayContain(42) || zero.MaximumFalsePositiveRate() != 0 {
		t.Fatal("zero-value filter reported an initialized result")
	}
}

func TestXorFilterPacksFingerprintWidthsAcrossWordBoundaries(t *testing.T) {
	keys := make([]uint64, 67)
	for i := range keys {
		keys[i] = uint64(i)
	}
	for _, config := range []struct {
		rate float64
		bits uint8
	}{
		{rate: 0.5, bits: 1},
		{rate: 0.01, bits: 7},
		{rate: 1.0 / 256, bits: 8},
		{rate: 1.0 / 512, bits: 9},
		{rate: 0.001, bits: 10},
		{rate: 1.0 / 65536, bits: 16},
	} {
		filter, err := NewXorFilter(keys, config.rate, bloomTestHash)
		if err != nil {
			t.Fatalf("rate %g: %v", config.rate, err)
		}
		if filter.FingerprintBits() != config.bits {
			t.Fatalf("rate %g produced %d fingerprint bits, want %d", config.rate, filter.FingerprintBits(), config.bits)
		}
		for _, key := range keys {
			if !filter.MayContain(key) {
				t.Fatalf("rate %g produced a false negative for %d", config.rate, key)
			}
		}
		packedBytes := (filter.TableSize()*int(config.bits) + 63) / 64 * 8
		if filter.StorageBytes() != packedBytes {
			t.Fatalf("rate %g uses %d bytes; packed size is %d", config.rate, filter.StorageBytes(), packedBytes)
		}
	}
}

func TestXorFilterRejectsInvalidConfiguration(t *testing.T) {
	for _, config := range []struct {
		rate float64
		hash func(uint64) uint64
	}{
		{rate: 0.01},
		{rate: 0},
		{rate: 1, hash: bloomTestHash},
		{rate: math.NaN(), hash: bloomTestHash},
		{rate: 1e-20, hash: bloomTestHash},
	} {
		if _, err := NewXorFilter([]uint64{1}, config.rate, config.hash); err == nil {
			t.Fatalf("accepted invalid config: %+v", config)
		}
	}
}
