package stringindex

// SuffixArray is an immutable byte-string index containing suffix order and
// the adjacent longest-common-prefix array.
type SuffixArray struct {
	text     []byte
	suffixes []int
	lcp      []int
}

// NewSuffixArray copies text, builds its byte suffix array with SA-IS, and
// computes adjacent LCP values with Kasai's scan. Construction takes O(n+256)
// time for the fixed byte alphabet and O(n) additional words.
func NewSuffixArray(text []byte) *SuffixArray {
	data := append([]byte(nil), text...)
	suffixes := suffixArraySAIS(data)

	lcp := suffixArrayLCP(data, suffixes)
	return &SuffixArray{text: data, suffixes: suffixes, lcp: lcp}
}

func suffixArrayLCP(data []byte, suffixes []int) []int {
	length := len(data)
	lcp := make([]int, length)
	rankBySuffix := make([]int, length)
	for rank, suffix := range suffixes {
		rankBySuffix[suffix] = rank
	}
	matched := 0
	for suffix := 0; suffix < length; suffix++ {
		rank := rankBySuffix[suffix]
		if rank == 0 {
			matched = 0
			continue
		}
		previous := suffixes[rank-1]
		for matched < length-suffix && matched < length-previous && data[suffix+matched] == data[previous+matched] {
			matched++
		}
		lcp[rank] = matched
		if matched > 0 {
			matched--
		}
	}
	return lcp
}

func suffixArraySAIS(text []byte) []int {
	values := make([]int, len(text)+1)
	for index, value := range text {
		values[index] = int(value) + 1
	}
	order := suffixArrayInduced(values, 256)
	return append([]int(nil), order[1:]...)
}

func suffixArrayInduced(values []int, upper int) []int {
	n := len(values)
	switch n {
	case 0:
		return []int{}
	case 1:
		return []int{0}
	}

	isS := make([]bool, n)
	isS[n-1] = true
	for index := n - 2; index >= 0; index-- {
		isS[index] = values[index] < values[index+1] || values[index] == values[index+1] && isS[index+1]
	}

	sumL := make([]int, upper+2)
	sumS := make([]int, upper+1)
	for index, value := range values {
		if isS[index] {
			sumL[value+1]++
		} else {
			sumS[value]++
		}
	}
	for value := 0; value <= upper; value++ {
		sumS[value] += sumL[value]
		sumL[value+1] += sumS[value]
	}

	sa := make([]int, n)
	lmsMap := make([]int, n)
	for index := range lmsMap {
		lmsMap[index] = -1
	}
	lms := make([]int, 0, n/2)
	for index := 1; index < n; index++ {
		if !isS[index-1] && isS[index] {
			lmsMap[index] = len(lms)
			lms = append(lms, index)
		}
	}

	induce := func(lmsOrder []int) {
		for index := range sa {
			sa[index] = -1
		}
		buffer := append([]int(nil), sumS...)
		for _, suffix := range lmsOrder {
			sa[buffer[values[suffix]]] = suffix
			buffer[values[suffix]]++
		}
		buffer = append(buffer[:0], sumL...)
		sa[buffer[values[n-1]]] = n - 1
		buffer[values[n-1]]++
		for index := 0; index < n; index++ {
			suffix := sa[index]
			if suffix >= 1 && !isS[suffix-1] {
				value := values[suffix-1]
				sa[buffer[value]] = suffix - 1
				buffer[value]++
			}
		}
		buffer = append(buffer[:0], sumL...)
		for index := n - 1; index >= 0; index-- {
			suffix := sa[index]
			if suffix >= 1 && isS[suffix-1] {
				value := values[suffix-1] + 1
				buffer[value]--
				sa[buffer[value]] = suffix - 1
			}
		}
	}

	induce(lms)
	if len(lms) == 0 {
		return sa
	}
	sortedLMS := make([]int, 0, len(lms))
	for _, suffix := range sa {
		if suffix >= 0 && lmsMap[suffix] >= 0 {
			sortedLMS = append(sortedLMS, suffix)
		}
	}

	reduced := make([]int, len(lms))
	classes := 0
	for index := 1; index < len(sortedLMS); index++ {
		left, right := sortedLMS[index-1], sortedLMS[index]
		leftEnd, rightEnd := n, n
		if next := lmsMap[left] + 1; next < len(lms) {
			leftEnd = lms[next]
		}
		if next := lmsMap[right] + 1; next < len(lms) {
			rightEnd = lms[next]
		}
		equal := leftEnd-left == rightEnd-right
		if equal {
			for offset := 0; left+offset < leftEnd; offset++ {
				if values[left+offset] != values[right+offset] || isS[left+offset] != isS[right+offset] {
					equal = false
					break
				}
			}
		}
		if !equal {
			classes++
		}
		reduced[lmsMap[sortedLMS[index]]] = classes
	}

	var reducedOrder []int
	if classes+1 == len(lms) {
		reducedOrder = make([]int, len(lms))
		for index, rank := range reduced {
			reducedOrder[rank] = index
		}
	} else {
		reducedOrder = suffixArrayInduced(reduced, classes)
	}
	orderedLMS := make([]int, len(lms))
	for index, reducedIndex := range reducedOrder {
		orderedLMS[index] = lms[reducedIndex]
	}
	induce(orderedLMS)
	return sa
}

