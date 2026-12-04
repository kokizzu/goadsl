package bitmap

import (
	"errors"
	"math"
)

const (
	cuckooFilterBucketSize = 4
	cuckooFilterMaxKicks   = 500
)

var errInvalidCuckooFilterConfig = errors.New("expected capacity, false-positive rate, and hash function must be valid")

type cuckooFilterChange struct {
	bucket int
	slot   int
	before uint16
}

// CuckooFilter is a generic approximate-membership filter with deletions.
// Each item is represented by a short fingerprint in one of two candidate
// buckets. False positives are possible. Delete should be called only for an
// item known to have been inserted: deleting a false positive can remove the
// matching fingerprint of another item.
//
// Insert returns false when bounded relocation cannot find a slot. A failed
// insertion restores every displaced fingerprint, leaving the filter intact.
// Construct filters with NewCuckooFilter; the zero value is not initialized.
// The supplied hash must be stable and well distributed.
type CuckooFilter[T any] struct {
	buckets         [][cuckooFilterBucketSize]uint16
	length          int
	fingerprintBits uint8
	hash            func(T) uint64
}

// NewCuckooFilter allocates a four-slot-bucket filter for expectedItems and
// targetRate. Bucket count is rounded up to a power of two at a 90% target
// load. Fingerprint width is chosen so the standard two-bucket bound
// 2*bucketSize/(2^bits-1) does not exceed targetRate. Insert can still fail
// early when the cuckoo graph has no short augmenting path.
func NewCuckooFilter[T any](expectedItems uint64, targetRate float64, hash func(T) uint64) (*CuckooFilter[T], error) {
	if expectedItems == 0 || !(targetRate > 0 && targetRate < 1) || hash == nil {
		return nil, errInvalidCuckooFilterConfig
	}
	fingerprintBits := math.Ceil(math.Log2(float64(2*cuckooFilterBucketSize)/targetRate + 1))
	if fingerprintBits < 1 {
		fingerprintBits = 1
	}
	if fingerprintBits > 16 {
		return nil, errInvalidCuckooFilterConfig
	}
	maxInt := int(^uint(0) >> 1)
	requestedBuckets := math.Ceil(float64(expectedItems) / (float64(cuckooFilterBucketSize) * 0.9))
	if math.IsInf(requestedBuckets, 0) || math.IsNaN(requestedBuckets) || requestedBuckets >= float64(maxInt/cuckooFilterBucketSize) {
		return nil, errInvalidCuckooFilterConfig
	}
	bucketCount := 2
	for float64(bucketCount) < requestedBuckets {
		if bucketCount > maxInt/cuckooFilterBucketSize/2 {
			return nil, errInvalidCuckooFilterConfig
		}
		bucketCount *= 2
	}
	return &CuckooFilter[T]{
		buckets:         make([][cuckooFilterBucketSize]uint16, bucketCount),
		fingerprintBits: uint8(fingerprintBits),
		hash:            hash,
	}, nil
}

// Len returns the number of fingerprints currently stored, including duplicate additions.
func (filter *CuckooFilter[T]) Len() int { return filter.length }

// Capacity returns the number of fingerprint slots in the two-choice buckets.
func (filter *CuckooFilter[T]) Capacity() int { return len(filter.buckets) * cuckooFilterBucketSize }

// BucketCount returns the number of four-slot buckets.
func (filter *CuckooFilter[T]) BucketCount() int { return len(filter.buckets) }

// FingerprintBits returns the number of bits used by each fingerprint.
func (filter *CuckooFilter[T]) FingerprintBits() uint8 { return filter.fingerprintBits }

// MaximumFalsePositiveRate returns the standard bound from two buckets and
// the configured fingerprint width, assuming a uniform hash.
func (filter *CuckooFilter[T]) MaximumFalsePositiveRate() float64 {
	if filter.fingerprintBits == 0 {
		return 0
	}
	return float64(2*cuckooFilterBucketSize) / float64((uint64(1)<<filter.fingerprintBits)-1)
}

// Insert adds one occurrence of value. Duplicate additions use separate
// fingerprints and are removed one at a time. It returns false without
// changing the filter if bounded relocation cannot find a slot.
func (filter *CuckooFilter[T]) Insert(value T) bool {
	if len(filter.buckets) == 0 || filter.hash == nil {
		return false
	}
	hash := filter.hash(value)
	fingerprint := filter.fingerprint(hash)
	first := int(hash & uint64(len(filter.buckets)-1))
	start := first
	if hash&(uint64(1)<<63) != 0 {
		start = filter.alternate(first, fingerprint)
	}
	return filter.insertFingerprint(fingerprint, start)
}

