package stringindex

import (
	"fmt"
	"slices"
	"testing"
)

const suffixArrayBenchmarkSize = 1 << 18

var suffixArrayBenchmarkSink int

func suffixArrayBenchmarkInput() []byte {
	text := make([]byte, suffixArrayBenchmarkSize)
	state := uint64(20261204)
	for index := range text {
		state += 0x9e3779b97f4a7c15
		value := state
		value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
		value = (value ^ (value >> 27)) * 0x94d049bb133111eb
		text[index] = byte((value ^ (value >> 31)) >> 56)
	}
	return text
}

func BenchmarkSuffixArrayConstruction(b *testing.B) {
	text := suffixArrayBenchmarkInput()
	want := NewSuffixArray(text)
	for _, method := range []struct {
		name  string
		build func() int
	}{
		{name: "SA-IS", build: func() int {
			index := NewSuffixArray(text)
			return index.suffixes[0] ^ index.lcp[len(index.lcp)/2]
		}},
		{name: "Prefix_doubling", build: func() int {
			data := append([]byte(nil), text...)
			suffixes := suffixArrayPrefixDoubling(data)
			lcp := suffixArrayLCP(data, suffixes)
			return suffixes[0] ^ lcp[len(lcp)/2]
		}},
	} {
		b.Run(fmt.Sprintf("%s_N=%d", method.name, len(text)), func(b *testing.B) {
			if method.build() != want.suffixes[0]^want.lcp[len(want.lcp)/2] {
				b.Fatal("constructor returned a different suffix-array checksum")
			}
			if method.name == "Prefix_doubling" {
				suffixes := suffixArrayPrefixDoubling(text)
				if !slices.Equal(suffixes, want.suffixes) || !slices.Equal(suffixArrayLCP(text, suffixes), want.lcp) {
					b.Fatal("prefix-doubling baseline disagrees with SA-IS")
				}
			}
			b.ReportAllocs()
			b.ResetTimer()
			for iteration := 0; iteration < b.N; iteration++ {
				suffixArrayBenchmarkSink = method.build()
			}
		})
	}
}
