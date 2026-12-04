package stringindex

// KMP searches a fixed byte pattern by reusing prefix information after each
// mismatch. Build one matcher and reuse it when searching multiple texts.
type KMP struct {
	pattern string
	prefix  []int
}

// NewKMP preprocesses pattern in O(len(pattern)) time and space.
func NewKMP(pattern string) *KMP {
	matcher := &KMP{pattern: pattern, prefix: make([]int, len(pattern))}
	for position, matched := 1, 0; position < len(pattern); position++ {
		for matched > 0 && pattern[position] != pattern[matched] {
			matched = matcher.prefix[matched-1]
		}
		if pattern[position] == pattern[matched] {
			matched++
		}
		matcher.prefix[position] = matched
	}
	return matcher
}

// FindAll returns all pattern occurrences in text as byte offsets, including
// overlapping matches. An empty pattern matches each byte boundary from zero
// through len(text).
func (matcher *KMP) FindAll(text string) []int {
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

	matches := make([]int, 0)
	matched := 0
	for position := 0; position < len(text); position++ {
		for matched > 0 && text[position] != matcher.pattern[matched] {
			matched = matcher.prefix[matched-1]
		}
		if text[position] == matcher.pattern[matched] {
			matched++
		}
		if matched == patternLength {
			matches = append(matches, position-patternLength+1)
			matched = matcher.prefix[matched-1]
		}
	}
	return matches
}

// KMPAll preprocesses pattern and returns all matching byte offsets. Use
// NewKMP when one pattern will be searched in multiple texts.
func KMPAll(text, pattern string) []int {
	return NewKMP(pattern).FindAll(text)
}
