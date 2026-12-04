package stringindex

import (
	"errors"
	"math"

	"github.com/kokizzu/goadsl/bitmap"
	"github.com/kokizzu/goadsl/collections"
)

var (
	// ErrFMIndexSampleRate reports a non-positive suffix-array sample rate.
	ErrFMIndexSampleRate = errors.New("stringindex: FM-index sample rate must be positive")
	// ErrFMIndexTextTooLarge reports text that cannot be represented by the
	// temporary encoded suffix-array input used during construction.
	ErrFMIndexTextTooLarge = errors.New("stringindex: text is too large to encode for FM-index construction")
)

const fmIndexAlphabetSize = 257

// FMIndex is an immutable byte-oriented self-index. It stores a Burrows-Wheeler
// transform, a wavelet matrix for symbol ranks, and sampled suffix positions;
// it does not retain the original text. Locate results are in suffix-array
// order. The sample rate trades index space for locate work.
type FMIndex struct {
	textLength     int
	bwt            *collections.WaveletMatrix[uint16]
	cumulative     [fmIndexAlphabetSize]int
	sampledRows    *bitmap.RankSelectBitVector
	sampledOffsets []int
}

// NewFMIndex builds an immutable FM-index for text. sampleRate must be
// positive; every sampleRate-th suffix position is retained. Construction
// takes O(n log n) time. Count takes O(m log σ) time, and Locate takes
// O(m log σ + occ·sampleRate·log σ) time, where m is pattern length, σ≤257,
// and occ is the number of matches.
func NewFMIndex(text []byte, sampleRate int) (*FMIndex, error) {
	if sampleRate <= 0 {
		return nil, ErrFMIndexSampleRate
	}
	if len(text) > (math.MaxInt-1)/2 {
		return nil, ErrFMIndexTextTooLarge
	}

	// Encode each byte as (1, byte) and append a unique 0 sentinel. The
	// existing byte suffix-array builder then orders only even offsets as
	// suffixes of the 257-symbol sequence (sentinel=0, bytes=1..256).
	encoded := make([]byte, 2*len(text)+1)
	for offset, value := range text {
		encoded[2*offset] = 1
		encoded[2*offset+1] = value
	}
	suffixes := NewSuffixArray(encoded).suffixes
	length := len(text) + 1
	bwt := make([]uint16, length)
	sampledRows := make([]bool, length)
	sampledOffsets := make([]int, 0, len(text)/sampleRate+1)
	row := 0
	for _, encodedOffset := range suffixes {
		if encodedOffset&1 != 0 {
			continue
		}
		textOffset := encodedOffset / 2
		if textOffset > len(text) {
			continue
		}
		if textOffset > 0 {
			bwt[row] = uint16(text[textOffset-1]) + 1
		}
		if textOffset%sampleRate == 0 {
			sampledRows[row] = true
			sampledOffsets = append(sampledOffsets, textOffset)
		}
		row++
	}
	if row != length {
		return nil, errors.New("stringindex: failed to construct FM-index suffix order")
	}

	var frequencies [fmIndexAlphabetSize]int
	for _, symbol := range bwt {
		frequencies[symbol]++
	}
	index := &FMIndex{
		textLength:     len(text),
		sampledRows:    bitmap.NewRankSelectBitVector(sampledRows),
		sampledOffsets: sampledOffsets,
	}
	running := 0
	for symbol, frequency := range frequencies {
		index.cumulative[symbol] = running
		running += frequency
	}
	wavelet, err := collections.NewWaveletMatrix(bwt, func(left, right uint16) bool { return left < right })
	if err != nil {
		return nil, err
	}
	index.bwt = wavelet
	return index, nil
}

// Len returns the number of bytes in the indexed text.
func (index *FMIndex) Len() int {
	if index == nil {
		return 0
	}
	return index.textLength
}

// Count returns the number of byte-wise occurrences of pattern. The empty
// pattern matches all text boundaries, so Count(nil) is Len()+1.
func (index *FMIndex) Count(pattern []byte) int {
	start, end := index.interval(pattern)
	return end - start
}

// Locate returns matching byte offsets in suffix-array order. The empty
// pattern returns every boundary, including the position after the final byte.
func (index *FMIndex) Locate(pattern []byte) []int {
	start, end := index.interval(pattern)
	if end <= start {
		return nil
	}
	locations := make([]int, 0, end-start)
	for row := start; row < end; row++ {
		position, ok := index.locateRow(row)
		if ok && (len(pattern) == 0 || position < index.textLength) {
			locations = append(locations, position)
		}
	}
	return locations
}

func (index *FMIndex) interval(pattern []byte) (int, int) {
	if index == nil || index.bwt == nil {
		return 0, 0
	}
	start, end := 0, index.textLength+1
	for position := len(pattern) - 1; position >= 0; position-- {
		symbol := uint16(pattern[position]) + 1
		start = index.cumulative[symbol] + index.occurrences(symbol, start)
		end = index.cumulative[symbol] + index.occurrences(symbol, end)
		if start >= end {
			return start, start
		}
	}
	return start, end
}

func (index *FMIndex) occurrences(symbol uint16, end int) int {
	upper, _ := index.bwt.CountLess(0, end, symbol+1)
	lower, _ := index.bwt.CountLess(0, end, symbol)
	return upper - lower
}

func (index *FMIndex) locateRow(row int) (int, bool) {
	steps := 0
	for {
		if sampled, ok := index.sampledRows.Access(row); ok && sampled {
			rank, _ := index.sampledRows.Rank1(row + 1)
			return (index.sampledOffsets[rank-1] + steps) % (index.textLength + 1), true
		}
		symbol, ok := index.bwt.Access(row)
		if !ok {
			return 0, false
		}
		row = index.cumulative[symbol] + index.occurrences(symbol, row)
		steps++
		if steps > index.textLength+1 {
			return 0, false
		}
	}
}
