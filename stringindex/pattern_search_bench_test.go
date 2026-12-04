package stringindex

import (
	"fmt"
	"slices"
	"testing"
)

const (
	patternSearchRandomTextSize   = 1 << 18
	patternSearchPeriodicTextSize = 1 << 15
)

var patternSearchBenchmarkSink int

type patternSearchBenchmarkFixture struct {
	name    string
	text    []byte
	pattern []byte
	want    []int
}

func patternSearchBenchmarkFixtures() []patternSearchBenchmarkFixture {
	text := make([]byte, patternSearchRandomTextSize)
	state := uint64(20261205)
	for index := range text {
		state += 0x9e3779b97f4a7c15
		value := state
		value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
		value = (value ^ (value >> 27)) * 0x94d049bb133111eb
		text[index] = byte((value ^ (value >> 31)) >> 56)
	}

	pattern := []byte("goadsl-search-hit")
	positions := []int{1 << 16, 3 << 16}
	for _, start := range positions {
		copy(text[start:], pattern)
	}
	want := append([]int(nil), positions...)

	periodicText := make([]byte, patternSearchPeriodicTextSize)
	for index := range periodicText {
		periodicText[index] = 'a'
	}
	periodicPattern := make([]byte, 64)
	for index := range periodicPattern {
		periodicPattern[index] = 'a'
	}
	periodicWant := make([]int, len(periodicText)-len(periodicPattern)+1)
	for index := range periodicWant {
		periodicWant[index] = index
	}

	return []patternSearchBenchmarkFixture{
		{name: "Random_bytes", text: text, pattern: pattern, want: want},
		{name: "Periodic_overlapping", text: periodicText, pattern: periodicPattern, want: periodicWant},
	}
}

func TestPatternSearchBenchmarkFixturesAgree(t *testing.T) {
	for _, fixture := range patternSearchBenchmarkFixtures() {
		t.Run(fixture.name, func(t *testing.T) {
			text, pattern := string(fixture.text), string(fixture.pattern)
			if got := NewKMP(pattern).FindAll(text); !slices.Equal(got, fixture.want) {
				t.Fatalf("KMP returned %v, want %v", got, fixture.want)
			}
			if got := NewBoyerMoore(pattern).FindAll(text); !slices.Equal(got, fixture.want) {
				t.Fatalf("Boyer-Moore returned %v, want %v", got, fixture.want)
			}
		})
	}
}

func BenchmarkPatternSearchComparison(b *testing.B) {
	for _, fixture := range patternSearchBenchmarkFixtures() {
		text, pattern := string(fixture.text), string(fixture.pattern)
		kmp := NewKMP(pattern)
		boyerMoore := NewBoyerMoore(pattern)
		methods := []struct {
			name   string
			search func() []int
		}{
			{name: "KMP", search: func() []int { return kmp.FindAll(text) }},
			{name: "Boyer_Moore", search: func() []int { return boyerMoore.FindAll(text) }},
		}
		for _, method := range methods {
			method := method
			b.Run(fmt.Sprintf("%s/%s_N=%d_M=%d", fixture.name, method.name, len(text), len(pattern)), func(b *testing.B) {
				if got := method.search(); !slices.Equal(got, fixture.want) {
					b.Fatalf("search returned %v, want %v", got, fixture.want)
				}
				b.ReportAllocs()
				b.ResetTimer()
				for range b.N {
					matches := method.search()
					checksum := len(matches)
					if len(matches) > 0 {
						checksum ^= matches[0] ^ matches[len(matches)-1]
					}
					patternSearchBenchmarkSink = checksum
				}
			})
		}
	}
}
