// Package bitmap contains compressed integer-set implementations.
package bitmap

import (
	"math/bits"
	"sort"
)

const roaringArrayLimit = 4096
const roaringWordsPerContainer = 1 << 10

// RoaringBitmap stores a set of uint32 values in sorted 16-bit-key containers.
// Sparse containers keep sorted uint16 arrays; containers above 4096 values
// switch to a 1024-word bitmap. The implementation follows the original
// array/bitmap Roaring design and does not include run containers.
type RoaringBitmap struct {
	containers []roaringContainer
	cardinality uint64
}

type roaringContainer struct {
	key          uint16
	cardinality  int
	array        []uint16
	bitmap       []uint64
}

func (container *roaringContainer) contains(value uint16) bool {
	if container.bitmap != nil {
		return container.bitmap[int(value)>>6]&(uint64(1)<<(value&63)) != 0
	}
	index := sort.Search(len(container.array), func(i int) bool { return container.array[i] >= value })
	return index < len(container.array) && container.array[index] == value
}

func (container *roaringContainer) add(value uint16) bool {
	if container.bitmap != nil {
		word := &container.bitmap[int(value)>>6]
		mask := uint64(1) << (value & 63)
		if *word&mask != 0 {
			return false
		}
		*word |= mask
		container.cardinality++
		return true
	}
	index := sort.Search(len(container.array), func(i int) bool { return container.array[i] >= value })
	if index < len(container.array) && container.array[index] == value {
		return false
	}
	container.array = append(container.array, 0)
	copy(container.array[index+1:], container.array[index:])
	container.array[index] = value
	container.cardinality++
	if container.cardinality > roaringArrayLimit {
		container.promote()
	}
	return true
}

func (container *roaringContainer) remove(value uint16) bool {
	if container.bitmap != nil {
		word := &container.bitmap[int(value)>>6]
		mask := uint64(1) << (value & 63)
		if *word&mask == 0 {
			return false
		}
		*word &^= mask
		container.cardinality--
		if container.cardinality <= roaringArrayLimit {
			container.demote()
		}
		return true
	}
	index := sort.Search(len(container.array), func(i int) bool { return container.array[i] >= value })
	if index == len(container.array) || container.array[index] != value {
		return false
	}
	copy(container.array[index:], container.array[index+1:])
	container.array = container.array[:len(container.array)-1]
	container.cardinality--
	return true
}

func (container *roaringContainer) promote() {
	if container.bitmap != nil {
		return
	}
	container.bitmap = make([]uint64, roaringWordsPerContainer)
	for _, value := range container.array {
		container.bitmap[int(value)>>6] |= uint64(1) << (value & 63)
	}
	container.array = nil
}

func (container *roaringContainer) demote() {
	values := make([]uint16, 0, container.cardinality)
	for wordIndex, word := range container.bitmap {
		for word != 0 {
			bit := bits.TrailingZeros64(word)
			values = append(values, uint16(wordIndex*64+bit))
			word &= word - 1
		}
	}
	container.bitmap = nil
	container.array = values
}

// Add inserts value and reports whether the set changed.
func (bitmap *RoaringBitmap) Add(value uint32) bool {
	key, low := uint16(value>>16), uint16(value)
	index := bitmap.containerIndex(key)
	if index < len(bitmap.containers) && bitmap.containers[index].key == key {
		if !bitmap.containers[index].add(low) {
			return false
		}
		bitmap.cardinality++
		return true
	}
	container := roaringContainer{key: key}
	container.add(low)
	bitmap.containers = append(bitmap.containers, roaringContainer{})
	copy(bitmap.containers[index+1:], bitmap.containers[index:])
	bitmap.containers[index] = container
	bitmap.cardinality++
	return true
}

