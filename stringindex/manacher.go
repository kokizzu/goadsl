package stringindex

// Manacher stores odd- and even-length palindrome radii for a byte string.
// Construction is linear; palindrome range checks are constant time.
type Manacher struct {
	text          string
	odd           []int
	even          []int
	longestStart  int
	longestLength int
}

// NewManacher builds a palindrome index over the bytes in text in O(n) time
// and space. Returned offsets are byte offsets, not rune indexes.
func NewManacher(text string) *Manacher {
	index := &Manacher{
		text: text,
		odd:  make([]int, len(text)),
		even: make([]int, len(text)),
	}

	left, right := 0, -1
	for center := 0; center < len(text); center++ {
		radius := 1
		if center <= right {
			radius = min(index.odd[left+right-center], right-center+1)
		}
		for center-radius >= 0 && center+radius < len(text) && text[center-radius] == text[center+radius] {
			radius++
		}
		index.odd[center] = radius
		if center+radius-1 > right {
			left, right = center-radius+1, center+radius-1
		}
		index.keepLongest(center-radius+1, 2*radius-1)
	}

	left, right = 0, -1
	for center := 0; center < len(text); center++ {
		radius := 0
		if center <= right {
			radius = min(index.even[left+right-center+1], right-center+1)
		}
		for center-radius-1 >= 0 && center+radius < len(text) && text[center-radius-1] == text[center+radius] {
			radius++
		}
		index.even[center] = radius
		if center+radius-1 > right {
			left, right = center-radius, center+radius-1
		}
		index.keepLongest(center-radius, 2*radius)
	}
	return index
}

func (index *Manacher) keepLongest(start, length int) {
	if length > index.longestLength || length == index.longestLength && start < index.longestStart {
		index.longestStart = start
		index.longestLength = length
	}
}

// IsPalindrome reports whether the half-open byte range [start, end) is a
// palindrome. Empty ranges are palindromes; invalid ranges return false.
func (index *Manacher) IsPalindrome(start, end int) bool {
	if index == nil || start < 0 || end < start || end > len(index.text) {
		return false
	}
	length := end - start
	if length <= 1 {
		return true
	}
	if length&1 == 1 {
		center := start + length/2
		return index.odd[center] >= length/2+1
	}
	center := start + length/2
	return index.even[center] >= length/2
}

// Longest returns the earliest longest palindromic substring as a byte start
// offset and byte length. Empty input returns (0, 0).
func (index *Manacher) Longest() (start, length int) {
	if index == nil {
		return 0, 0
	}
	return index.longestStart, index.longestLength
}
