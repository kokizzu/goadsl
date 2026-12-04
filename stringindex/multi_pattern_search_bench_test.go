package stringindex

import (
	"fmt"
	"slices"
	"testing"
)

const (
	multiPatternSearchTextSize = 1 << 18
	multiPatternSearchCount    = 32
	multiPatternSearchLength   = 7
)

var multiPatternSearchBenchmarkSink int

type multiPatternSearchFixture struct {
	text      string
	patterns  []AhoPattern[int]
	aho       *AhoCorasick[int]
	kmp       []*KMP
	byPattern [][]int
}

func multiPatternSearchPattern(id int) []byte {
	pattern := []byte{'A', 'B', 'C', 'D'}
	for _, shift := range []int{4, 2, 0} {
		pattern = append(pattern, 'A'+byte((id>>shift)&3))
	}
	return pattern
}

func multiPatternSearchPatterns() []AhoPattern[int] {
	patterns := make([]AhoPattern[int], multiPatternSearchCount)
	for id := range patterns {
		patterns[id] = AhoPattern[int]{Text: string(multiPatternSearchPattern(id)), Value: id}
	}
	return patterns
}

func newMultiPatternSearchFixture() multiPatternSearchFixture {
	textBytes := make([]byte, multiPatternSearchTextSize)
	state := uint64(20261206)
	for index := range textBytes {
		state += 0x9e3779b97f4a7c15
		value := state
		value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
		value = (value ^ (value >> 27)) * 0x94d049bb133111eb
		textBytes[index] = 'A' + byte(value&3)
	}

	patterns := multiPatternSearchPatterns()
	matchers := make([]*KMP, multiPatternSearchCount)
	for id := range patterns {
		matchers[id] = NewKMP(patterns[id].Text)
		start := id*(len(textBytes)/multiPatternSearchCount) + 100
		copy(textBytes[start:], patterns[id].Text)
	}

	automaton, err := NewAhoCorasick(patterns)
	if err != nil {
		panic(err)
	}
	text := string(textBytes)
	byPattern := make([][]int, len(patterns))
	for _, match := range automaton.FindAll(text) {
		if match.PatternID < 0 || match.PatternID >= len(patterns) {
			panic(fmt.Sprintf("Aho-Corasick returned invalid pattern ID %d", match.PatternID))
		}
		pattern := patterns[match.PatternID]
		if match.Value != pattern.Value || match.Pattern != pattern.Text || match.End-match.Start != len(pattern.Text) || text[match.Start:match.End] != pattern.Text {
			panic(fmt.Sprintf("Aho-Corasick returned invalid match %+v", match))
		}
		byPattern[match.PatternID] = append(byPattern[match.PatternID], match.Start)
	}
	for id, matcher := range matchers {
		if got := matcher.FindAll(text); !slices.Equal(got, byPattern[id]) {
			panic(fmt.Sprintf("repeated KMP for pattern %d returned %v, want %v", id, got, byPattern[id]))
		}
	}

	return multiPatternSearchFixture{text: text, patterns: patterns, aho: automaton, kmp: matchers, byPattern: byPattern}
}

func TestMultiPatternSearchComparisonFixture(t *testing.T) {
	fixture := newMultiPatternSearchFixture()
	total := 0
	for id, matches := range fixture.byPattern {
		total += len(matches)
		if len(matches) == 0 {
			t.Errorf("pattern %d was absent from the fixture", id)
		}
		naive := make([]int, 0)
		pattern := fixture.patterns[id].Text
		for start := 0; start+len(pattern) <= len(fixture.text); start++ {
			if fixture.text[start:start+len(pattern)] == pattern {
				naive = append(naive, start)
			}
		}
		if !slices.Equal(matches, naive) {
			t.Fatalf("pattern %d Aho-Corasick offsets %v differ from naive offsets %v", id, matches, naive)
		}
	}
	if total < multiPatternSearchCount {
		t.Fatalf("fixture has only %d matches; expected at least one inserted match per pattern", total)
	}
	if total != 538 {
		t.Fatalf("fixture has %d matches, want the shared Go/Goose count 538", total)
	}
	if got := multiPatternSearchChecksum(fixture.byPattern); got != 2138320314 {
		t.Fatalf("fixture match checksum = %d, want shared Go/Goose checksum 2138320314", got)
	}
}

func multiPatternSearchChecksum(byPattern [][]int) int64 {
	var checksum int64
	for id, starts := range byPattern {
		for _, start := range starts {
			checksum += int64(id*(multiPatternSearchTextSize+1) + start)
		}
	}
	return checksum
}

func multiPatternAhoQueryCount(text string) int {
	patterns := multiPatternSearchPatterns()
	automaton, err := NewAhoCorasick(patterns)
	if err != nil {
		panic(err)
	}
	return len(automaton.FindAll(text))
}

func multiPatternRepeatedKMPQueryCount(text string) int {
	matches := 0
	for _, pattern := range multiPatternSearchPatterns() {
		matches += len(NewKMP(pattern.Text).FindAll(text))
	}
	return matches
}

func BenchmarkMultiPatternSearchComparison(b *testing.B) {
	fixture := newMultiPatternSearchFixture()
	matchCount := len(fixture.aho.FindAll(fixture.text))
	matchChecksum := multiPatternSearchChecksum(fixture.byPattern)
	if got := multiPatternAhoQueryCount(fixture.text); got != matchCount {
		b.Fatalf("Aho-Corasick build+search returned %d matches, want %d", got, matchCount)
	}
	if got := multiPatternRepeatedKMPQueryCount(fixture.text); got != matchCount {
		b.Fatalf("repeated KMP build+search returned %d matches, want %d", got, matchCount)
	}
	b.Run(fmt.Sprintf("Aho_Corasick/N=%d_Q=%d_M=%d_matches=%d_sum=%d", len(fixture.text), len(fixture.patterns), len(fixture.patterns[0].Text), matchCount, matchChecksum), func(b *testing.B) {
		b.ReportAllocs()
		b.ResetTimer()
		for range b.N {
			multiPatternSearchBenchmarkSink = multiPatternAhoQueryCount(fixture.text)
		}
	})
	b.Run(fmt.Sprintf("Repeated_KMP/N=%d_Q=%d_M=%d_matches=%d_sum=%d", len(fixture.text), len(fixture.patterns), len(fixture.patterns[0].Text), matchCount, matchChecksum), func(b *testing.B) {
		b.ReportAllocs()
		b.ResetTimer()
		for range b.N {
			multiPatternSearchBenchmarkSink = multiPatternRepeatedKMPQueryCount(fixture.text)
		}
	})
}