// Remove deletes value and reports whether it was present.
func (bitmap *RoaringBitmap) Remove(value uint32) bool {
	key, low := uint16(value>>16), uint16(value)
	index := bitmap.containerIndex(key)
	if index == len(bitmap.containers) || bitmap.containers[index].key != key {
		return false
	}
	container := &bitmap.containers[index]
	if !container.remove(low) {
		return false
	}
	bitmap.cardinality--
	if container.cardinality == 0 {
		copy(bitmap.containers[index:], bitmap.containers[index+1:])
		last := len(bitmap.containers) - 1
		bitmap.containers[last] = roaringContainer{}
		bitmap.containers = bitmap.containers[:last]
	}
	return true
}

// Contains reports whether value is present.
func (bitmap *RoaringBitmap) Contains(value uint32) bool {
	key, low := uint16(value>>16), uint16(value)
	index := bitmap.containerIndex(key)
	return index < len(bitmap.containers) && bitmap.containers[index].key == key && bitmap.containers[index].contains(low)
}

// Len returns the number of values in the set.
func (bitmap *RoaringBitmap) Len() uint64 { return bitmap.cardinality }

// IsEmpty reports whether the set contains no values.
func (bitmap *RoaringBitmap) IsEmpty() bool { return bitmap.cardinality == 0 }

// Clear removes all values while retaining no container storage.
func (bitmap *RoaringBitmap) Clear() {
	bitmap.containers = nil
	bitmap.cardinality = 0
}

// Values returns all values in ascending order.
func (bitmap *RoaringBitmap) Values() []uint32 {
	values := make([]uint32, 0, bitmap.cardinality)
	for _, container := range bitmap.containers {
		base := uint32(container.key) << 16
		if container.bitmap == nil {
			for _, low := range container.array {
				values = append(values, base|uint32(low))
			}
			continue
		}
		for wordIndex, word := range container.bitmap {
			for word != 0 {
				bit := bits.TrailingZeros64(word)
				values = append(values, base|uint32(wordIndex*64+bit))
				word &= word - 1
			}
		}
	}
	return values
}

// Union returns a new bitmap containing values present in either input.
func (bitmap *RoaringBitmap) Union(other *RoaringBitmap) *RoaringBitmap {
	return combineRoaring(bitmap, other, roaringUnion)
}

// Intersection returns a new bitmap containing values present in both inputs.
func (bitmap *RoaringBitmap) Intersection(other *RoaringBitmap) *RoaringBitmap {
	return combineRoaring(bitmap, other, roaringIntersection)
}

// Difference returns a new bitmap containing values in bitmap but not other.
func (bitmap *RoaringBitmap) Difference(other *RoaringBitmap) *RoaringBitmap {
	return combineRoaring(bitmap, other, roaringDifference)
}

type roaringOperation uint8

const (
	roaringUnion roaringOperation = iota
	roaringIntersection
	roaringDifference
)

func combineRoaring(left, right *RoaringBitmap, operation roaringOperation) *RoaringBitmap {
	result := &RoaringBitmap{containers: make([]roaringContainer, 0)}
	leftIndex, rightIndex := 0, 0
	for leftIndex < len(left.containers) || rightIndex < len(right.containers) {
		if rightIndex == len(right.containers) || (leftIndex < len(left.containers) && left.containers[leftIndex].key < right.containers[rightIndex].key) {
			if operation != roaringIntersection {
				result.appendContainer(cloneRoaringContainer(left.containers[leftIndex]))
			}
			leftIndex++
			continue
		}
		if leftIndex == len(left.containers) || right.containers[rightIndex].key < left.containers[leftIndex].key {
			if operation == roaringUnion {
				result.appendContainer(cloneRoaringContainer(right.containers[rightIndex]))
			}
			rightIndex++
			continue
		}
		container := combineRoaringContainers(left.containers[leftIndex], right.containers[rightIndex], operation)
		if container.cardinality > 0 {
			result.appendContainer(container)
		}
		leftIndex++
		rightIndex++
	}
	return result
}

