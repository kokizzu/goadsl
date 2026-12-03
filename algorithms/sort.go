package algorithms

import "math/bits"

// InsertionSort stably sorts data in O(n²) time and O(1) extra space.
func InsertionSort[T any](data []T, less Less[T]) {
	for i := 1; i < len(data); i++ {
		value := data[i]
		j := i
		for j > 0 && less(value, data[j-1]) {
			data[j] = data[j-1]
			j--
		}
		data[j] = value
	}
}

// CocktailSort is a stable bidirectional bubble sort, useful mainly for
// teaching and very small, nearly sorted inputs.
func CocktailSort[T any](data []T, less Less[T]) {
	left, right := 0, len(data)-1
	for left < right {
		last := left
		for i := left; i < right; i++ {
			if less(data[i+1], data[i]) {
				data[i], data[i+1] = data[i+1], data[i]
				last = i
			}
		}
		right = last
		last = right
		for i := right; i > left; i-- {
			if less(data[i], data[i-1]) {
				data[i], data[i-1] = data[i-1], data[i]
				last = i
			}
		}
		left = last
	}
}

// CombSort sorts in place using a shrinking gap. It is typically faster than
// bubble sort but is not stable.
func CombSort[T any](data []T, less Less[T]) {
	gap := len(data)
	swapped := true
	for gap > 1 || swapped {
		gap = gap * 10 / 13
		if gap < 1 {
			gap = 1
		}
		swapped = false
		for i := 0; i+gap < len(data); i++ {
			if less(data[i+gap], data[i]) {
				data[i], data[i+gap] = data[i+gap], data[i]
				swapped = true
			}
		}
	}
}

// ShellSort uses Ciura's empirically strong gap sequence, extended by the
// 2.25 factor for inputs larger than the published sequence.
func ShellSort[T any](data []T, less Less[T]) {
	if len(data) < 2 {
		return
	}
	gaps := []int{1, 4, 10, 23, 57, 132, 301, 701}
	for next := gaps[len(gaps)-1] * 9 / 4; next < len(data); next = next * 9 / 4 {
		gaps = append(gaps, next)
	}
	for g := len(gaps) - 1; g >= 0; g-- {
		gap := gaps[g]
		for i := gap; i < len(data); i++ {
			value := data[i]
			j := i
			for j >= gap && less(value, data[j-gap]) {
				data[j] = data[j-gap]
				j -= gap
			}
			data[j] = value
		}
	}
}

// HeapSort sorts data in O(n log n) worst-case time and O(1) extra space.
func HeapSort[T any](data []T, less Less[T]) {
	n := len(data)
	for root := n/2 - 1; root >= 0; root-- {
		siftDown(data, root, n, less)
	}
	for end := n - 1; end > 0; end-- {
		data[0], data[end] = data[end], data[0]
		siftDown(data, 0, end, less)
	}
}

// QuickSort is an introspective three-way quicksort. It handles duplicate-heavy
// input in linear partition work, bounds worst-case time with heapsort, and
// uses insertion sort for short runs.
func QuickSort[T any](data []T, less Less[T]) {
	if len(data) < 2 {
		return
	}
	introSort(data, 0, len(data), 2*bits.Len(uint(len(data))), less)
}

// StableMergeSort is a bottom-up stable merge sort using O(n) temporary space.
func StableMergeSort[T any](data []T, less Less[T]) {
	n := len(data)
	if n < 2 {
		return
	}
	tmp := make([]T, n)
	for width := 1; width < n; {
		for lo := 0; lo < n; lo += 2 * width {
			mid := min(lo+width, n)
			hi := min(lo+2*width, n)
			if mid == hi {
				copy(tmp[lo:hi], data[lo:hi])
				continue
			}
			mergeInto(tmp[lo:hi], data[lo:mid], data[mid:hi], less)
		}
		copy(data, tmp)
		if width > n/2 {
			break
		}
		width *= 2
	}
}

// InPlaceMergeSort is a stable, iterative merge sort that uses O(1) auxiliary
// storage. Its rotation-based merge takes O(n log² n) comparisons in the
// general case; use StableMergeSort when the extra O(n) buffer is acceptable.
func InPlaceMergeSort[T any](data []T, less Less[T]) {
	n := len(data)
	for width := 1; width < n; {
		for lo := 0; lo+width < n; lo += 2 * width {
			mid := lo + width
			hi := min(lo+2*width, n)
			inPlaceMerge(data, lo, mid, hi, less)
		}
		if width > n/2 {
			break
		}
		width *= 2
	}
}

