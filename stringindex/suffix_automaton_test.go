package stringindex

import (
	"bytes"
	"math/rand"
	"testing"
)

func TestSuffixAutomatonBanana(t *testing.T) {
	index := NewSuffixAutomaton([]byte("banana"))
	if index.Len() != 6 {
		t.Fatalf("Len() = %d; want 6", index.Len())
	}
	for _, pattern := range [][]byte{nil, []byte("a"), []byte("ana"), []byte("banana")} {
		if !index.Contains(pattern) {
			t.Fatalf("Contains(%q) = false", pattern)
		}
	}
	for _, pattern := range [][]byte{[]byte("bananas"), []byte("nab"), []byte{0xff}} {
		if index.Contains(pattern) {
			t.Fatalf("Contains(%v) = true", pattern)
		}
	}
	if got, err := index.DistinctSubstrings(); err != nil || got != 15 {
		t.Fatalf("DistinctSubstrings() = %d, %v; want 15, nil", got, err)
	}
	length, textStart, queryStart := index.LongestCommonSubstring([]byte("cabanax"))
	if length != 4 || textStart < 0 || queryStart < 0 ||
		!bytes.Equal([]byte("banana")[textStart:textStart+length], []byte("cabanax")[queryStart:queryStart+length]) {
		t.Fatalf("LongestCommonSubstring() = (%d,%d,%d)", length, textStart, queryStart)
	}
	if length, textStart, queryStart := index.LongestCommonSubstring([]byte("xyz")); length != 0 || textStart != -1 || queryStart != -1 {
		t.Fatalf("no common substring = (%d,%d,%d); want (0,-1,-1)", length, textStart, queryStart)
	}
}

func TestSuffixAutomatonAgainstBruteForce(t *testing.T) {
	rng := rand.New(rand.NewSource(19850731))
	for trial := 0; trial < 300; trial++ {
		text := make([]byte, rng.Intn(55))
		for index := range text {
			text[index] = byte(rng.Intn(8))
		}
		automaton := NewSuffixAutomaton(text)
		wantSubstrings := bruteDistinctByteSubstrings(text)
		if got, err := automaton.DistinctSubstrings(); err != nil || got != wantSubstrings {
			t.Fatalf("trial %d: DistinctSubstrings() = %d, %v; want %d for %v", trial, got, err, wantSubstrings, text)
		}
		for query := 0; query < 24; query++ {
			pattern := make([]byte, rng.Intn(10))
			for position := range pattern {
				pattern[position] = byte(rng.Intn(8))
			}
			if got, want := automaton.Contains(pattern), bytes.Contains(text, pattern); got != want {
				t.Fatalf("trial %d: Contains(%v) = %v; want %v in %v", trial, pattern, got, want, text)
			}
			other := make([]byte, rng.Intn(55))
			for position := range other {
				other[position] = byte(rng.Intn(8))
			}
			gotLength, gotTextStart, gotOtherStart := automaton.LongestCommonSubstring(other)
			wantLength, _, _ := bruteLongestCommonByteSubstring(text, other)
			if gotLength != wantLength {
				t.Fatalf("trial %d: LongestCommonSubstring length = %d; want %d for %v and %v", trial, gotLength, wantLength, text, other)
			}
			if gotLength == 0 {
				if gotTextStart != -1 || gotOtherStart != -1 {
					t.Fatalf("trial %d: empty common substring offsets = %d, %d", trial, gotTextStart, gotOtherStart)
				}
			} else if gotTextStart < 0 || gotOtherStart < 0 || gotTextStart+gotLength > len(text) || gotOtherStart+gotLength > len(other) ||
				!bytes.Equal(text[gotTextStart:gotTextStart+gotLength], other[gotOtherStart:gotOtherStart+gotLength]) {
				t.Fatalf("trial %d: invalid common substring offsets (%d,%d) length %d", trial, gotTextStart, gotOtherStart, gotLength)
			}
		}
	}
}

func TestSuffixAutomatonCopiesAndBinaryBytes(t *testing.T) {
	text := []byte{0xff, 0, 0x80, 0x7f, 0xff, 0x80}
	index := NewSuffixAutomaton(text)
	text[0] = 1
	if !index.Contains([]byte{0xff, 0, 0x80}) || index.Contains([]byte{1, 0, 0x80}) {
		t.Fatal("suffix automaton did not preserve its input copy")
	}
	if got, err := index.DistinctSubstrings(); err != nil || got != bruteDistinctByteSubstrings([]byte{0xff, 0, 0x80, 0x7f, 0xff, 0x80}) {
		t.Fatalf("binary distinct count = %d, %v", got, err)
	}
	empty := NewSuffixAutomaton(nil)
	if empty.Len() != 0 || !empty.Contains(nil) || empty.Contains([]byte{0}) {
		t.Fatal("empty automaton membership results are incorrect")
	}
	if got, err := empty.DistinctSubstrings(); err != nil || got != 0 {
		t.Fatalf("empty distinct count = %d, %v", got, err)
	}
}

func bruteDistinctByteSubstrings(text []byte) uint64 {
	seen := make(map[string]struct{})
	for start := range text {
		for end := start + 1; end <= len(text); end++ {
			seen[string(text[start:end])] = struct{}{}
		}
	}
	return uint64(len(seen))
}

func bruteLongestCommonByteSubstring(first, second []byte) (length, firstStart, secondStart int) {
	firstStart, secondStart = -1, -1
	for i := range first {
		for j := range second {
			matched := 0
			for i+matched < len(first) && j+matched < len(second) && first[i+matched] == second[j+matched] {
				matched++
			}
			if matched > length {
				length, firstStart, secondStart = matched, i, j
			}
		}
	}
	return length, firstStart, secondStart
}
