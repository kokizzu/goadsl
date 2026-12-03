package algorithms

import "math/bits"

// BinarySearch returns any index of target in a sorted slice, or -1 when the
// value is absent. The slice must be sorted according to less.
func BinarySearch[T any](data []T, target T, less Less[T]) int {
	lo, hi := 0, len(data)
	for lo < hi {
		mid := lo + (hi-lo)/2
		if less(data[mid], target) {
			lo = mid + 1
		} else if less(target, data[mid]) {
			hi = mid
		} else {
			return mid
		}
	}
	return -1
}

// LowerBound returns the first index whose value is not less than target.
func LowerBound[T any](data []T, target T, less Less[T]) int {
	return lowerBound(data, 0, len(data), target, less)
}

// JumpSearch searches a sorted slice in O(sqrt(n)) comparisons.
func JumpSearch[T any](data []T, target T, less Less[T]) int {
	n := len(data)
	if n == 0 {
		return -1
	}
	step := 1
	for step < n/step {
		step++
	}
	start, end := 0, step
	for start < n && less(data[min(end, n)-1], target) {
		start = end
		end += step
		if start >= n {
			return -1
		}
	}
	for i := start; i < min(end, n); i++ {
		if !less(data[i], target) {
			if !less(target, data[i]) {
				return i
			}
			return -1
		}
	}
	return -1
}

// InterpolationSearch searches a sorted int64 slice. It is effective for
// uniformly distributed values and falls back to safe midpoint narrowing for
// clustered or duplicate values. It returns -1 when target is absent.
func InterpolationSearch(data []int64, target int64) int {
	lo, hi := 0, len(data)-1
	for lo <= hi && target >= data[lo] && target <= data[hi] {
		if data[lo] == data[hi] {
			if data[lo] == target {
				return lo
			}
			return -1
		}
		// Normalize signed order to unsigned order before subtracting, avoiding
		// overflow when the endpoints straddle zero or int64's extremes.
		loKey := uint64(data[lo]) ^ (uint64(1) << 63)
		hiKey := uint64(data[hi]) ^ (uint64(1) << 63)
		targetKey := uint64(target) ^ (uint64(1) << 63)
		span := hiKey - loKey
		hiProduct, loProduct := bits.Mul64(targetKey-loKey, uint64(hi-lo))
		offset, _ := bits.Div64(hiProduct, loProduct, span)
		pos := lo + int(offset)
		if pos < lo || pos > hi {
			pos = lo + (hi-lo)/2
		}
		if data[pos] == target {
			for pos > 0 && data[pos-1] == target {
				pos--
			}
			return pos
		}
		if data[pos] < target {
			lo = pos + 1
		} else {
			hi = pos - 1
		}
	}
	return -1
}
