package algorithms

type timSortRun struct {
	base, length int
}

// TimSort stably sorts data by detecting natural ascending and descending
// runs, extending short runs with binary insertion sort, and merging runs
// while maintaining a balanced run stack. Its O(n log n) worst-case time and
// O(n) worst-case auxiliary space make it suitable for partially ordered data.
// This implementation omits galloping mode.
func TimSort[T any](data []T, less Less[T]) {
	if len(data) < 2 {
		return
	}

	minRun := timMinRun(len(data))
	runs := make([]timSortRun, 0, 64)
	temporary := make([]T, 0, len(data)/2)
	for start := 0; start < len(data); {
		runEnd := timCountRun(data, start, less)
		forceEnd := start + minRun
		if forceEnd > len(data) {
			forceEnd = len(data)
		}
		if runEnd < forceEnd {
			timBinaryInsertion(data, start, forceEnd, runEnd, less)
			runEnd = forceEnd
		}
		runs = append(runs, timSortRun{base: start, length: runEnd - start})
		runs, temporary = timCollapseRuns(data, runs, temporary, less)
		start = runEnd
	}
	for len(runs) > 1 {
		index := len(runs) - 2
		if index > 0 && runs[index-1].length < runs[index+1].length {
			index--
		}
		runs, temporary = timMergeAt(data, runs, index, temporary, less)
	}
}

func timMinRun(length int) int {
	remaining := length
	rounded := 0
	for remaining >= 32 {
		rounded |= remaining & 1
		remaining >>= 1
	}
	return remaining + rounded
}

func timCountRun[T any](data []T, start int, less Less[T]) int {
	end := start + 2
	if less(data[start+1], data[start]) {
		for end < len(data) && less(data[end], data[end-1]) {
			end++
		}
		for left, right := start, end-1; left < right; left, right = left+1, right-1 {
			data[left], data[right] = data[right], data[left]
		}
		return end
	}
	for end < len(data) && !less(data[end], data[end-1]) {
		end++
	}
	return end
}

func timBinaryInsertion[T any](data []T, start, end, sortedEnd int, less Less[T]) {
	for index := sortedEnd; index < end; index++ {
		value := data[index]
		lo, hi := start, index
		for lo < hi {
			middle := lo + (hi-lo)/2
			if less(value, data[middle]) {
				hi = middle
			} else {
				lo = middle + 1
			}
		}
		copy(data[lo+1:index+1], data[lo:index])
		data[lo] = value
	}
}

func timCollapseRuns[T any](data []T, runs []timSortRun, temporary []T, less Less[T]) ([]timSortRun, []T) {
	for {
		count := len(runs)
		if count < 2 {
			return runs, temporary
		}
		index := count - 2
		if (count >= 3 && runs[count-3].length <= runs[count-2].length+runs[count-1].length) ||
			(count >= 4 && runs[count-4].length <= runs[count-2].length+runs[count-1].length) {
			if count >= 3 && runs[count-3].length < runs[count-1].length {
				index--
			}
		} else if runs[index].length > runs[index+1].length {
			return runs, temporary
		}
		runs, temporary = timMergeAt(data, runs, index, temporary, less)
	}
}

func timMergeAt[T any](data []T, runs []timSortRun, index int, temporary []T, less Less[T]) ([]timSortRun, []T) {
	left, right := runs[index], runs[index+1]
	leftEnd := left.base + left.length
	rightEnd := right.base + right.length
	if less(data[right.base], data[leftEnd-1]) {
		if left.length <= right.length {
			temporary = append(temporary[:0], data[left.base:leftEnd]...)
			leftAt, rightAt, output := 0, right.base, left.base
			for leftAt < len(temporary) && rightAt < rightEnd {
				if less(data[rightAt], temporary[leftAt]) {
					data[output] = data[rightAt]
					rightAt++
				} else {
					data[output] = temporary[leftAt]
					leftAt++
				}
				output++
			}
			copy(data[output:], temporary[leftAt:])
		} else {
			temporary = append(temporary[:0], data[right.base:rightEnd]...)
			leftAt, rightAt, output := leftEnd-1, len(temporary)-1, rightEnd-1
			for leftAt >= left.base && rightAt >= 0 {
				if less(temporary[rightAt], data[leftAt]) {
					data[output] = data[leftAt]
					leftAt--
				} else {
					data[output] = temporary[rightAt]
					rightAt--
				}
				output--
			}
			if rightAt >= 0 {
				copy(data[left.base:left.base+rightAt+1], temporary[:rightAt+1])
			}
		}
	}

	runs[index].length = left.length + right.length
	copy(runs[index+1:], runs[index+2:])
	return runs[:len(runs)-1], temporary
}
