package collections

import (
	"errors"
	"math/bits"
	"sort"
)

var ErrWaveletMatrixOrder = errors.New("collections: wavelet matrix ordering function is required")

type waveletMatrixLevel struct {
	words     []uint64
	rankOnes  []int
	zeroCount int
}

// WaveletMatrix is an immutable sequence index for access, range quantiles,
// and range counts. less must define a strict weak ordering. Construction
// takes O(n log n + n log σ) time; queries take O(log σ), where σ is the
// number of distinct values.
type WaveletMatrix[T any] struct {
	values   []T
	alphabet []T
	levels   []waveletMatrixLevel
	less     func(T, T) bool
}

// NewWaveletMatrix copies values and builds a static wavelet matrix. Values
// considered equivalent by less share one alphabet entry. Bit vectors use
// packed 64-bit words with per-word rank directories.
func NewWaveletMatrix[T any](values []T, less func(T, T) bool) (*WaveletMatrix[T], error) {
	if less == nil {
		return nil, ErrWaveletMatrixOrder
	}
	data := append([]T(nil), values...)
	alphabet := append([]T(nil), data...)
	sort.Slice(alphabet, func(i, j int) bool { return less(alphabet[i], alphabet[j]) })
	unique := alphabet[:0]
	for _, value := range alphabet {
		if len(unique) == 0 || less(unique[len(unique)-1], value) {
			unique = append(unique, value)
		}
	}
	alphabet = unique

	levelCount := 0
	if len(alphabet) > 1 {
		levelCount = bits.Len(uint(len(alphabet) - 1))
	}
	wordCount := len(data) / 64
	if len(data)%64 != 0 {
		wordCount++
	}
	levels := make([]waveletMatrixLevel, levelCount)
	ranks := make([]uint64, len(data))
	for index, value := range data {
		ranks[index] = uint64(sort.Search(len(alphabet), func(i int) bool {
			return !less(alphabet[i], value)
		}))
	}
	next := make([]uint64, len(data))
	for levelIndex := range levels {
		shift := uint(levelCount - 1 - levelIndex)
		level := waveletMatrixLevel{
			words:    make([]uint64, wordCount),
			rankOnes: make([]int, wordCount+1),
		}
		for index, rank := range ranks {
			if rank&(uint64(1)<<shift) != 0 {
				level.words[index>>6] |= uint64(1) << uint(index&63)
				level.zeroCount++
			}
		}
		level.zeroCount = len(data) - level.zeroCount
		zeroIndex, oneIndex := 0, level.zeroCount
		for _, rank := range ranks {
			if rank&(uint64(1)<<shift) == 0 {
				next[zeroIndex] = rank
				zeroIndex++
			} else {
				next[oneIndex] = rank
				oneIndex++
			}
		}
		for wordIndex, word := range level.words {
			level.rankOnes[wordIndex+1] = level.rankOnes[wordIndex] + bits.OnesCount64(word)
		}
		levels[levelIndex] = level
		ranks, next = next, ranks
	}
	return &WaveletMatrix[T]{values: data, alphabet: alphabet, levels: levels, less: less}, nil
}

// Len returns the number of indexed values.
func (matrix *WaveletMatrix[T]) Len() int {
	if matrix == nil {
		return 0
	}
	return len(matrix.values)
}

// Access returns the value at index.
func (matrix *WaveletMatrix[T]) Access(index int) (T, bool) {
	var zero T
	if matrix == nil || index < 0 || index >= len(matrix.values) {
		return zero, false
	}
	return matrix.values[index], true
}

// KthSmallest returns the zero-based kth smallest value in [start, end).
func (matrix *WaveletMatrix[T]) KthSmallest(start, end, k int) (T, bool) {
	var zero T
	if matrix == nil || start < 0 || start > end || end > len(matrix.values) || k < 0 || k >= end-start {
		return zero, false
	}
	left, right := start, end
	var rank uint64
	for levelIndex, level := range matrix.levels {
		onesLeft := matrix.rank1(levelIndex, left)
		onesRight := matrix.rank1(levelIndex, right)
		zerosLeft, zerosRight := left-onesLeft, right-onesRight
		zeroCount := zerosRight - zerosLeft
		if k < zeroCount {
			left, right = zerosLeft, zerosRight
		} else {
			k -= zeroCount
			rank |= uint64(1) << uint(len(matrix.levels)-1-levelIndex)
			left, right = level.zeroCount+onesLeft, level.zeroCount+onesRight
		}
	}
	if rank >= uint64(len(matrix.alphabet)) {
		return zero, false
	}
	return matrix.alphabet[int(rank)], true
}

// CountLess returns the number of values less than value in [start, end).
func (matrix *WaveletMatrix[T]) CountLess(start, end int, value T) (int, bool) {
	if matrix == nil || start < 0 || start > end || end > len(matrix.values) {
		return 0, false
	}
	rank := sort.Search(len(matrix.alphabet), func(index int) bool {
		return !matrix.less(matrix.alphabet[index], value)
	})
	return matrix.countLessRank(start, end, uint64(rank)), true
}

// RangeCount returns the number of values in [start, end) whose values are
// in the half-open ordered interval [lower, upper).
func (matrix *WaveletMatrix[T]) RangeCount(start, end int, lower, upper T) (int, bool) {
	if matrix == nil || start < 0 || start > end || end > len(matrix.values) || matrix.less(upper, lower) {
		return 0, false
	}
	lowRank := sort.Search(len(matrix.alphabet), func(index int) bool {
		return !matrix.less(matrix.alphabet[index], lower)
	})
	upperRank := sort.Search(len(matrix.alphabet), func(index int) bool {
		return !matrix.less(matrix.alphabet[index], upper)
	})
	return matrix.countLessRank(start, end, uint64(upperRank)) - matrix.countLessRank(start, end, uint64(lowRank)), true
}

func (matrix *WaveletMatrix[T]) rank1(levelIndex, end int) int {
	level := matrix.levels[levelIndex]
	wordIndex, bitOffset := end>>6, uint(end&63)
	count := level.rankOnes[wordIndex]
	if bitOffset != 0 {
		count += bits.OnesCount64(level.words[wordIndex] & ((uint64(1) << bitOffset) - 1))
	}
	return count
}

func (matrix *WaveletMatrix[T]) countLessRank(start, end int, rank uint64) int {
	if rank == 0 || start == end {
		return 0
	}
	if rank >= uint64(len(matrix.alphabet)) {
		return end - start
	}
	left, right, count := start, end, 0
	for levelIndex, level := range matrix.levels {
		onesLeft := matrix.rank1(levelIndex, left)
		onesRight := matrix.rank1(levelIndex, right)
		zerosLeft, zerosRight := left-onesLeft, right-onesRight
		if rank&(uint64(1)<<uint(len(matrix.levels)-1-levelIndex)) != 0 {
			count += zerosRight - zerosLeft
			left, right = level.zeroCount+onesLeft, level.zeroCount+onesRight
		} else {
			left, right = zerosLeft, zerosRight
		}
	}
	return count
}
