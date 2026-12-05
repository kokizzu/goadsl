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

// PDQSort sorts data in place using pattern-defeating quicksort. It uses
// median sampling, recognizes monotone and nearly sorted input, breaks patterns
// after unbalanced partitions, and falls back to heapsort for O(n log n)
// worst-case time. It is not stable and uses O(log n) stack space.
func PDQSort[T any](data []T, less Less[T]) {
	if len(data) < 2 {
		return
	}
	pdqSortRange(data, 0, len(data), bits.Len(uint(len(data))), less)
}

// SelectNth rearranges data so data[nth] has the value it would have in a
// fully sorted slice. Earlier elements are not greater and later elements are
// not smaller according to less. It returns false for an invalid index or nil
// ordering. Introselect uses a linear partition-work budget, then the
// deterministic median-of-medians fallback, for O(n) worst-case time.
func SelectNth[T any](data []T, nth int, less Less[T]) bool {
	if nth < 0 || nth >= len(data) || less == nil {
		return false
	}
	budget := len(data)
	if budget <= int(^uint(0)>>2) {
		budget *= 2
	} else {
		budget = int(^uint(0) >> 1)
	}
	return selectNthWithBudget(data, nth, budget, less)
}

func selectNthWithBudget[T any](data []T, nth, budget int, less Less[T]) bool {
	for len(data) > 1 {
		if budget <= 0 {
			selectBFPRT(data, nth, less)
			return true
		}
		budget -= len(data)
		pivot := selectionMedianOfThree(data[0], data[len(data)/2], data[len(data)-1], less)
		lessEnd, greaterStart := selectionPartition(data, pivot, less)
		switch {
		case nth < lessEnd:
			data = data[:lessEnd]
		case nth >= greaterStart:
			nth -= greaterStart
			data = data[greaterStart:]
		default:
			return true
		}
	}
	return true
}

func selectionMedianOfThree[T any](a, b, c T, less Less[T]) T {
	if less(b, a) {
		a, b = b, a
	}
	if less(c, b) {
		b, c = c, b
	}
	if less(b, a) {
		a, b = b, a
	}
	return b
}

func selectionPartition[T any](data []T, pivot T, less Less[T]) (lessEnd, greaterStart int) {
	lessEnd = 0
	current := 0
	greaterStart = len(data)
	for current < greaterStart {
		if less(data[current], pivot) {
			data[lessEnd], data[current] = data[current], data[lessEnd]
			lessEnd++
			current++
		} else if less(pivot, data[current]) {
			greaterStart--
			data[current], data[greaterStart] = data[greaterStart], data[current]
		} else {
			current++
		}
	}
	return lessEnd, greaterStart
}

func selectBFPRT[T any](data []T, nth int, less Less[T]) T {
	for len(data) > 5 {
		pivot := selectionMedianOfMedians(data, less)
		lessEnd, greaterStart := selectionPartition(data, pivot, less)
		switch {
		case nth < lessEnd:
			data = data[:lessEnd]
		case nth >= greaterStart:
			nth -= greaterStart
			data = data[greaterStart:]
		default:
			return pivot
		}
	}
	InsertionSort(data, less)
	return data[nth]
}

