package bitmap

import (
	"errors"
	"math"
)

const xorFilterMaxAttempts = 128

var (
	errInvalidXorFilterConfig = errors.New("target false-positive rate and hash function must be valid")
	errXorFilterBuildFailed   = errors.New("xor filter construction failed after bounded seed retries")
)

type xorFilterPeel struct {
	hash  uint64
	index int
}

// XorFilter is an immutable generic approximate-membership filter. It uses a
// three-partite peel-and-assign construction and stores one fingerprint table
// plus its deterministic seed. False positives are possible; successful
// construction guarantees that every distinct input hash is reported present.
//
// Keys with identical 64-bit hashes are treated as the same filter key. The
// supplied hash must be stable and well distributed.
type XorFilter[T any] struct {
	fingerprints     []uint64
	blockLength      int
	fingerprintCount int
	fingerprintBits  uint8
	seed             uint64
	length           int
	hash             func(T) uint64
}

// NewXorFilter builds an immutable filter for keys with the requested target
// false-positive rate. The fingerprint table has about 1.23 slots per unique
// input hash, with three equally sized blocks. Construction retries up to 128
// deterministic seeds if the hypergraph cannot be peeled.
func NewXorFilter[T any](keys []T, targetRate float64, hash func(T) uint64) (*XorFilter[T], error) {
	if !(targetRate > 0 && targetRate < 1) || hash == nil {
		return nil, errInvalidXorFilterConfig
	}
	fingerprintBits := math.Ceil(-math.Log2(targetRate))
	if fingerprintBits < 1 {
		fingerprintBits = 1
	}
	if fingerprintBits > 16 {
		return nil, errInvalidXorFilterConfig
	}
	if uint64(len(keys)) > math.MaxUint32 {
		return nil, errInvalidXorFilterConfig
	}
	uniqueHashes := make([]uint64, 0, len(keys))
	seen := make(map[uint64]struct{}, len(keys))
	for _, key := range keys {
		value := hash(key)
		if _, exists := seen[value]; exists {
			continue
		}
		seen[value] = struct{}{}
		uniqueHashes = append(uniqueHashes, value)
	}
	filter := &XorFilter[T]{
		fingerprintBits: uint8(fingerprintBits),
		length:          len(uniqueHashes),
		hash:            hash,
	}
	if len(uniqueHashes) == 0 {
		return filter, nil
	}
	maxInt := int(^uint(0) >> 1)
	totalFloat := math.Ceil(1.23*float64(len(uniqueHashes)) + 32)
	if math.IsInf(totalFloat, 0) || math.IsNaN(totalFloat) || totalFloat >= float64(maxInt) {
		return nil, errInvalidXorFilterConfig
	}
	blockLength := int(math.Ceil(totalFloat / 3))
	if blockLength < 1 || blockLength > maxInt/3 {
		return nil, errInvalidXorFilterConfig
	}
	fingerprintCount := blockLength * 3
	if fingerprintCount > (maxInt-63)/int(fingerprintBits) {
		return nil, errInvalidXorFilterConfig
	}
	filter.blockLength = blockLength
	filter.fingerprintCount = fingerprintCount
	for attempt := 0; attempt < xorFilterMaxAttempts; attempt++ {
		seed := xorFilterSeed(attempt)
		fingerprints, ok := xorFilterTryBuild(uniqueHashes, blockLength, uint8(fingerprintBits), seed)
		if ok {
			filter.seed = seed
			filter.fingerprints = fingerprints
			return filter, nil
		}
	}
	return nil, errXorFilterBuildFailed
}

// Len returns the number of unique 64-bit input hashes represented by the filter.
func (filter *XorFilter[T]) Len() int { return filter.length }

// TableSize returns the number of stored fingerprints.
func (filter *XorFilter[T]) TableSize() int { return filter.fingerprintCount }

// StorageBytes returns the size of the packed fingerprint table in bytes.
func (filter *XorFilter[T]) StorageBytes() int { return len(filter.fingerprints) * 8 }

// FingerprintBits returns the number of bits used by each fingerprint.
func (filter *XorFilter[T]) FingerprintBits() uint8 { return filter.fingerprintBits }

// MaximumFalsePositiveRate returns the fingerprint collision bound 2^-bits,
// assuming the caller's hash is uniform.
func (filter *XorFilter[T]) MaximumFalsePositiveRate() float64 {
	if filter.fingerprintBits == 0 {
		return 0
	}
	return math.Ldexp(1, -int(filter.fingerprintBits))
}

