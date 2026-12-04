package stringindex

// BoyerMoore searches a fixed byte pattern with bad-character and good-suffix
// shifts. Build one matcher and reuse it when searching multiple texts.
type BoyerMoore struct {
	pattern    string
	last       [256]int
	goodSuffix []int
}

// NewBoyerMoore preprocesses pattern in O(len(pattern)+256) time and space.
func NewBoyerMoore(pattern string) *BoyerMoore {
	matcher := &BoyerMoore{pattern: pattern}
	for i := range matcher.last {
		matcher.last[i] = -1
	}
	for i := 0; i < len(pattern); i++ {
		matcher.last[pattern[i]] = i
	}
	matcher.goodSuffix = boyerMooreGoodSuffix(pattern)
	return matcher
}

// FindAll returns every pattern occurrence in text as a byte offset, including
// overlapping matches. An empty pattern matches each byte boundary from zero
// through len(text).
func (matcher *BoyerMoore) FindAll(text string) []int {
	if matcher == nil {
		return nil
	}
	patternLength := len(matcher.pattern)
	if patternLength == 0 {
		matches := make([]int, len(text)+1)
		for i := range matches {
			matches[i] = i
		}
		return matches
	}
	if patternLength > len(text) {
		return nil
	}

	matches := make([]int, 0)
	for start := 0; start <= len(text)-patternLength; {
		position := patternLength - 1
		for position >= 0 && matcher.pattern[position] == text[start+position] {
			position--
		}
		if position < 0 {
			matches = append(matches, start)
			start += matcher.goodSuffix[0]
			continue
		}

		badCharacterShift := position - matcher.last[text[start+position]]
		if badCharacterShift < 1 {
			badCharacterShift = 1
		}
		shift := matcher.goodSuffix[position+1]
		if badCharacterShift > shift {
			shift = badCharacterShift
		}
		start += shift
	}
	return matches
}

// BoyerMooreAll preprocesses pattern and returns all matching byte offsets.
// Use NewBoyerMoore when one pattern will be searched in multiple texts.
func BoyerMooreAll(text, pattern string) []int {
	return NewBoyerMoore(pattern).FindAll(text)
}

func boyerMooreGoodSuffix(pattern string) []int {
	length := len(pattern)
	shift := make([]int, length+1)
	border := make([]int, length+1)

	i, j := length, length+1
	border[i] = j
	for i > 0 {
		for j <= length && pattern[i-1] != pattern[j-1] {
			if shift[j] == 0 {
				shift[j] = j - i
			}
			j = border[j]
		}
		i--
		j--
		border[i] = j
	}

	j = border[0]
	for i := 0; i <= length; i++ {
		if shift[i] == 0 {
			shift[i] = j
		}
		if i == j {
			j = border[j]
		}
	}
	return shift
}