func selectionMedianOfMedians[T any](data []T, less Less[T]) T {
	medianCount := 0
	for start := 0; start < len(data); start += 5 {
		end := min(start+5, len(data))
		group := data[start:end]
		InsertionSort(group, less)
		median := start + len(group)/2
		data[medianCount], data[median] = data[median], data[medianCount]
		medianCount++
	}
	return selectBFPRT(data[:medianCount], medianCount/2, less)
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

const inPlaceMergeSortThreshold = 32

// InPlaceMergeSort is a stable, allocation-free merge sort. Small merges use
// overlapping copies; larger merges use SymMerge's symmetric partitions and
// block-swap rotations. It makes O(n log n) worst-case comparisons and
// O(n log² n) element movements, with O(log n) stack space for recursive
// merging and no temporary merge buffer.
func InPlaceMergeSort[T any](data []T, less Less[T]) {
	inPlaceMergeSymmetricSortWithThreshold(data, less, inPlaceMergeSortThreshold)
}

func inPlaceMergeSortWithThreshold[T any](data []T, less Less[T], threshold int) {
	n := len(data)
	for width := 1; width < n; {
		for lo := 0; lo+width < n; lo += 2 * width {
			mid := lo + width
			hi := min(lo+2*width, n)
			inPlaceMerge(data, lo, mid, hi, threshold, less)
		}
		if width > n/2 {
			break
		}
		width *= 2
	}
}

func inPlaceMergeSymmetricSortWithThreshold[T any](data []T, less Less[T], threshold int) {
	n := len(data)
	for width := 1; width < n; {
		for lo := 0; lo+width < n; lo += 2 * width {
			mid := lo + width
			hi := min(lo+2*width, n)
			inPlaceMergeSymmetric(data, lo, mid, hi, threshold, less)
		}
		if width > n/2 {
			break
		}
		width *= 2
	}
}

// SortOrdered sorts ordered scalar values using QuickSort.
func SortOrdered[T Ordered](data []T) { QuickSort(data, orderedLess[T]) }

// RadixSortUint64 stably sorts data by an unsigned 64-bit key in place.
// It uses stable byte-wise LSD counting passes, O(n) temporary storage, and
// skips high bytes that are identical across all keys.
func RadixSortUint64[T any](data []T, key func(T) uint64) {
	if len(data) < 2 {
		return
	}
	keys := make([]uint64, len(data))
	first := key(data[0])
	keys[0] = first
	differing := uint64(0)
	for index := 1; index < len(data); index++ {
		keys[index] = key(data[index])
		differing |= keys[index] ^ first
	}
	radixSort64(data, keys, differing)
}

// RadixSortInt64 stably sorts data by a signed 64-bit key in place. Flipping
// the sign bit maps signed order to unsigned byte order before the LSD passes.
func RadixSortInt64[T any](data []T, key func(T) int64) {
	if len(data) < 2 {
		return
	}
	keys := make([]uint64, len(data))
	first := uint64(key(data[0])) ^ (uint64(1) << 63)
	keys[0] = first
	differing := uint64(0)
	for index := 1; index < len(data); index++ {
		keys[index] = uint64(key(data[index])) ^ (uint64(1) << 63)
		differing |= keys[index] ^ first
	}
	radixSort64(data, keys, differing)
}

func radixSort64[T any](data []T, keys []uint64, differing uint64) {
	if differing == 0 {
		return
	}
	passes := (bits.Len64(differing) + 7) / 8
	temporaryData := make([]T, len(data))
	temporaryKeys := make([]uint64, len(keys))
	sourceData, targetData := data, temporaryData
	sourceKeys, targetKeys := keys, temporaryKeys
	for pass := 0; pass < passes; pass++ {
		shift := uint(pass * 8)
		var counts [256]int
		for _, key := range sourceKeys {
			counts[byte(key>>shift)]++
		}
		var offsets [256]int
		total := 0
		for digit, count := range counts {
			offsets[digit] = total
			total += count
		}
		for index, key := range sourceKeys {
			digit := byte(key >> shift)
			at := offsets[digit]
			targetData[at] = sourceData[index]
			targetKeys[at] = key
			offsets[digit]++
		}
		sourceData, targetData = targetData, sourceData
		sourceKeys, targetKeys = targetKeys, sourceKeys
	}
	copy(data, sourceData)
}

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

type pdqSortHint uint8

const (
	pdqUnknown pdqSortHint = iota
	pdqIncreasing
	pdqDecreasing
)

func pdqSortRange[T any](data []T, lo, hi, badAllowed int, less Less[T]) {
	const maxInsertion = 12
	wasBalanced, wasPartitioned := true, true
	for {
		length := hi - lo
		if length <= maxInsertion {
			insertionRange(data, lo, hi, less)
			return
		}
		if badAllowed == 0 {
			heapSortRange(data, lo, hi, less)
			return
		}
		if !wasBalanced {
			breakPDQPatterns(data, lo, hi)
			badAllowed--
		}

		pivot, hint := choosePDQPivot(data, lo, hi, less)
		if hint == pdqDecreasing {
			reverse(data, lo, hi)
			pivot = hi - 1 - (pivot - lo)
			hint = pdqIncreasing
		}
		if wasBalanced && wasPartitioned && hint == pdqIncreasing && partialPDQInsertion(data, lo, hi, less) {
			return
		}

		if lo > 0 && !less(data[lo-1], data[pivot]) {
			lo = partitionPDQEqual(data, lo, hi, pivot, less)
			continue
		}
		mid, partitioned := partitionPDQ(data, lo, hi, pivot, less)
		wasPartitioned = partitioned
		leftLen, rightLen := mid-lo, hi-mid-1
		balanceThreshold := length / 8
		if leftLen < rightLen {
			wasBalanced = leftLen >= balanceThreshold
			pdqSortRange(data, lo, mid, badAllowed, less)
			lo = mid + 1
		} else {
			wasBalanced = rightLen >= balanceThreshold
			pdqSortRange(data, mid+1, hi, badAllowed, less)
			hi = mid
		}
	}
}

func partitionPDQ[T any](data []T, lo, hi, pivot int, less Less[T]) (int, bool) {
	data[lo], data[pivot] = data[pivot], data[lo]
	i, j := lo+1, hi-1
	for i <= j && less(data[i], data[lo]) {
		i++
	}
	for i <= j && !less(data[j], data[lo]) {
		j--
	}
	if i > j {
		data[j], data[lo] = data[lo], data[j]
		return j, true
	}
	data[i], data[j] = data[j], data[i]
	i++
	j--
	for {
		for i <= j && less(data[i], data[lo]) {
			i++
		}
		for i <= j && !less(data[j], data[lo]) {
			j--
		}
		if i > j {
			break
		}
		data[i], data[j] = data[j], data[i]
		i++
		j--
	}
	data[j], data[lo] = data[lo], data[j]
	return j, false
}

func partitionPDQEqual[T any](data []T, lo, hi, pivot int, less Less[T]) int {
	data[lo], data[pivot] = data[pivot], data[lo]
	i, j := lo+1, hi-1
	for {
		for i <= j && !less(data[lo], data[i]) {
			i++
		}
		for i <= j && less(data[lo], data[j]) {
			j--
		}
		if i > j {
			return i
		}
		data[i], data[j] = data[j], data[i]
		i++
		j--
	}
}

func partialPDQInsertion[T any](data []T, lo, hi int, less Less[T]) bool {
	const maxSteps, shortestShift = 5, 50
	i := lo + 1
	for step := 0; step < maxSteps; step++ {
		for i < hi && !less(data[i], data[i-1]) {
			i++
		}
		if i == hi {
			return true
		}
		if hi-lo < shortestShift {
			return false
		}
		data[i], data[i-1] = data[i-1], data[i]
		for j := i - 1; j > lo && less(data[j], data[j-1]); j-- {
			data[j], data[j-1] = data[j-1], data[j]
		}
		for j := i + 1; j < hi && less(data[j], data[j-1]); j++ {
			data[j], data[j-1] = data[j-1], data[j]
		}
	}
	return false
}

func breakPDQPatterns[T any](data []T, lo, hi int) {
	length := hi - lo
	if length < 8 {
		return
	}
	state := uint64(length)
	for at := lo + length/2 - 1; at <= lo+length/2+1; at++ {
		state ^= state << 13
		state ^= state >> 7
		state ^= state << 17
		other := lo + int(state%uint64(length))
		data[at], data[other] = data[other], data[at]
	}
}

func choosePDQPivot[T any](data []T, lo, hi int, less Less[T]) (int, pdqSortHint) {
	length := hi - lo
	i, j, k := lo+length/4, lo+length/2, lo+length/4*3
	swaps := 0
	if length >= 8 {
		if length >= 50 {
			i, swaps = medianPDQAdjacent(data, i, swaps, less)
			j, swaps = medianPDQAdjacent(data, j, swaps, less)
			k, swaps = medianPDQAdjacent(data, k, swaps, less)
		}
		j, swaps = medianPDQIndex(data, i, j, k, swaps, less)
	}
	if swaps == 0 {
		return j, pdqIncreasing
	}
	if swaps == 12 {
		return j, pdqDecreasing
	}
	return j, pdqUnknown
}

func orderPDQIndex[T any](data []T, a, b, swaps int, less Less[T]) (int, int, int) {
	if less(data[b], data[a]) {
		return b, a, swaps + 1
	}
	return a, b, swaps
}

func medianPDQIndex[T any](data []T, a, b, c, swaps int, less Less[T]) (int, int) {
	a, b, swaps = orderPDQIndex(data, a, b, swaps, less)
	b, c, swaps = orderPDQIndex(data, b, c, swaps, less)
	_, b, swaps = orderPDQIndex(data, a, b, swaps, less)
	return b, swaps
}

func medianPDQAdjacent[T any](data []T, at, swaps int, less Less[T]) (int, int) {
	return medianPDQIndex(data, at-1, at, at+1, swaps, less)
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

func inPlaceMerge[T any](data []T, first, middle, last, threshold int, less Less[T]) {
	if first == middle || middle == last || !less(data[middle], data[middle-1]) {
		return
	}
	if threshold > 0 && last-first <= threshold {
		insertionMerge(data, first, middle, last, less)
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
	inPlaceMerge(data, first, firstCut, newMiddle, threshold, less)
	inPlaceMerge(data, newMiddle, secondCut, last, threshold, less)
}

func insertionMerge[T any](data []T, first, middle, last int, less Less[T]) {
	i, j := first, middle

	for i < j && j < last {
		if !less(data[j], data[i]) {
			i++
			continue
		}

		v := data[j]
		copy(data[i+1:j+1], data[i:j])
		data[i] = v

		i++
		j++
	}
}

// inPlaceMergeSymmetric uses SymMerge's symmetric binary partitioning and
// block-swap rotations to merge two adjacent sorted runs stably.
func inPlaceMergeSymmetric[T any](data []T, first, middle, last, threshold int, less Less[T]) {
	if first == middle || middle == last || !less(data[middle], data[middle-1]) {
		return
	}
	if threshold > 0 && last-first <= threshold {
		insertionMerge(data, first, middle, last, less)
		return
	}

	if middle-first == 1 {
		lo, hi := middle, last
		for lo < hi {
			mid := lo + (hi-lo)/2
			if less(data[mid], data[first]) {
				lo = mid + 1
			} else {
				hi = mid
			}
		}
		for at := first; at < lo-1; at++ {
			data[at], data[at+1] = data[at+1], data[at]
		}
		return
	}
	if last-middle == 1 {
		lo, hi := first, middle
		for lo < hi {
			mid := lo + (hi-lo)/2
			if !less(data[middle], data[mid]) {
				lo = mid + 1
			} else {
				hi = mid
			}
		}
		for at := middle; at > lo; at-- {
			data[at], data[at-1] = data[at-1], data[at]
		}
		return
	}

	mid := first + (last-first)/2
	n := mid + middle
	var start, right int
	if middle > mid {
		start = n - last
		right = mid
	} else {
		start = first
		right = middle
	}
	p := n - 1
	for start < right {
		cut := start + (right-start)/2
		if !less(data[p-cut], data[cut]) {
			start = cut + 1
		} else {
			right = cut
		}
	}

	end := n - start
	if start < middle && middle < end {
		rotateByBlockSwaps(data, start, middle, end)
	}
	if first < start && start < mid {
		inPlaceMergeSymmetric(data, first, start, mid, threshold, less)
	}
	if mid < end && end < last {
		inPlaceMergeSymmetric(data, mid, end, last, threshold, less)
	}
}

func rotateByBlockSwaps[T any](data []T, first, middle, last int) {
	left, right := middle-first, last-middle
	for left != right {
		if left > right {
			swapRanges(data, middle-left, middle, right)
			left -= right
		} else {
			swapRanges(data, middle-left, middle+right-left, left)
			right -= left
		}
	}
	swapRanges(data, middle-left, middle, left)
}

func swapRanges[T any](data []T, first, second, length int) {
	for offset := 0; offset < length; offset++ {
		data[first+offset], data[second+offset] = data[second+offset], data[first+offset]
	}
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
