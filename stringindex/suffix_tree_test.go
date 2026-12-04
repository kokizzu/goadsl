package stringindex

import (
	"reflect"
	"sort"
	"testing"
)

func TestSuffixTreeBananaAndBoundaries(t *testing.T) {
	input := []byte("banana")
	index := NewSuffixTree(input)
	input[0] = 'x'
	if index.Len() != 6 || !index.Contains([]byte("ana")) || index.Contains([]byte("bananas")) {
		t.Fatalf("unexpected suffix-tree length or membership")
	}
	if got := index.Count([]byte("ana")); got != 2 {
		t.Fatalf("Count(ana) = %d, want 2", got)
	}
	got, want := index.Occurrences([]byte("ana")), []int{1, 3}
	sort.Ints(got)
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("Occurrences(ana) = %v, want %v", got, want)
	}
	if start, length, ok := index.LongestRepeatedSubstring(); !ok || start != 1 || length != 3 {
		t.Fatalf("LongestRepeatedSubstring() = (%d, %d, %v), want (1, 3, true)", start, length, ok)
	}
	if !index.Contains(nil) || index.Count(nil) != 7 {
		t.Fatalf("empty pattern should match all seven byte boundaries")
	}
	if got, want := index.Occurrences(nil), []int{0, 1, 2, 3, 4, 5, 6}; !reflect.DeepEqual(got, want) {
		t.Fatalf("Occurrences(empty) = %v, want %v", got, want)
	}
}

func TestSuffixTreeEmptyAndHighBytes(t *testing.T) {
	var zero SuffixTree
	if zero.Len() != 0 || !zero.Contains(nil) || zero.Count(nil) != 1 || zero.Contains([]byte{0}) {
		t.Fatalf("zero-value suffix tree has inconsistent empty-text behavior")
	}
	empty := NewSuffixTree(nil)
	if empty.Len() != 0 || !empty.Contains(nil) || empty.Count(nil) != 1 {
		t.Fatalf("empty suffix tree has inconsistent empty-pattern behavior")
	}
	if start, length, ok := empty.LongestRepeatedSubstring(); ok || start != -1 || length != 0 {
		t.Fatalf("empty LongestRepeatedSubstring() = (%d, %d, %v)", start, length, ok)
	}
	text := []byte{255, 0, 128, 255, 0, 128}
	index := NewSuffixTree(text)
	pattern := []byte{255, 0}
	got, want := index.Occurrences(pattern), []int{0, 3}
	sort.Ints(got)
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("high-byte Occurrences(%v) = %v, want %v", pattern, got, want)
	}
	if start, length, ok := index.LongestRepeatedSubstring(); !ok || start != 0 || length != 3 {
		t.Fatalf("high-byte LongestRepeatedSubstring() = (%d, %d, %v), want (0, 3, true)", start, length, ok)
	}
}

func TestSuffixTreeAgainstNaiveExhaustive(t *testing.T) {
	equalInts := func(got, want []int) bool {
		if len(got) != len(want) {
			return false
		}
		for position := range got {
			if got[position] != want[position] {
				return false
			}
		}
		return true
	}
	word := func(code, length int) []byte {
		result := make([]byte, length)
		for position := range result {
			result[position] = byte(code % 3)
			code /= 3
		}
		return result
	}
	naiveOccurrences := func(text, pattern []byte) []int {
		if len(pattern) == 0 {
			positions := make([]int, len(text)+1)
			for position := range positions {
				positions[position] = position
			}
			return positions
		}
		positions := make([]int, 0)
		for start := 0; start+len(pattern) <= len(text); start++ {
			if reflect.DeepEqual(text[start:start+len(pattern)], pattern) {
				positions = append(positions, start)
			}
		}
		return positions
	}
	naiveLongestRepeated := func(text []byte) (int, int, bool) {
		counts := make(map[string]int)
		first := make(map[string]int)
		for start := range text {
			for end := start + 1; end <= len(text); end++ {
				value := string(text[start:end])
				counts[value]++
				if _, exists := first[value]; !exists {
					first[value] = start
				}
			}
		}
		bestStart, bestLength := -1, 0
		for value, count := range counts {
			if count >= 2 && (len(value) > bestLength || len(value) == bestLength && first[value] < bestStart) {
				bestStart, bestLength = first[value], len(value)
			}
		}
		return bestStart, bestLength, bestLength > 0
	}

	for textLength, textCount := 0, 1; textLength <= 6; textLength, textCount = textLength+1, textCount*3 {
		for textCode := 0; textCode < textCount; textCode++ {
			text := word(textCode, textLength)
			index := NewSuffixTree(text)
			if index.Len() != len(text) {
				t.Fatalf("text=%v Len() = %d, want %d", text, index.Len(), len(text))
			}
			wantStart, wantLength, wantRepeated := naiveLongestRepeated(text)
			if start, length, ok := index.LongestRepeatedSubstring(); start != wantStart || length != wantLength || ok != wantRepeated {
				t.Fatalf("text=%v LongestRepeatedSubstring() = (%d, %d, %v), want (%d, %d, %v)", text, start, length, ok, wantStart, wantLength, wantRepeated)
			}
			for patternLength := 0; patternLength <= 4; patternLength++ {
				patternCount := 1
				for range patternLength {
					patternCount *= 3
				}
				for patternCode := 0; patternCode < patternCount; patternCode++ {
					pattern := word(patternCode, patternLength)
					want := naiveOccurrences(text, pattern)
					got := index.Occurrences(pattern)
					sort.Ints(got)
					if !equalInts(got, want) {
						t.Fatalf("text=%v pattern=%v occurrences=%v, want %v", text, pattern, got, want)
					}
					if got := index.Count(pattern); got != len(want) || index.Contains(pattern) != (len(want) > 0) {
						t.Fatalf("text=%v pattern=%v count/membership mismatch: count=%d present=%v want=%d", text, pattern, got, index.Contains(pattern), len(want))
					}
				}
			}
		}
	}
}
