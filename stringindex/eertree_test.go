package stringindex

import (
	"reflect"
	"testing"
)

func TestEertreeOnlinePalindromesAndCounts(t *testing.T) {
	tree := NewEertree()
	for _, value := range []byte("ababa") {
		tree.Append(value)
	}
	if got := tree.DistinctCount(); got != 5 {
		t.Fatalf("DistinctCount() = %d, want 5", got)
	}
	if start, length := tree.LongestSuffix(); start != 0 || length != 5 {
		t.Fatalf("LongestSuffix() = (%d, %d), want (0, 5)", start, length)
	}
	if start, length := tree.Longest(); start != 0 || length != 5 {
		t.Fatalf("Longest() = (%d, %d), want (0, 5)", start, length)
	}
	want := []Palindrome{
		{Text: "a", Start: 0, Length: 1, Occurrences: 3},
		{Text: "b", Start: 1, Length: 1, Occurrences: 2},
		{Text: "aba", Start: 0, Length: 3, Occurrences: 2},
		{Text: "bab", Start: 1, Length: 3, Occurrences: 1},
		{Text: "ababa", Start: 0, Length: 5, Occurrences: 1},
	}
	if got := tree.Palindromes(); !reflect.DeepEqual(got, want) {
		t.Fatalf("Palindromes() = %#v, want %#v", got, want)
	}
}

func TestEertreeAgainstNaiveExhaustive(t *testing.T) {
	word := func(code, length int) string {
		bytes := make([]byte, length)
		for i := range bytes {
			bytes[i] = byte(code % 3)
			code /= 3
		}
		return string(bytes)
	}
	isPalindrome := func(value string) bool {
		for left, right := 0, len(value)-1; left < right; left, right = left+1, right-1 {
			if value[left] != value[right] {
				return false
			}
		}
		return true
	}
	naive := func(text string) (map[string]int, int, int, int, int) {
		counts := make(map[string]int)
		longestSuffixStart, longestSuffixLength := len(text), 0
		longestStart, longestLength := 0, 0
		for start := 0; start < len(text); start++ {
			for end := start + 1; end <= len(text); end++ {
				candidate := text[start:end]
				if !isPalindrome(candidate) {
					continue
				}
				counts[candidate]++
				length := end - start
				if end == len(text) && length > longestSuffixLength {
					longestSuffixStart, longestSuffixLength = start, length
				}
				if length > longestLength || length == longestLength && start < longestStart {
					longestStart, longestLength = start, length
				}
			}
		}
		return counts, longestSuffixStart, longestSuffixLength, longestStart, longestLength
	}

	for textLength, textCount := 0, 1; textLength <= 7; textLength, textCount = textLength+1, textCount*3 {
		for textCode := 0; textCode < textCount; textCode++ {
			text := word(textCode, textLength)
			tree := NewEertree()
			for position := 0; position < len(text); position++ {
				previousCount := tree.DistinctCount()
				added := tree.Append(text[position])
				counts, _, _, _, _ := naive(text[:position+1])
				if got := tree.DistinctCount(); got != len(counts) {
					t.Fatalf("text=%v prefix=%v distinct=%d, want %d", []byte(text), []byte(text[:position+1]), got, len(counts))
				}
				if added != (len(counts) > previousCount) {
					t.Fatalf("text=%v prefix=%v Append added=%v, distinct count changed from %d to %d", []byte(text), []byte(text[:position+1]), added, previousCount, len(counts))
				}
				actual := tree.Palindromes()
				if len(actual) != len(counts) {
					t.Fatalf("text=%v prefix=%v returned %d palindromes, want %d", []byte(text), []byte(text[:position+1]), len(actual), len(counts))
				}
				for _, palindrome := range actual {
					if counts[palindrome.Text] != palindrome.Occurrences {
						t.Fatalf("text=%v prefix=%v palindrome=%v occurrences=%d, want %d", []byte(text), []byte(text[:position+1]), []byte(palindrome.Text), palindrome.Occurrences, counts[palindrome.Text])
					}
				}
				_, wantSuffixStart, wantSuffixLength, wantLongestStart, wantLongestLength := naive(text[:position+1])
				if start, length := tree.LongestSuffix(); start != wantSuffixStart || length != wantSuffixLength {
					t.Fatalf("text=%v prefix=%v LongestSuffix() = (%d, %d), want (%d, %d)", []byte(text), []byte(text[:position+1]), start, length, wantSuffixStart, wantSuffixLength)
				}
				if start, length := tree.Longest(); start != wantLongestStart || length != wantLongestLength {
					t.Fatalf("text=%v prefix=%v Longest() = (%d, %d), want (%d, %d)", []byte(text), []byte(text[:position+1]), start, length, wantLongestStart, wantLongestLength)
				}
			}
			if textLength == 0 && tree.DistinctCount() != 0 {
				t.Fatalf("empty text produced %d palindromes", tree.DistinctCount())
			}
		}
	}
}
