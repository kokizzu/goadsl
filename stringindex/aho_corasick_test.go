package stringindex

import (
	"errors"
	"math/rand"
	"sort"
	"testing"
)

func TestAhoCorasickOverlapsSuffixesDuplicatesAndByteOffsets(t *testing.T) {
	patterns := []AhoPattern[int]{
		{Text: "he", Value: 10},
		{Text: "she", Value: 20},
		{Text: "his", Value: 30},
		{Text: "hers", Value: 40},
		{Text: "he", Value: 50},
		{Text: "é", Value: 60},
	}
	automaton, err := NewAhoCorasick(patterns)
	if err != nil {
		t.Fatal(err)
	}

	got := automaton.FindAll("ushers café")
	want := []AhoMatch[int]{
		{PatternID: 1, Pattern: "she", Value: 20, Start: 1, End: 4},
		{PatternID: 0, Pattern: "he", Value: 10, Start: 2, End: 4},
		{PatternID: 4, Pattern: "he", Value: 50, Start: 2, End: 4},
		{PatternID: 3, Pattern: "hers", Value: 40, Start: 2, End: 6},
		{PatternID: 5, Pattern: "é", Value: 60, Start: 10, End: 12},
	}
	if len(got) != len(want) {
		t.Fatalf("FindAll() returned %d matches, want %d: %+v", len(got), len(want), got)
	}
	for i := range want {
		if got[i] != want[i] {
			t.Errorf("match %d = %+v, want %+v", i, got[i], want[i])
		}
	}
}

func TestAhoCorasickRejectsEmptyPatternsAndHandlesEmptySets(t *testing.T) {
	if _, err := NewAhoCorasick([]AhoPattern[int]{{Text: ""}}); !errors.Is(err, ErrAhoEmptyPattern) {
		t.Fatalf("empty pattern error = %v", err)
	}
	automaton, err := NewAhoCorasick([]AhoPattern[int](nil))
	if err != nil {
		t.Fatal(err)
	}
	if got := automaton.FindAll("anything"); len(got) != 0 {
		t.Fatalf("empty pattern set matched: %+v", got)
	}
	if got := automaton.FindAll(""); len(got) != 0 {
		t.Fatalf("empty input matched: %+v", got)
	}
}

func TestAhoCorasickAgainstNaiveByteMatcher(t *testing.T) {
	rng := rand.New(rand.NewSource(7691))
	for trial := 0; trial < 400; trial++ {
		patterns := make([]AhoPattern[int], 1+rng.Intn(9))
		for i := range patterns {
			length := 1 + rng.Intn(6)
			bytes := make([]byte, length)
			for j := range bytes {
				bytes[j] = byte(rng.Intn(6))
			}
			patterns[i] = AhoPattern[int]{Text: string(bytes), Value: i*17 + trial}
		}
		textBytes := make([]byte, rng.Intn(48))
		for i := range textBytes {
			textBytes[i] = byte(rng.Intn(6))
		}
		text := string(textBytes)
		automaton, err := NewAhoCorasick(patterns)
		if err != nil {
			t.Fatal(err)
		}

		got := automaton.FindAll(text)
		want := make([]AhoMatch[int], 0)
		for end := 1; end <= len(text); end++ {
			for patternID, pattern := range patterns {
				start := end - len(pattern.Text)
				if start >= 0 && text[start:end] == pattern.Text {
					want = append(want, AhoMatch[int]{
						PatternID: patternID,
						Pattern:   pattern.Text,
						Value:     pattern.Value,
						Start:     start,
						End:       end,
					})
				}
			}
		}
		sort.Slice(want, func(i, j int) bool {
			if want[i].End != want[j].End {
				return want[i].End < want[j].End
			}
			if want[i].Start != want[j].Start {
					return want[i].Start < want[j].Start
			}
			return want[i].PatternID < want[j].PatternID
		})
		if len(got) != len(want) {
			t.Fatalf("trial %d returned %d matches, want %d", trial, len(got), len(want))
		}
		for i := range want {
			if got[i] != want[i] {
				t.Fatalf("trial %d text=%v patterns=%+v match %d = %+v, want %+v; got all=%+v want all=%+v", trial, textBytes, patterns, i, got[i], want[i], got, want)
			}
		}
	}
}
