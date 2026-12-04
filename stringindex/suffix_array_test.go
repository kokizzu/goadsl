package stringindex

import (
	"bytes"
	"math/rand"
	"slices"
	"testing"
)

func TestSuffixArrayBanana(t *testing.T) {
	index := NewSuffixArray([]byte("banana"))
	if got, want := index.Suffixes(), []int{5, 3, 1, 0, 4, 2}; !slices.Equal(got, want) {
		t.Fatalf("Suffixes() = %v; want %v", got, want)
	}
	if got, want := index.LCP(), []int{0, 1, 3, 0, 0, 2}; !slices.Equal(got, want) {
		t.Fatalf("LCP() = %v; want %v", got, want)
	}
	if start, end := index.Search([]byte("ana")); start != 1 || end != 3 {
		t.Fatalf("Search(ana) = [%d,%d); want [1,3)", start, end)
	}
	if start, end := index.Search([]byte("nanas")); start != end {
		t.Fatalf("Search(nanas) = [%d,%d); want empty interval", start, end)
	}
	if start, end := index.Search(nil); start != 0 || end != 6 {
		t.Fatalf("Search(empty) = [%d,%d); want [0,6)", start, end)
	}
	if got, start := index.LongestRepeatedSubstring(); !bytes.Equal(got, []byte("ana")) || start != 1 {
		t.Fatalf("LongestRepeatedSubstring() = %q at %d; want ana at 1", got, start)
	}
}

func TestSuffixArrayRandomBinaryTexts(t *testing.T) {
	rng := rand.New(rand.NewSource(19840603))
	for trial := 0; trial < 300; trial++ {
		text := make([]byte, rng.Intn(90))
		for index := range text {
			text[index] = byte(rng.Intn(8))
		}
		index := NewSuffixArray(text)
		wantSuffixes := make([]int, len(text))
		for suffix := range wantSuffixes {
			wantSuffixes[suffix] = suffix
		}
		for i := range wantSuffixes {
			for j := i + 1; j < len(wantSuffixes); j++ {
				if bytes.Compare(text[wantSuffixes[i]:], text[wantSuffixes[j]:]) > 0 {
					wantSuffixes[i], wantSuffixes[j] = wantSuffixes[j], wantSuffixes[i]
				}
			}
		}
		if got := index.Suffixes(); !slices.Equal(got, wantSuffixes) {
			t.Fatalf("trial %d: Suffixes() = %v; want %v for %v", trial, got, wantSuffixes, text)
		}
		wantLCP := make([]int, len(text))
		for rank := 1; rank < len(text); rank++ {
			left, right := wantSuffixes[rank-1], wantSuffixes[rank]
			for left+wantLCP[rank] < len(text) && right+wantLCP[rank] < len(text) && text[left+wantLCP[rank]] == text[right+wantLCP[rank]] {
				wantLCP[rank]++
			}
		}
		if got := index.LCP(); !slices.Equal(got, wantLCP) {
			t.Fatalf("trial %d: LCP() = %v; want %v", trial, got, wantLCP)
		}
		for query := 0; query < 20; query++ {
			pattern := make([]byte, rng.Intn(8))
			for position := range pattern {
				pattern[position] = byte(rng.Intn(8))
			}
			start, end := index.Search(pattern)
			for rank := 0; rank < len(wantSuffixes); rank++ {
				matches := bytes.HasPrefix(text[wantSuffixes[rank]:], pattern)
				if matches != (rank >= start && rank < end) {
					t.Fatalf("trial %d: pattern %v interval [%d,%d) disagrees at suffix rank %d", trial, pattern, start, end, rank)
				}
			}
		}
	}
}

func TestSuffixArraySAISMatchesPrefixDoublingOnLargeAndRepetitiveInputs(t *testing.T) {
	fixtures := [][]byte{
		make([]byte, 1),
		make([]byte, 2),
		make([]byte, 4096),
		make([]byte, 16384),
	}
	for index := range fixtures[2] {
		fixtures[2][index] = byte(index % 3)
	}
	for index := range fixtures[3] {
		fixtures[3][index] = byte((index*131 + index/11*17) & 255)
	}
	rng := rand.New(rand.NewSource(20261204))
	fixtures = append(fixtures, make([]byte, 32768))
	for index := range fixtures[len(fixtures)-1] {
		fixtures[len(fixtures)-1][index] = byte(rng.Intn(4))
	}

	for fixtureIndex, text := range fixtures {
		got := suffixArraySAIS(text)
		want := suffixArrayPrefixDoubling(text)
		if !slices.Equal(got, want) {
			t.Fatalf("fixture %d: SA-IS suffix order differs from prefix doubling", fixtureIndex)
		}
	}
}

func TestSuffixArrayCopiesAndEmptyInput(t *testing.T) {
	input := []byte{1, 0, 1, 0, 1}
	index := NewSuffixArray(input)
	input[0] = 9
	if got, want := index.Suffixes(), []int{3, 1, 4, 2, 0}; !slices.Equal(got, want) {
		t.Fatalf("Suffixes() after source mutation = %v; want %v", got, want)
	}
	suffixes := index.Suffixes()
	suffixes[0] = 99
	if got, want := index.Suffixes(), []int{3, 1, 4, 2, 0}; !slices.Equal(got, want) {
		t.Fatalf("Suffixes() after result mutation = %v; want %v", got, want)
	}
	empty := NewSuffixArray(nil)
	if empty.Len() != 0 || len(empty.Suffixes()) != 0 || len(empty.LCP()) != 0 {
		t.Fatalf("empty suffix array has len %d, suffixes %v, LCP %v", empty.Len(), empty.Suffixes(), empty.LCP())
	}
	if got, start := empty.LongestRepeatedSubstring(); got != nil || start != -1 {
		t.Fatalf("empty longest repeated substring = %v at %d", got, start)
	}
	highBytes := []byte{0xff, 0, 0x80, 0x7f, 0xff, 0x80}
	highIndex := NewSuffixArray(highBytes)
	highSuffixes := highIndex.Suffixes()
	for rank := 1; rank < len(highSuffixes); rank++ {
		if bytes.Compare(highBytes[highSuffixes[rank-1]:], highBytes[highSuffixes[rank]:]) > 0 {
			t.Fatalf("high-byte suffixes are out of order: %v", highSuffixes)
		}
	}
	start, end := highIndex.Search([]byte{0xff, 0x80})
	if end-start != 1 || highSuffixes[start] != 4 {
		t.Fatalf("high-byte search interval = [%d,%d), suffixes %v; want the suffix at 4", start, end, highSuffixes)
	}
}
