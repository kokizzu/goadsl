package stringindex

import (
	"slices"
	"testing"
)

func TestBoyerMooreFindAll(t *testing.T) {
	tests := []struct {
		text, pattern string
		want          []int
	}{
		{"HERE IS A SIMPLE EXAMPLE", "EXAMPLE", []int{17}},
		{"ABABABA", "ABA", []int{0, 2, 4}},
		{"aaaaaa", "aaa", []int{0, 1, 2, 3}},
		{"abc", "longer", nil},
		{"abc", "", []int{0, 1, 2, 3}},
		{"", "", []int{0}},
		{"\x00\xff\x00\xff", "\xff\x00", []int{1}},
		{"mississippi", "issi", []int{1, 4}},
	}
	for _, test := range tests {
		t.Run(test.pattern, func(t *testing.T) {
			if got := BoyerMooreAll(test.text, test.pattern); !slices.Equal(got, test.want) {
				t.Fatalf("BoyerMooreAll(%q, %q) = %v, want %v", test.text, test.pattern, got, test.want)
			}
		})
	}
}

func TestBoyerMooreMatcherCanBeReused(t *testing.T) {
	matcher := NewBoyerMoore("aba")
	for text, want := range map[string][]int{
		"ababa":  {0, 2},
		"xxxaba": {3},
		"xxxx":   nil,
	} {
		if got := matcher.FindAll(text); !slices.Equal(got, want) {
			t.Fatalf("FindAll(%q) = %v, want %v", text, got, want)
		}
	}
}

func TestBoyerMooreAgainstNaiveExhaustive(t *testing.T) {
	word := func(code, length int) string {
		bytes := make([]byte, length)
		for i := range bytes {
			bytes[i] = byte(code % 3)
			code /= 3
		}
		return string(bytes)
	}
	naive := func(text, pattern string) []int {
		matches := make([]int, 0)
		if len(pattern) == 0 {
			for i := 0; i <= len(text); i++ {
				matches = append(matches, i)
			}
			return matches
		}
		for start := 0; start+len(pattern) <= len(text); start++ {
			if text[start:start+len(pattern)] == pattern {
				matches = append(matches, start)
			}
		}
		return matches
	}
	count := func(length int) int {
		result := 1
		for range length {
			result *= 3
		}
		return result
	}

	for textLength := 0; textLength <= 6; textLength++ {
		for textCode := 0; textCode < count(textLength); textCode++ {
			text := word(textCode, textLength)
			for patternLength := 0; patternLength <= 4; patternLength++ {
				for patternCode := 0; patternCode < count(patternLength); patternCode++ {
					pattern := word(patternCode, patternLength)
					got, want := BoyerMooreAll(text, pattern), naive(text, pattern)
					if !slices.Equal(got, want) {
						t.Fatalf("text=%v pattern=%v: got %v, want %v", []byte(text), []byte(pattern), got, want)
					}
				}
			}
		}
	}
}
