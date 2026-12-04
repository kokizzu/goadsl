package stringindex

import (
	"bytes"
	"math/rand"
	"slices"
	"sort"
	"testing"
)

func TestFMIndexBananaAndSampleRates(t *testing.T) {
	text := []byte("banana")
	for _, sampleRate := range []int{1, 2, 3, 5, 64} {
		index, err := NewFMIndex(text, sampleRate)
		if err != nil {
			t.Fatalf("NewFMIndex(rate=%d): %v", sampleRate, err)
		}
		if index.Len() != len(text) || index.Count([]byte("ana")) != 2 || index.Count([]byte("banana")) != 1 || index.Count([]byte("nanas")) != 0 {
			t.Fatalf("rate %d returned incorrect length or counts", sampleRate)
		}
		wantSamples := len(text)/sampleRate + 1
		if index.sampledRows.Ones() != wantSamples || len(index.sampledOffsets) != wantSamples {
			t.Fatalf("rate %d retained %d sampled offsets and %d sample bits; want %d", sampleRate, len(index.sampledOffsets), index.sampledRows.Ones(), wantSamples)
		}
		if got, want := index.Locate([]byte("ana")), []int{3, 1}; !slices.Equal(got, want) {
			t.Fatalf("rate %d Locate(ana) = %v; want suffix order %v", sampleRate, got, want)
		}
		if got := index.Count(nil); got != len(text)+1 {
			t.Fatalf("rate %d Count(empty) = %d; want %d text boundaries", sampleRate, got, len(text)+1)
		}
		if got := index.Locate(nil); len(got) != len(text)+1 {
			t.Fatalf("rate %d Locate(empty) returned %v", sampleRate, got)
		} else {
			sort.Ints(got)
			if !slices.Equal(got, []int{0, 1, 2, 3, 4, 5, 6}) {
				t.Fatalf("rate %d empty locations = %v", sampleRate, got)
			}
		}
	}
}

func TestFMIndexRandomBinaryTextsAgainstBruteForce(t *testing.T) {
	rng := rand.New(rand.NewSource(20261204))
	for trial := 0; trial < 300; trial++ {
		text := make([]byte, rng.Intn(90))
		for position := range text {
			text[position] = byte(rng.Intn(256))
		}
		original := bytes.Clone(text)
		index, err := NewFMIndex(text, 1+rng.Intn(17))
		if err != nil {
			t.Fatalf("trial %d: NewFMIndex: %v", trial, err)
		}
		for query := 0; query < 30; query++ {
			pattern := make([]byte, rng.Intn(9))
			for position := range pattern {
				pattern[position] = byte(rng.Intn(256))
			}
			want := make([]int, 0)
			if len(pattern) == 0 {
				for offset := 0; offset <= len(original); offset++ {
					want = append(want, offset)
				}
			} else {
				for offset := 0; offset+len(pattern) <= len(original); offset++ {
					if bytes.Equal(original[offset:offset+len(pattern)], pattern) {
						want = append(want, offset)
					}
				}
			}
			got := index.Locate(pattern)
			if index.Count(pattern) != len(want) || len(got) != len(want) {
				t.Fatalf("trial %d query %d pattern %v: count=%d locations=%v want %v", trial, query, pattern, index.Count(pattern), got, want)
			}
			sort.Ints(got)
			if !slices.Equal(got, want) {
				t.Fatalf("trial %d query %d pattern %v: locations=%v want %v", trial, query, pattern, got, want)
			}
		}
	}
}

func TestFMIndexCopiesInputAndRejectsBadSampleRate(t *testing.T) {
	text := []byte{0, 255, 0, 128, 255, 1}
	index, err := NewFMIndex(text, 3)
	if err != nil {
		t.Fatal(err)
	}
	text[0] = 42
	if got, want := index.Count([]byte{0, 255}), 1; got != want {
		t.Fatalf("Count after input mutation = %d; want %d", got, want)
	}
	if _, err := NewFMIndex(nil, 0); err != ErrFMIndexSampleRate {
		t.Fatalf("NewFMIndex with zero sample rate error = %v; want %v", err, ErrFMIndexSampleRate)
	}
	if got := (*FMIndex)(nil).Count([]byte("x")); got != 0 {
		t.Fatalf("nil FMIndex Count = %d; want 0", got)
	}
	if got := (*FMIndex)(nil).Locate(nil); len(got) != 0 {
		t.Fatalf("nil FMIndex Locate = %v; want empty", got)
	}
}

func TestFMIndexEmptyTextAndAllByteValues(t *testing.T) {
	index, err := NewFMIndex(nil, 8)
	if err != nil {
		t.Fatal(err)
	}
	if index.Count(nil) != 1 || !slices.Equal(index.Locate(nil), []int{0}) || index.Count([]byte{0}) != 0 {
		t.Fatal("empty-text FM-index returned incorrect results")
	}

	text := make([]byte, 256)
	for value := range text {
		text[value] = byte(value)
	}
	index, err = NewFMIndex(text, 7)
	if err != nil {
		t.Fatal(err)
	}
	for value := range text {
		pattern := []byte{byte(value)}
		if index.Count(pattern) != 1 {
			t.Fatalf("byte %d count = %d; want 1", value, index.Count(pattern))
		}
	}
}

func TestFMIndexRepetitiveTextAcrossSampleBoundaries(t *testing.T) {
	text := bytes.Repeat([]byte{0}, 257)
	index, err := NewFMIndex(text, 64)
	if err != nil {
		t.Fatal(err)
	}
	if got := index.Count([]byte{0}); got != len(text) {
		t.Fatalf("single-byte count = %d; want %d", got, len(text))
	}
	if got := index.Count([]byte{0, 0}); got != len(text)-1 {
		t.Fatalf("two-byte count = %d; want %d", got, len(text)-1)
	}
	got := index.Locate([]byte{0})
	sort.Ints(got)
	want := make([]int, len(text))
	for offset := range want {
		want[offset] = offset
	}
	if !slices.Equal(got, want) {
		t.Fatalf("single-byte locations = %v; want %v", got, want)
	}
}
