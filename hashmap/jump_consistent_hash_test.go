package hashmap

import "testing"

func TestJumpConsistentHashSharedFixtures(t *testing.T) {
	fixtures := []struct {
		key     uint64
		buckets int
		want    int
	}{
		{key: 0, buckets: 1, want: 0},
		{key: 1, buckets: 10, want: 6},
		{key: 1, buckets: 1000, want: 549},
		{key: 1, buckets: maxJumpConsistentBuckets, want: 262355607},
		{key: 42, buckets: 2, want: 1},
		{key: 42, buckets: 3, want: 2},
		{key: 42, buckets: 100, want: 43},
		{key: ^uint64(0), buckets: 100, want: 92},
		{key: ^uint64(0), buckets: 1000, want: 313},
		{key: 0x123456789abcdef0, buckets: 10, want: 4},
		{key: 0x9e3779b97f4a7c15, buckets: 1000, want: 838},
		{key: 0x9e3779b97f4a7c15, buckets: maxJumpConsistentBuckets, want: 1680513372},
	}
	for _, fixture := range fixtures {
		if got := JumpConsistentHash(fixture.key, fixture.buckets); got != fixture.want {
			t.Errorf("JumpConsistentHash(%#x, %d) = %d, want %d", fixture.key, fixture.buckets, got, fixture.want)
		}
	}
}

func TestJumpConsistentHashRejectsInvalidBucketCount(t *testing.T) {
	for _, buckets := range []int{-1, 0, maxJumpConsistentBuckets + 1} {
		if got := JumpConsistentHash(42, buckets); got != -1 {
			t.Errorf("JumpConsistentHash(42, %d) = %d, want -1", buckets, got)
		}
	}
}

func TestJumpConsistentHashMinimalRemappingWhenGrowing(t *testing.T) {
	for buckets := 1; buckets < 128; buckets++ {
		for sample := uint64(0); sample < 4096; sample++ {
			key := jumpConsistentHashTestSplitMix64(sample)
			previous := JumpConsistentHash(key, buckets)
			grown := JumpConsistentHash(key, buckets+1)
			if grown != previous && grown != buckets {
				t.Fatalf("growing from %d buckets remapped key %#x from %d to %d", buckets, key, previous, grown)
			}
		}
	}
}

func TestJumpConsistentHashDeterministicDistribution(t *testing.T) {
	const bucketCount = 97
	const samples = 100_000
	var counts [bucketCount]int
	for sample := uint64(0); sample < samples; sample++ {
		bucket := JumpConsistentHash(jumpConsistentHashTestSplitMix64(sample), bucketCount)
		if bucket < 0 || bucket >= bucketCount {
			t.Fatalf("returned out-of-range bucket %d", bucket)
		}
		counts[bucket]++
	}
	for bucket, count := range counts {
		if count < 900 || count > 1160 {
			t.Errorf("bucket %d received %d of %d keys", bucket, count, samples)
		}
	}
}

func jumpConsistentHashTestSplitMix64(value uint64) uint64 {
	value += 0x9e3779b97f4a7c15
	value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
	value = (value ^ (value >> 27)) * 0x94d049bb133111eb
	return value ^ (value >> 31)
}