// MayContain returns false only when value is definitely absent. A true
// result may be a false positive.
func (filter *XorFilter[T]) MayContain(value T) bool {
	if filter.length == 0 || filter.hash == nil {
		return false
	}
	hash := filter.hash(value)
	index0 := xorFilterPosition(hash, filter.seed, filter.blockLength, 0)
	index1 := xorFilterPosition(hash, filter.seed, filter.blockLength, 1)
	index2 := xorFilterPosition(hash, filter.seed, filter.blockLength, 2)
	fingerprint := xorFilterFingerprint(hash, filter.seed, filter.fingerprintBits)
	return xorFilterGet(filter.fingerprints, index0, filter.fingerprintBits)^xorFilterGet(filter.fingerprints, index1, filter.fingerprintBits)^xorFilterGet(filter.fingerprints, index2, filter.fingerprintBits) == fingerprint
}

func xorFilterTryBuild(hashes []uint64, blockLength int, fingerprintBits uint8, seed uint64) ([]uint64, bool) {
	tableSize := blockLength * 3
	counts := make([]uint32, tableSize)
	xors := make([]uint64, tableSize)
	queue := make([]int, 0, tableSize)
	stack := make([]xorFilterPeel, 0, len(hashes))
	for _, hash := range hashes {
		for partition := 0; partition < 3; partition++ {
			index := xorFilterPosition(hash, seed, blockLength, partition)
			counts[index]++
			xors[index] ^= hash
		}
	}
	for index, count := range counts {
		if count == 1 {
			queue = append(queue, index)
		}
	}
	for next := 0; next < len(queue); next++ {
		index := queue[next]
		if counts[index] != 1 {
			continue
		}
		hash := xors[index]
		stack = append(stack, xorFilterPeel{hash: hash, index: index})
		for partition := 0; partition < 3; partition++ {
			position := xorFilterPosition(hash, seed, blockLength, partition)
			counts[position]--
			xors[position] ^= hash
			if counts[position] == 1 {
				queue = append(queue, position)
			}
		}
	}
	if len(stack) != len(hashes) {
		return nil, false
	}
	words := make([]uint64, (tableSize*int(fingerprintBits)+63)/64)
	for index := len(stack) - 1; index >= 0; index-- {
		entry := stack[index]
		value := xorFilterFingerprint(entry.hash, seed, fingerprintBits)
		for partition := 0; partition < 3; partition++ {
			position := xorFilterPosition(entry.hash, seed, blockLength, partition)
			if position != entry.index {
				value ^= xorFilterGet(words, position, fingerprintBits)
			}
		}
		xorFilterSet(words, entry.index, fingerprintBits, value)
	}
	for _, hash := range hashes {
		index0 := xorFilterPosition(hash, seed, blockLength, 0)
		index1 := xorFilterPosition(hash, seed, blockLength, 1)
		index2 := xorFilterPosition(hash, seed, blockLength, 2)
		want := xorFilterFingerprint(hash, seed, fingerprintBits)
		if xorFilterGet(words, index0, fingerprintBits)^xorFilterGet(words, index1, fingerprintBits)^xorFilterGet(words, index2, fingerprintBits) != want {
			return nil, false
		}
	}
	return words, true
}

func xorFilterGet(words []uint64, index int, bits uint8) uint16 {
	bitOffset := index * int(bits)
	wordIndex := bitOffset / 64
	shift := uint(bitOffset % 64)
	value := words[wordIndex] >> shift
	if shift+uint(bits) > 64 {
		value |= words[wordIndex+1] << (64 - shift)
	}
	return uint16(value & ((uint64(1) << bits) - 1))
}

func xorFilterSet(words []uint64, index int, bits uint8, fingerprint uint16) {
	bitOffset := index * int(bits)
	wordIndex := bitOffset / 64
	shift := uint(bitOffset % 64)
	value := uint64(fingerprint) & ((uint64(1) << bits) - 1)
	words[wordIndex] |= value << shift
	if shift+uint(bits) > 64 {
		words[wordIndex+1] |= value >> (64 - shift)
	}
}

func xorFilterPosition(hash, seed uint64, blockLength, partition int) int {
	var salt uint64
	switch partition {
	case 0:
		salt = 0x243f6a8885a308d3
	case 1:
		salt = 0x13198a2e03707344
	default:
		salt = 0xa4093822299f31d0
	}
	return partition*blockLength + int(xorFilterMix(hash^seed^salt)%uint64(blockLength))
}

func xorFilterFingerprint(hash, seed uint64, bits uint8) uint16 {
	mask := (uint64(1) << bits) - 1
	return uint16(xorFilterMix(hash^seed^0x082efa98ec4e6c89) & mask)
}

func xorFilterSeed(attempt int) uint64 {
	return xorFilterMix(uint64(attempt) + 0x9e3779b97f4a7c15)
}

func xorFilterMix(value uint64) uint64 {
	value ^= value >> 30
	value *= 0xbf58476d1ce4e5b9
	value ^= value >> 27
	value *= 0x94d049bb133111eb
	return value ^ (value >> 31)
}
