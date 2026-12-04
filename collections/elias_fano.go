package collections

import (
	"errors"
	"math"
	"math/bits"
)

var (
	// ErrEliasFanoOrder reports that construction input is descending.
	ErrEliasFanoOrder = errors.New("collections: Elias-Fano values must be nondecreasing")
	// ErrEliasFanoSize reports that the packed index exceeds int addressing.
	ErrEliasFanoSize = errors.New("collections: Elias-Fano encoding exceeds addressable memory")
)

const eliasFanoSelectSampleRate = 256

// EliasFano is an immutable, succinct index over a nondecreasing sequence of
// uint64 values. Access uses a sampled select directory and skips empty upper
// words, scanning at most 256 nonempty words. LowerBound and Predecessor use
// binary search over Access.
//
// The lower values are packed at floor(log2(U/n)) bits each, where U is one
// greater than the maximum value (with a zero-bit lower part when U < n).
// The upper unary bitvector, select samples, and word-skip directory use
// O(n) additional bits.
type EliasFano struct {
	length      int
	lowerBits   uint8
	lowerWords  []uint64
	upperWords  []uint64
	selectIndex []uint64
	nextUpper   []uint64
}

// NewEliasFano copies values into an Elias–Fano encoding. Equal adjacent
// values are allowed; descending input returns ErrEliasFanoOrder.
func NewEliasFano(values []uint64) (*EliasFano, error) {
	index := &EliasFano{length: len(values)}
	if len(values) == 0 {
		return index, nil
	}

	var maximum uint64
	for i, value := range values {
		if i > 0 && value < values[i-1] {
			return nil, ErrEliasFanoOrder
		}
		maximum = value
	}

	count := uint64(len(values))
	ratio := maximum / count
	if maximum%count == count-1 {
		if ratio == math.MaxUint64 {
			index.lowerBits = 64
		} else {
			ratio++
		}
	}
	if index.lowerBits != 64 && ratio != 0 {
		index.lowerBits = uint8(bits.Len64(ratio) - 1)
	}

	maxInt := int(^uint(0) >> 1)
	lowerWidth := int(index.lowerBits)
	if lowerWidth > 0 && len(values) > maxInt/lowerWidth {
		return nil, ErrEliasFanoSize
	}
	lowerBitCount := len(values) * lowerWidth
	lowerWordCount := lowerBitCount / 64
	if lowerBitCount%64 != 0 {
		lowerWordCount++
	}
	upperBitCount := (maximum >> index.lowerBits) + count
	if upperBitCount > uint64(maxInt) {
		return nil, ErrEliasFanoSize
	}
	upperWordCount := int(upperBitCount) / 64
	if upperBitCount%64 != 0 {
		upperWordCount++
	}
	sampleCount := len(values) / eliasFanoSelectSampleRate
	if len(values)%eliasFanoSelectSampleRate != 0 {
		sampleCount++
	}

	index.lowerWords = make([]uint64, lowerWordCount)
	index.upperWords = make([]uint64, upperWordCount)
	index.selectIndex = make([]uint64, sampleCount)
	for i, value := range values {
		if lowerWidth == 64 {
			index.lowerWords[i] = value
		} else if lowerWidth > 0 {
			lower := value & (uint64(1)<<index.lowerBits - 1)
			bitPosition := i * lowerWidth
			wordIndex, shift := bitPosition/64, uint(bitPosition%64)
			index.lowerWords[wordIndex] |= lower << shift
			if shift+uint(lowerWidth) > 64 {
				index.lowerWords[wordIndex+1] |= lower >> (64 - shift)
			}
		}

		upperPosition := (value >> index.lowerBits) + uint64(i)
		index.upperWords[upperPosition>>6] |= uint64(1) << uint(upperPosition&63)
		if i%eliasFanoSelectSampleRate == 0 {
			index.selectIndex[i/eliasFanoSelectSampleRate] = upperPosition
		}
	}
	index.nextUpper = make([]uint64, upperWordCount+1)
	nextWord := uint64(upperWordCount)
	for wordIndex := upperWordCount - 1; wordIndex >= 0; wordIndex-- {
		if index.upperWords[wordIndex] != 0 {
			nextWord = uint64(wordIndex)
		}
		index.nextUpper[wordIndex] = nextWord
	}
	index.nextUpper[upperWordCount] = uint64(upperWordCount)
	return index, nil
}

