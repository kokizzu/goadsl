package bitmap

import "math/bits"

const (
	rankSelectWordsPerBlock  = 8
	rankSelectBlocksPerSuper = 8
)

// RankSelectBitVector is an immutable packed bit vector. Rank queries take
// constant time; select queries binary-search the block directory and scan at
// most one fixed-size block. Indices and ranks are zero-based.
type RankSelectBitVector struct {
	words      []uint64
	blockRanks []uint16
	superRanks []uint64
	length     int
	ones       int
}

// NewRankSelectBitVector packs values and builds the rank/select directory.
func NewRankSelectBitVector(values []bool) *RankSelectBitVector {
	vector := &RankSelectBitVector{
		words:  make([]uint64, (len(values)+63)/64),
		length: len(values),
	}
	for index, value := range values {
		if value {
			vector.words[index/64] |= uint64(1) << uint(index%64)
		}
	}

	blockCount := (len(vector.words) + rankSelectWordsPerBlock - 1) / rankSelectWordsPerBlock
	superCount := (blockCount + rankSelectBlocksPerSuper - 1) / rankSelectBlocksPerSuper
	vector.blockRanks = make([]uint16, blockCount+1)
	vector.superRanks = make([]uint64, superCount+1)
	total := 0
	for block := 0; block < blockCount; block++ {
		super := block / rankSelectBlocksPerSuper
		if block%rankSelectBlocksPerSuper == 0 {
			vector.superRanks[super] = uint64(total)
		}
		vector.blockRanks[block] = uint16(total - int(vector.superRanks[super]))
		firstWord := block * rankSelectWordsPerBlock
		lastWord := min(firstWord+rankSelectWordsPerBlock, len(vector.words))
		for word := firstWord; word < lastWord; word++ {
			total += bits.OnesCount64(vector.words[word])
		}
	}
	vector.superRanks[superCount] = uint64(total)
	lastSuper := blockCount / rankSelectBlocksPerSuper
	vector.blockRanks[blockCount] = uint16(total - int(vector.superRanks[lastSuper]))
	vector.ones = total
	return vector
}

// Len returns the number of bits.
func (vector *RankSelectBitVector) Len() int {
	if vector == nil {
		return 0
	}
	return vector.length
}

// Ones returns the number of set bits.
func (vector *RankSelectBitVector) Ones() int {
	if vector == nil {
		return 0
	}
	return vector.ones
}

// Access returns the bit at index and false when index is out of range.
func (vector *RankSelectBitVector) Access(index int) (bool, bool) {
	if vector == nil || index < 0 || index >= vector.length {
		return false, false
	}
	return vector.words[index/64]&(uint64(1)<<uint(index%64)) != 0, true
}

// Rank1 returns the number of set bits in [0, end). end may equal Len().
func (vector *RankSelectBitVector) Rank1(end int) (int, bool) {
	if vector == nil || end < 0 || end > vector.length {
		return 0, false
	}
	block := end / (rankSelectWordsPerBlock * 64)
	count := int(vector.superRanks[block/rankSelectBlocksPerSuper]) + int(vector.blockRanks[block])
	firstWord := block * rankSelectWordsPerBlock
	wordEnd := end / 64
	for word := firstWord; word < wordEnd; word++ {
		count += bits.OnesCount64(vector.words[word])
	}
	if remainder := end % 64; remainder > 0 {
		count += bits.OnesCount64(vector.words[wordEnd] & ((uint64(1) << uint(remainder)) - 1))
	}
	return count, true
}

// Rank0 returns the number of clear bits in [0, end). end may equal Len().
func (vector *RankSelectBitVector) Rank0(end int) (int, bool) {
	count, ok := vector.Rank1(end)
	if !ok {
		return 0, false
	}
	return end - count, true
}

// Select1 returns the position of the zero-based rank-th set bit.
func (vector *RankSelectBitVector) Select1(rank int) (int, bool) {
	return vector.selectBit(rank, true)
}

// Select0 returns the position of the zero-based rank-th clear bit.
func (vector *RankSelectBitVector) Select0(rank int) (int, bool) {
	return vector.selectBit(rank, false)
}

func (vector *RankSelectBitVector) selectBit(rank int, one bool) (int, bool) {
	if vector == nil || rank < 0 || rank >= vector.length {
		return 0, false
	}
	total := vector.ones
	if !one {
		total = vector.length - total
	}
	if rank >= total {
		return 0, false
	}
	blockCount := len(vector.blockRanks) - 1
	low, high := 0, blockCount
	for low+1 < high {
		middle := low + (high-low)/2
		if vector.blockPrefix(middle, one) <= rank {
			low = middle
		} else {
			high = middle
		}
	}
	remaining := rank - vector.blockPrefix(low, one)
	firstWord := low * rankSelectWordsPerBlock
	lastWord := min(firstWord+rankSelectWordsPerBlock, len(vector.words))
	for wordIndex := firstWord; wordIndex < lastWord; wordIndex++ {
		word := vector.words[wordIndex]
		mask := vector.validWordMask(wordIndex)
		word &= mask
		if !one {
			word = ^word & mask
		}
		count := bits.OnesCount64(word)
		if remaining >= count {
			remaining -= count
			continue
		}
		return wordIndex*64 + selectWordBit(word, remaining), true
	}
	return 0, false
}

func (vector *RankSelectBitVector) blockPrefix(block int, one bool) int {
	prefix := int(vector.superRanks[block/rankSelectBlocksPerSuper]) + int(vector.blockRanks[block])
	if one {
		return prefix
	}
	position := min(block*rankSelectWordsPerBlock*64, vector.length)
	return position - prefix
}

func (vector *RankSelectBitVector) validWordMask(wordIndex int) uint64 {
	validBits := vector.length - wordIndex*64
	if validBits >= 64 {
		return ^uint64(0)
	}
	return (uint64(1) << uint(validBits)) - 1
}

func selectWordBit(word uint64, rank int) int {
	for rank > 0 {
		word &= word - 1
		rank--
	}
	return bits.TrailingZeros64(word)
}