// MayContain returns false only when value is definitely absent. A true
// result may be a false positive.
func (filter *CuckooFilter[T]) MayContain(value T) bool {
	if len(filter.buckets) == 0 || filter.hash == nil {
		return false
	}
	hash := filter.hash(value)
	fingerprint := filter.fingerprint(hash)
	first := int(hash & uint64(len(filter.buckets)-1))
	second := filter.alternate(first, fingerprint)
	return filter.containsFingerprint(fingerprint, first) || (second != first && filter.containsFingerprint(fingerprint, second))
}

// Delete removes one matching fingerprint and reports whether one was found.
// Because the filter is approximate, deleting a false-positive query can
// remove another item's fingerprint and cause that item to be missed later.
func (filter *CuckooFilter[T]) Delete(value T) bool {
	if len(filter.buckets) == 0 || filter.hash == nil {
		return false
	}
	hash := filter.hash(value)
	fingerprint := filter.fingerprint(hash)
	first := int(hash & uint64(len(filter.buckets)-1))
	second := filter.alternate(first, fingerprint)
	if slot, found := filter.findFingerprint(fingerprint, first); found {
		filter.buckets[first][slot] = 0
		filter.length--
		return true
	}
	if second != first {
		if slot, found := filter.findFingerprint(fingerprint, second); found {
			filter.buckets[second][slot] = 0
			filter.length--
			return true
		}
	}
	return false
}

// Clear removes all fingerprints while retaining the allocated buckets and
// hash configuration.
func (filter *CuckooFilter[T]) Clear() {
	clear(filter.buckets)
	filter.length = 0
}

func (filter *CuckooFilter[T]) fingerprint(hash uint64) uint16 {
	mask := (uint64(1) << filter.fingerprintBits) - 1
	fingerprint := uint16((hash >> 32) & mask)
	if fingerprint == 0 {
		return 1
	}
	return fingerprint
}

func (filter *CuckooFilter[T]) alternate(bucket int, fingerprint uint16) int {
	mask := uint64(len(filter.buckets) - 1)
	delta := int(cuckooFilterMix(uint64(fingerprint)) & mask)
	if delta == 0 {
		delta = 1
	}
	return bucket ^ delta
}

func (filter *CuckooFilter[T]) containsFingerprint(fingerprint uint16, bucket int) bool {
	for _, candidate := range filter.buckets[bucket] {
		if candidate == fingerprint {
			return true
		}
	}
	return false
}

func (filter *CuckooFilter[T]) findFingerprint(fingerprint uint16, bucket int) (int, bool) {
	for slot, candidate := range filter.buckets[bucket] {
		if candidate == fingerprint {
			return slot, true
		}
	}
	return 0, false
}

func (filter *CuckooFilter[T]) insertFingerprint(fingerprint uint16, bucket int) bool {
	changes := make([]cuckooFilterChange, 0, 4)
	state := cuckooFilterMix(uint64(fingerprint) ^ uint64(bucket)<<32 ^ uint64(filter.length+1)*0x9e3779b97f4a7c15)
	if state == 0 {
		state = 0x9e3779b97f4a7c15
	}
	current := fingerprint
	for kick := 0; kick < cuckooFilterMaxKicks; kick++ {
		state ^= state << 13
		state ^= state >> 7
		state ^= state << 17
		slot := int(state & (cuckooFilterBucketSize - 1))
		before := filter.buckets[bucket][slot]
		if before == 0 {
			filter.buckets[bucket][slot] = current
			filter.length++
			return true
		}
		changes = append(changes, cuckooFilterChange{bucket: bucket, slot: slot, before: before})
		filter.buckets[bucket][slot] = current
		current = before
		bucket = filter.alternate(bucket, current)
	}
	for index := len(changes) - 1; index >= 0; index-- {
		change := changes[index]
		filter.buckets[change.bucket][change.slot] = change.before
	}
	return false
}

func cuckooFilterMix(value uint64) uint64 {
	value ^= value >> 30
	value *= 0xbf58476d1ce4e5b9
	value ^= value >> 27
	value *= 0x94d049bb133111eb
	return value ^ (value >> 31)
}