// SortOrdered sorts ordered scalar values using QuickSort.
func SortOrdered[T Ordered](data []T) { QuickSort(data, orderedLess[T]) }

func introSort[T any](data []T, lo, hi, depth int, less Less[T]) {
	for hi-lo > 24 {
		if depth == 0 {
			heapSortRange(data, lo, hi, less)
			return
		}
		depth--
		mid := lo + (hi-lo)/2
		pivot := median(data[lo], data[mid], data[hi-1], less)
		lt, i, gt := lo, lo, hi
		for i < gt {
			switch {
			case less(data[i], pivot):
				data[lt], data[i] = data[i], data[lt]
				lt++
				i++
			case less(pivot, data[i]):
				gt--
				data[i], data[gt] = data[gt], data[i]
			default:
				i++
			}
		}
		if lt-lo < hi-gt {
			introSort(data, lo, lt, depth, less)
			lo = gt
		} else {
			introSort(data, gt, hi, depth, less)
			hi = lt
		}
	}
	insertionRange(data, lo, hi, less)
}

func median[T any](a, b, c T, less Less[T]) T {
	if less(b, a) {
		a, b = b, a
	}
	if less(c, b) {
		b, c = c, b
	}
	if less(b, a) {
		b = a
	}
	return b
}

func insertionRange[T any](data []T, lo, hi int, less Less[T]) {
	for i := lo + 1; i < hi; i++ {
		value := data[i]
		j := i
		for j > lo && less(value, data[j-1]) {
			data[j] = data[j-1]
			j--
		}
		data[j] = value
	}
}

func heapSortRange[T any](data []T, lo, hi int, less Less[T]) {
	part := data[lo:hi]
	n := len(part)
	for root := n/2 - 1; root >= 0; root-- {
		siftDown(part, root, n, less)
	}
	for end := n - 1; end > 0; end-- {
		part[0], part[end] = part[end], part[0]
		siftDown(part, 0, end, less)
	}
}

func siftDown[T any](data []T, root, end int, less Less[T]) {
	for {
		child := root*2 + 1
		if child >= end {
			return
		}
		if child+1 < end && less(data[child], data[child+1]) {
			child++
		}
		if !less(data[root], data[child]) {
			return
		}
		data[root], data[child] = data[child], data[root]
		root = child
	}
}

func mergeInto[T any](dst, left, right []T, less Less[T]) {
	i, j := 0, 0
	for k := range dst {
		switch {
		case i == len(left):
			dst[k] = right[j]
			j++
		case j == len(right):
			dst[k] = left[i]
			i++
		case less(right[j], left[i]):
			dst[k] = right[j]
			j++
		default:
			dst[k] = left[i]
			i++
		}
	}
}

func inPlaceMerge[T any](data []T, first, middle, last int, less Less[T]) {
	if first == middle || middle == last || !less(data[middle], data[middle-1]) {
		return
	}
	if last-first == 2 {
		data[first], data[middle] = data[middle], data[first]
		return
	}

	var firstCut, secondCut int
	if middle-first > last-middle {
		firstCut = first + (middle-first)/2
		secondCut = lowerBound(data, middle, last, data[firstCut], less)
	} else {
		secondCut = middle + (last-middle)/2
		firstCut = upperBound(data, first, middle, data[secondCut], less)
	}
	newMiddle := firstCut + (secondCut - middle)
	rotate(data, firstCut, middle, secondCut)
	inPlaceMerge(data, first, firstCut, newMiddle, less)
	inPlaceMerge(data, newMiddle, secondCut, last, less)
}

func lowerBound[T any](data []T, lo, hi int, value T, less Less[T]) int {
	for lo < hi {
		mid := lo + (hi-lo)/2
		if less(data[mid], value) {
			lo = mid + 1
		} else {
			hi = mid
		}
	}
	return lo
}

func upperBound[T any](data []T, lo, hi int, value T, less Less[T]) int {
	for lo < hi {
		mid := lo + (hi-lo)/2
		if !less(value, data[mid]) {
			lo = mid + 1
		} else {
			hi = mid
		}
	}
	return lo
}

func rotate[T any](data []T, first, middle, last int) {
	reverse(data, first, middle)
	reverse(data, middle, last)
	reverse(data, first, last)
}

func reverse[T any](data []T, lo, hi int) {
	for lo < hi-1 {
		hi--
		data[lo], data[hi] = data[hi], data[lo]
		lo++
	}
}

func min(a, b int) int {
	if a < b {
		return a
	}
	return b
}
