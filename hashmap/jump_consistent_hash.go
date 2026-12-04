package hashmap

const maxJumpConsistentBuckets = 1<<31 - 1

// JumpConsistentHash maps a well-distributed 64-bit key to a sequential bucket
// ID in [0, bucketCount). It returns -1 when bucketCount is outside 1..2^31-1.
// Hash non-integer keys before calling this function. The algorithm uses O(1)
// extra space and O(log bucketCount) expected time.
func JumpConsistentHash(key uint64, bucketCount int) int {
	if bucketCount <= 0 || bucketCount > maxJumpConsistentBuckets {
		return -1
	}

	bucket := int64(-1)
	jump := uint64(0)
	for jump < uint64(bucketCount) {
		bucket = int64(jump)
		key = key*2862933555777941757 + 1
		denominator := float64((key >> 33) + 1)
		jump = uint64(float64(bucket+1) * (2147483648.0 / denominator))
	}
	return int(bucket)
}