// Len returns the number of indexed values.
func (index *EliasFano) Len() int {
	if index == nil {
		return 0
	}
	return index.length
}

// At returns the value at position i.
func (index *EliasFano) At(i int) (uint64, bool) {
	if index == nil || i < 0 || i >= index.length {
		return 0, false
	}
	upperPosition, ok := index.selectUpper(i)
	if !ok {
		return 0, false
	}
	upper := upperPosition - uint64(i)
	lower := index.lowerAt(i)
	if index.lowerBits == 64 {
		return lower, true
	}
	return (upper << index.lowerBits) | lower, true
}

// LowerBound returns the first index whose value is at least value, or Len()
// if every indexed value is smaller.
func (index *EliasFano) LowerBound(value uint64) int {
	if index == nil {
		return 0
	}
	low, high := 0, index.length
	for low < high {
		middle := low + (high-low)/2
		current, _ := index.At(middle)
		if current < value {
			low = middle + 1
		} else {
			high = middle
		}
	}
	return low
}

// Predecessor returns the index and value of the last entry no greater than
// value. It returns ok=false when the sequence contains no such entry.
func (index *EliasFano) Predecessor(value uint64) (position int, predecessor uint64, ok bool) {
	if index == nil || index.length == 0 {
		return 0, 0, false
	}
	low, high := 0, index.length
	for low < high {
		middle := low + (high-low)/2
		current, _ := index.At(middle)
		if current <= value {
			low = middle + 1
		} else {
			high = middle
		}
	}
	if low == 0 {
		return 0, 0, false
	}
	position = low - 1
	predecessor, ok = index.At(position)
	return position, predecessor, ok
}

// EncodedBytes reports the bytes occupied by the packed values, unary
// bitvector, sampled select directory, and word-skip directory. It excludes
// the Go struct header.
func (index *EliasFano) EncodedBytes() int {
	if index == nil {
		return 0
	}
	return 8 * (len(index.lowerWords) + len(index.upperWords) + len(index.selectIndex) + len(index.nextUpper))
}

func (index *EliasFano) lowerAt(i int) uint64 {
	if index.lowerBits == 0 {
		return 0
	}
	if index.lowerBits == 64 {
		return index.lowerWords[i]
	}
	width := int(index.lowerBits)
	bitPosition := i * width
	wordIndex, shift := bitPosition/64, uint(bitPosition%64)
	value := index.lowerWords[wordIndex] >> shift
	if shift+uint(width) > 64 {
		value |= index.lowerWords[wordIndex+1] << (64 - shift)
	}
	return value & (uint64(1)<<index.lowerBits - 1)
}

func (index *EliasFano) selectUpper(i int) (uint64, bool) {
	sampleNumber := i / eliasFanoSelectSampleRate
	remaining := i - sampleNumber*eliasFanoSelectSampleRate
	position := index.selectIndex[sampleNumber]
	wordIndex := int(position >> 6)
	word := index.upperWords[wordIndex] & (^uint64(0) << uint(position&63))
	for wordIndex < len(index.upperWords) {
		count := bits.OnesCount64(word)
		if remaining < count {
			for remaining > 0 {
				word &= word - 1
				remaining--
			}
			return uint64(wordIndex*64 + bits.TrailingZeros64(word)), true
		}
		remaining -= count
		nextWord := int(index.nextUpper[wordIndex+1])
		if nextWord >= len(index.upperWords) {
			return 0, false
		}
		wordIndex = nextWord
		word = index.upperWords[wordIndex]
	}
	return 0, false
}
