package bitmap

import (
	"errors"
	"math"
)

const bloomLn2 = 0.693147180559945309417232121458176568

var errInvalidBloomConfig = errors.New("expected capacity, false-positive rate, and hash function must be valid")

// BloomFilter is a generic approximate-membership filter. It may return false
// positives, but a value added with the same hash function never returns a
// false negative. The supplied hash must be stable and well distributed.
type BloomFilter[T any] struct {
	words       []uint64
	bitCount    uint64
	hashCount   uint64
	setBitCount uint64
	hash        func(T) uint64
}

// NewBloomFilter allocates a filter sized for expectedItems and targetRate.
// Bit count and probe count use the standard optimal Bloom-filter formulas.
func NewBloomFilter[T any](expectedItems uint64, targetRate float64, hash func(T) uint64) (*BloomFilter[T], error) {
	if expectedItems == 0 || !(targetRate > 0 && targetRate < 1) || hash == nil {
		return nil, errInvalidBloomConfig
	}

	requestedBits := math.Ceil(-float64(expectedItems) * math.Log(targetRate) / (bloomLn2 * bloomLn2))
	if math.IsInf(requestedBits, 0) || math.IsNaN(requestedBits) || requestedBits >= math.Exp2(64) {
		return nil, errInvalidBloomConfig
	}
	if requestedBits < 64 {
		requestedBits = 64
	}
	requestedHashes := math.Round(requestedBits / float64(expectedItems) * bloomLn2)
	if requestedHashes < 1 {
		requestedHashes = 1
	}
	maxInt := int(^uint(0) >> 1)
	wordCountFloat := math.Ceil(requestedBits / 64)
	if math.IsInf(requestedHashes, 0) || math.IsNaN(requestedHashes) || requestedHashes > float64(maxInt) || wordCountFloat > float64(maxInt) {
		return nil, errInvalidBloomConfig
	}
	bitCount := uint64(requestedBits)
	if bitCount > ^uint64(0)-63 {
		return nil, errInvalidBloomConfig
	}
	wordCount := int((bitCount + 63) / 64)
	return &BloomFilter[T]{
		words:     make([]uint64, wordCount),
		bitCount:  bitCount,
		hashCount: uint64(requestedHashes),
		hash:      hash,
	}, nil
}

// Add inserts value. Repeated additions are safe; the filter does not store
// exact keys or track distinct insertions.
func (filter *BloomFilter[T]) Add(value T) {
	first := filter.hash(value)
	step := bloomMix(first) % filter.bitCount
	if step == 0 {
		step = 1
	}
	index := first % filter.bitCount
	for probe := uint64(0); probe < filter.hashCount; probe++ {
		word := &filter.words[index>>6]
		mask := uint64(1) << (index & 63)
		if *word&mask == 0 {
			*word |= mask
			filter.setBitCount++
		}
		untilWrap := filter.bitCount - index
		if step >= untilWrap {
			index = step - untilWrap
		} else {
			index += step
		}
	}
}

// MayContain returns false only when value is definitely absent. A true result
// means the value may be present and should be checked against the source set.
func (filter *BloomFilter[T]) MayContain(value T) bool {
	first := filter.hash(value)
	step := bloomMix(first) % filter.bitCount
	if step == 0 {
		step = 1
	}
	index := first % filter.bitCount
	for probe := uint64(0); probe < filter.hashCount; probe++ {
		if filter.words[index>>6]&(uint64(1)<<(index&63)) == 0 {
			return false
		}
		untilWrap := filter.bitCount - index
		if step >= untilWrap {
			index = step - untilWrap
		} else {
			index += step
		}
	}
	return true
}

// Clear resets all bits but retains the filter's sizing and hash function.
func (filter *BloomFilter[T]) Clear() {
	clear(filter.words)
	filter.setBitCount = 0
}

// BitCount returns the number of addressable bits.
func (filter *BloomFilter[T]) BitCount() uint64 { return filter.bitCount }

// HashCount returns the number of bit probes per operation.
func (filter *BloomFilter[T]) HashCount() uint64 { return filter.hashCount }

// SetBitCount returns how many addressable bits are currently set.
func (filter *BloomFilter[T]) SetBitCount() uint64 { return filter.setBitCount }

// EstimatedFalsePositiveRate estimates the current rate after insertedItems
// additions using the standard independent-probe approximation.
func (filter *BloomFilter[T]) EstimatedFalsePositiveRate(insertedItems uint64) float64 {
	if filter.bitCount == 0 {
		return 0
	}
	occupied := 1 - math.Exp(-float64(filter.hashCount)*float64(insertedItems)/float64(filter.bitCount))
	return math.Pow(occupied, float64(filter.hashCount))
}

func bloomMix(hash uint64) uint64 {
	mixed := hash ^ 0x9e3779b97f4a7c15
	mixed ^= mixed >> 30
	mixed ^= mixed << 27
	mixed ^= mixed >> 31
	return mixed
}