func combineRoaringContainers(left, right roaringContainer, operation roaringOperation) roaringContainer {
	if left.bitmap == nil && right.bitmap == nil {
		return combineRoaringArrays(left, right, operation)
	}
	result := roaringContainer{key: left.key}
	switch operation {
	case roaringUnion:
		result = cloneRoaringContainer(left)
		if result.bitmap == nil {
			result.promote()
		}
		if right.bitmap != nil {
			for i, word := range right.bitmap {
				before := result.bitmap[i]
				result.bitmap[i] |= word
				result.cardinality += bits.OnesCount64(result.bitmap[i]) - bits.OnesCount64(before)
			}
		} else {
			for _, value := range right.array {
				result.add(value)
			}
		}
	case roaringIntersection:
		if left.bitmap != nil && right.bitmap != nil {
			result.bitmap = make([]uint64, roaringWordsPerContainer)
			for i := range result.bitmap {
				result.bitmap[i] = left.bitmap[i] & right.bitmap[i]
				result.cardinality += bits.OnesCount64(result.bitmap[i])
			}
			result.demoteIfSmall()
			return result
		}
		array, bitmap := left.array, right
		if left.bitmap != nil {
			array, bitmap = right.array, left
		}
		for _, value := range array {
			if bitmap.contains(value) {
				result.array = append(result.array, value)
			}
		}
		result.cardinality = len(result.array)
	case roaringDifference:
		if left.bitmap != nil && right.bitmap != nil {
			result.bitmap = make([]uint64, roaringWordsPerContainer)
			for i := range result.bitmap {
				result.bitmap[i] = left.bitmap[i] &^ right.bitmap[i]
				result.cardinality += bits.OnesCount64(result.bitmap[i])
			}
			result.demoteIfSmall()
			return result
		}
		if left.bitmap != nil {
			result = cloneRoaringContainer(left)
			for _, value := range right.array {
				result.remove(value)
			}
			return result
		}
		for _, value := range left.array {
			if !right.contains(value) {
				result.array = append(result.array, value)
			}
		}
		result.cardinality = len(result.array)
	}
	if result.cardinality > roaringArrayLimit {
		result.promote()
	}
	return result
}

func combineRoaringArrays(left, right roaringContainer, operation roaringOperation) roaringContainer {
	result := roaringContainer{key: left.key}
	if operation == roaringUnion {
		result.array = make([]uint16, 0, len(left.array)+len(right.array))
	} else {
		result.array = make([]uint16, 0, min(len(left.array), len(right.array)))
	}
	i, j := 0, 0
	for i < len(left.array) && j < len(right.array) {
		a, b := left.array[i], right.array[j]
		switch {
		case a < b:
			if operation != roaringIntersection {
				result.array = append(result.array, a)
			}
			i++
		case a > b:
			if operation == roaringUnion {
				result.array = append(result.array, b)
			}
			j++
		default:
			if operation != roaringDifference {
				result.array = append(result.array, a)
			}
			i++
			j++
		}
	}
	if operation != roaringIntersection {
		result.array = append(result.array, left.array[i:]...)
	}
	if operation == roaringUnion {
		result.array = append(result.array, right.array[j:]...)
	}
	result.cardinality = len(result.array)
	if result.cardinality > roaringArrayLimit {
		result.promote()
	}
	return result
}

func (container *roaringContainer) demoteIfSmall() {
	if container.cardinality <= roaringArrayLimit {
		container.demote()
	}
}

func cloneRoaringContainer(source roaringContainer) roaringContainer {
	clone := roaringContainer{key: source.key, cardinality: source.cardinality}
	if source.bitmap != nil {
		clone.bitmap = append([]uint64(nil), source.bitmap...)
	} else {
		clone.array = append([]uint16(nil), source.array...)
	}
	return clone
}

func (bitmap *RoaringBitmap) appendContainer(container roaringContainer) {
	if container.cardinality == 0 {
		return
	}
	bitmap.cardinality += uint64(container.cardinality)
	bitmap.containers = append(bitmap.containers, container)
}

func (bitmap *RoaringBitmap) containerIndex(key uint16) int {
	return sort.Search(len(bitmap.containers), func(i int) bool { return bitmap.containers[i].key >= key })
}
