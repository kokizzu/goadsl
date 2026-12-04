package collections

import (
	"errors"
	"math/bits"
)

var (
	ErrFischerHeunRMQLess = errors.New("collections: Fischer-Heun RMQ requires a comparator")
	ErrFischerHeunRMQSize = errors.New("collections: Fischer-Heun RMQ index is too large")
)

type fischerHeunBlockType struct {
	length    int
	signature uint64
}

// FischerHeunRMQ is an immutable range-minimum index. It copies its input,
// returns the leftmost minimum's index for a non-empty half-open range, and
// uses O(n) preprocessing and space with O(1) queries.
type FischerHeunRMQ[T any] struct {
	values        []T
	less          func(T, T) bool
	blockSize     int
	blockTableIDs []int
	microTables   [][]uint8
	macroLevels   [][]int
}

// NewFischerHeunRMQ copies values and builds a Fischer-Heun range-minimum
// index. less must define a strict total order. Equal values resolve to the
// leftmost index.
func NewFischerHeunRMQ[T any](values []T, less func(T, T) bool) (*FischerHeunRMQ[T], error) {
	if less == nil {
		return nil, ErrFischerHeunRMQLess
	}
	data := append([]T(nil), values...)
	index := &FischerHeunRMQ[T]{values: data, less: less}
	if len(data) == 0 {
		return index, nil
	}

	blockSize := bits.Len(uint(len(data))) / 4
	if blockSize < 1 {
		blockSize = 1
	}
	index.blockSize = blockSize
	blockCount := len(data) / blockSize
	if len(data)%blockSize != 0 {
		blockCount++
	}
	index.blockTableIDs = make([]int, blockCount)
	blockMinima := make([]int, blockCount)
	blockTypes := make(map[fischerHeunBlockType]int)
	index.microTables = make([][]uint8, 0)
	leftChild := make([]int, blockSize)
	rightChild := make([]int, blockSize)
	stack := make([]int, 0, blockSize)
	pending := make([]int, 0, blockSize*2+1)

	for block := 0; block < blockCount; block++ {
		start := block * blockSize
		length := blockSize
		if remaining := len(data) - start; remaining < length {
			length = remaining
		}
		signature := fischerHeunCartesianSignature(data, start, length, less, leftChild, rightChild, stack, pending)
		blockType := fischerHeunBlockType{length: length, signature: signature}
		tableID, exists := blockTypes[blockType]
		if !exists {
			table := make([]uint8, length*length)
			for left := 0; left < length; left++ {
				minimum := left
				for right := left; right < length; right++ {
					if less(data[start+right], data[start+minimum]) {
						minimum = right
					}
					table[left*length+right] = uint8(minimum)
				}
			}
			tableID = len(index.microTables)
			blockTypes[blockType] = tableID
			index.microTables = append(index.microTables, table)
		}
		index.blockTableIDs[block] = tableID
		blockLength := length
		minimumOffset := int(index.microTables[tableID][blockLength-1])
		blockMinima[block] = start + minimumOffset
	}

	maxInt := int(^uint(0) >> 1)
	macroCellCount := blockCount
	levelCount := 1
	span := 1
	for span <= blockCount/2 {
		if span > maxInt/2 {
			return nil, ErrFischerHeunRMQSize
		}
		span *= 2
		levelCount++
		levelLength := blockCount - span + 1
		if macroCellCount > maxInt-levelLength {
			return nil, ErrFischerHeunRMQSize
		}
		macroCellCount += levelLength
	}

	index.macroLevels = make([][]int, levelCount)
	index.macroLevels[0] = blockMinima
	for level := 1; level < levelCount; level++ {
		half := 1 << (level - 1)
		levelSpan := half * 2
		length := blockCount - levelSpan + 1
		current := make([]int, length)
		previous := index.macroLevels[level-1]
		for start := range current {
			current[start] = fischerHeunBetter(data, less, previous[start], previous[start+half])
		}
		index.macroLevels[level] = current
	}
	return index, nil
}

// Len returns the number of indexed values.
func (index *FischerHeunRMQ[T]) Len() int {
	if index == nil {
		return 0
	}
	return len(index.values)
}

// MinIndex returns the leftmost index of a minimum value in [start, end).
// It returns false for an empty or invalid range, or for a nil index.
func (index *FischerHeunRMQ[T]) MinIndex(start, end int) (int, bool) {
	if index == nil || index.less == nil || start < 0 || start >= end || end > len(index.values) {
		return 0, false
	}
	leftBlock := start / index.blockSize
	rightBlock := (end - 1) / index.blockSize
	if leftBlock == rightBlock {
		return index.microMinimum(leftBlock, start%index.blockSize, (end-1)%index.blockSize), true
	}

	leftLength := index.blockLength(leftBlock)
	best := index.microMinimum(leftBlock, start%index.blockSize, leftLength-1)
	right := index.microMinimum(rightBlock, 0, (end-1)%index.blockSize)
	best = fischerHeunBetter(index.values, index.less, best, right)
	if leftBlock+1 < rightBlock {
		middle := index.macroMinimum(leftBlock+1, rightBlock-1)
		best = fischerHeunBetter(index.values, index.less, best, middle)
	}
	return best, true
}

func (index *FischerHeunRMQ[T]) blockLength(block int) int {
	length := index.blockSize
	if remaining := len(index.values) - block*index.blockSize; remaining < length {
		length = remaining
	}
	return length
}

func (index *FischerHeunRMQ[T]) microMinimum(block, left, right int) int {
	length := index.blockLength(block)
	table := index.microTables[index.blockTableIDs[block]]
	offset := int(table[left*length+right])
	return block*index.blockSize + offset
}

func (index *FischerHeunRMQ[T]) macroMinimum(firstBlock, lastBlock int) int {
	span := lastBlock - firstBlock + 1
	level := bits.Len(uint(span)) - 1
	width := 1 << level
	left := index.macroLevels[level][firstBlock]
	right := index.macroLevels[level][lastBlock-width+1]
	return fischerHeunBetter(index.values, index.less, left, right)
}

func fischerHeunBetter[T any](values []T, less func(T, T) bool, left, right int) int {
	if less(values[right], values[left]) {
		return right
	}
	if !less(values[left], values[right]) && right < left {
		return right
	}
	return left
}

func fischerHeunCartesianSignature[T any](values []T, start, length int, less func(T, T) bool, leftChild, rightChild, stack, pending []int) uint64 {
	for index := 0; index < length; index++ {
		leftChild[index] = -1
		rightChild[index] = -1
	}
	stack = stack[:0]
	for index := 0; index < length; index++ {
		last := -1
		for len(stack) > 0 && less(values[start+index], values[start+stack[len(stack)-1]]) {
			last = stack[len(stack)-1]
			stack = stack[:len(stack)-1]
		}
		if len(stack) > 0 {
			rightChild[stack[len(stack)-1]] = index
		}
		if last >= 0 {
			leftChild[index] = last
		}
		stack = append(stack, index)
	}

	pending = pending[:0]
	pending = append(pending, stack[0])
	var signature uint64
	for len(pending) > 0 {
		last := len(pending) - 1
		node := pending[last]
		pending = pending[:last]
		signature <<= 1
		if node < 0 {
			continue
		}
		signature |= 1
		pending = append(pending, rightChild[node], leftChild[node])
	}
	return signature
}