// suffixArrayPrefixDoubling retains the previous O(n log n) constructor for
// correctness comparisons and benchmarks against the induced-sorting method.
func suffixArrayPrefixDoubling(text []byte) []int {
	length := len(text)
	if length == 0 {
		return []int{}
	}
	suffixes := make([]int, length)
	ranks := make([]int, length)
	for index, value := range text {
		suffixes[index] = index
		ranks[index] = int(value)
	}
	suffixes = suffixArrayCountingSort(suffixes, ranks, 256, 0, false)
	classes := 0
	for position, suffix := range suffixes {
		if position == 0 || text[suffix] != text[suffixes[position-1]] {
			classes++
		}
		ranks[suffix] = classes - 1
	}
	for offset := 1; classes < length; {
		suffixes = suffixArrayCountingSort(suffixes, ranks, classes, offset, true)
		suffixes = suffixArrayCountingSort(suffixes, ranks, classes, offset, false)
		nextRanks := make([]int, length)
		classes = 1
		nextRanks[suffixes[0]] = 0
		for position := 1; position < length; position++ {
			previous, current := suffixes[position-1], suffixes[position]
			if ranks[previous] != ranks[current] || suffixArraySecondRank(ranks, previous, offset) != suffixArraySecondRank(ranks, current, offset) {
				classes++
			}
			nextRanks[current] = classes - 1
		}
		ranks = nextRanks
		if offset > length/2 {
			offset = length
		} else {
			offset *= 2
		}
	}
	return suffixes
}

// Len returns the number of bytes in the indexed text.
func (index *SuffixArray) Len() int {
	if index == nil {
		return 0
	}
	return len(index.text)
}

// Suffixes returns a copy of the starting byte offsets in lexicographic order.
func (index *SuffixArray) Suffixes() []int {
	if index == nil {
		return nil
	}
	return append([]int(nil), index.suffixes...)
}

// LCP returns a copy of the adjacent longest-common-prefix array. Entry i is
// the LCP length of suffixes i-1 and i; entry zero is always zero.
func (index *SuffixArray) LCP() []int {
	if index == nil {
		return nil
	}
	return append([]int(nil), index.lcp...)
}

// Search returns the half-open interval in Suffixes whose suffixes begin with
// pattern. An empty pattern matches every non-empty suffix.
func (index *SuffixArray) Search(pattern []byte) (start, end int) {
	if index == nil {
		return 0, 0
	}
	start = index.searchBound(pattern, false)
	end = index.searchBound(pattern, true)
	return start, end
}

// LongestRepeatedSubstring returns one longest repeated byte substring as a
// copy and its start offset. It returns (nil, -1) when no non-empty substring
// occurs at least twice.
func (index *SuffixArray) LongestRepeatedSubstring() (substring []byte, start int) {
	if index == nil {
		return nil, -1
	}
	bestRank, bestLength := -1, 0
	for rank := 1; rank < len(index.lcp); rank++ {
		if index.lcp[rank] > bestLength {
			bestRank = rank
			bestLength = index.lcp[rank]
		}
	}
	if bestRank < 0 {
		return nil, -1
	}
	start = index.suffixes[bestRank]
	return append([]byte(nil), index.text[start:start+bestLength]...), start
}

func (index *SuffixArray) searchBound(pattern []byte, afterMatches bool) int {
	low, high := 0, len(index.suffixes)
	for low < high {
		middle := low + (high-low)/2
		comparison := suffixArrayComparePattern(index.text, index.suffixes[middle], pattern)
		if comparison < 0 || (afterMatches && comparison == 0) {
			low = middle + 1
		} else {
			high = middle
		}
	}
	return low
}

func suffixArrayComparePattern(text []byte, suffix int, pattern []byte) int {
	for offset := 0; offset < len(pattern); offset++ {
		if offset >= len(text)-suffix {
			return -1
		}
		if text[suffix+offset] < pattern[offset] {
			return -1
		}
		if text[suffix+offset] > pattern[offset] {
			return 1
		}
	}
	return 0
}

func suffixArrayCountingSort(suffixes, ranks []int, classes, offset int, second bool) []int {
	counts := make([]int, classes+1)
	key := func(suffix int) int {
		if second {
			if offset >= len(ranks)-suffix {
				return 0
			}
			return ranks[suffix+offset] + 1
		}
		return ranks[suffix] + 1
	}
	for _, suffix := range suffixes {
		counts[key(suffix)]++
	}
	position := 0
	for value := range counts {
		count := counts[value]
		counts[value] = position
		position += count
	}
	ordered := make([]int, len(suffixes))
	for _, suffix := range suffixes {
		value := key(suffix)
		ordered[counts[value]] = suffix
		counts[value]++
	}
	return ordered
}

func suffixArraySecondRank(ranks []int, suffix, offset int) int {
	if offset >= len(ranks)-suffix {
		return -1
	}
	return ranks[suffix+offset]
}
