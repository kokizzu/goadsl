package algorithms

import (
	"fmt"
	"slices"
	"testing"
)

const bitwiseConvolutionBenchmarkChecksumMod uint64 = 1_000_000_007

var bitwiseConvolutionBenchmarkSink []uint32

type bitwiseConvolutionBenchmarkSpec struct {
	name     string
	kind     bitwiseConvolutionKind
	convolve func([]uint32, []uint32) ([]uint32, error)
}

var bitwiseConvolutionBenchmarkSpecs = []bitwiseConvolutionBenchmarkSpec{
	{name: "XOR", kind: bitwiseXOR, convolve: XORConvolve998244353},
	{name: "OR", kind: bitwiseOR, convolve: ORConvolve998244353},
	{name: "AND", kind: bitwiseAND, convolve: ANDConvolve998244353},
}

func bitwiseConvolutionBenchmarkSplitMix64(state *uint64) uint64 {
	*state += 0x9e3779b97f4a7c15
	value := *state
	value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
	value = (value ^ (value >> 27)) * 0x94d049bb133111eb
	return value ^ (value >> 31)
}

func bitwiseConvolutionBenchmarkInputs(size int) ([]uint32, []uint32) {
	left := make([]uint32, size)
	right := make([]uint32, size)
	state := uint64(20261208)
	for index := range left {
		left[index] = uint32(bitwiseConvolutionBenchmarkSplitMix64(&state) % uint64(NTT998244353Mod))
		right[index] = uint32(bitwiseConvolutionBenchmarkSplitMix64(&state) % uint64(NTT998244353Mod))
	}
	return left, right
}

func bitwiseConvolutionBenchmarkChecksum(values []uint32) uint64 {
	var checksum uint64
	for index, value := range values {
		checksum = (checksum + uint64(index+1)*uint64(value)) % bitwiseConvolutionBenchmarkChecksumMod
	}
	return checksum
}

func verifyBitwiseConvolutionBenchmarkFixture(t testing.TB, size int, spec bitwiseConvolutionBenchmarkSpec, left, right, result []uint32) {
	t.Helper()
	if len(result) != size {
		t.Fatalf("output length = %d, want %d", len(result), size)
	}
	if size <= 1024 {
		want := quadraticBitwiseConvolve998244353(left, right, spec.kind)
		if !slices.Equal(result, want) {
			t.Fatalf("%s convolution differs from quadratic reference at size %d", spec.name, size)
		}
		return
	}
	transformedLeft := slices.Clone(left)
	transformedRight := slices.Clone(right)
	transformedResult := slices.Clone(result)
	bitwiseConvolutionTransform998244353(transformedLeft, spec.kind, false)
	bitwiseConvolutionTransform998244353(transformedRight, spec.kind, false)
	bitwiseConvolutionTransform998244353(transformedResult, spec.kind, false)
	for index := range result {
		want := ntt998244353Multiply(transformedLeft[index], transformedRight[index])
		if transformedResult[index] != want {
			t.Fatalf("%s transformed coefficient %d = %d, want %d", spec.name, index, transformedResult[index], want)
		}
	}
}

func TestBitwiseConvolutionBenchmarkFixtures(t *testing.T) {
	wantChecksums := map[string]uint64{
		"256/XOR":   65629163,
		"256/OR":    896705339,
		"256/AND":   677929412,
		"1024/XOR":  406789996,
		"1024/OR":   564429145,
		"1024/AND":  481093146,
		"32768/XOR": 56792570,
		"32768/OR":  417886250,
		"32768/AND": 198763499,
	}
	wantProbes := map[string]uint32{
		"256/XOR":   197901961,
		"256/OR":    892101276,
		"256/AND":   933669876,
		"1024/XOR":  295827621,
		"1024/OR":   242647537,
		"1024/AND":  188619939,
		"32768/XOR": 992279831,
		"32768/OR":  737692282,
		"32768/AND": 506786979,
	}
	for _, size := range []int{256, 1024, 32768} {
		left, right := bitwiseConvolutionBenchmarkInputs(size)
		for _, spec := range bitwiseConvolutionBenchmarkSpecs {
			t.Run(fmt.Sprintf("N=%d/%s", size, spec.name), func(t *testing.T) {
				result, err := spec.convolve(left, right)
				if err != nil {
					t.Fatal(err)
				}
				verifyBitwiseConvolutionBenchmarkFixture(t, size, spec, left, right, result)
				key := fmt.Sprintf("%d/%s", size, spec.name)
				if got := bitwiseConvolutionBenchmarkChecksum(result); got != wantChecksums[key] {
					t.Fatalf("checksum = %d, want %d", got, wantChecksums[key])
				}
				if got := result[len(result)/2]; got != wantProbes[key] {
					t.Fatalf("probe = %d, want %d", got, wantProbes[key])
				}
			})
		}
	}
}

func BenchmarkBitwiseConvolution(b *testing.B) {
	for _, size := range []int{256, 1024, 32768} {
		left, right := bitwiseConvolutionBenchmarkInputs(size)
		for _, spec := range bitwiseConvolutionBenchmarkSpecs {
			fastResult, err := spec.convolve(left, right)
			if err != nil {
				b.Fatal(err)
			}
			verifyBitwiseConvolutionBenchmarkFixture(b, size, spec, left, right, fastResult)

			if size <= 1024 {
				naiveResult := quadraticBitwiseConvolve998244353(left, right, spec.kind)
				if !slices.Equal(naiveResult, fastResult) {
					b.Fatalf("%s quadratic convolution differs from transform at size %d", spec.name, size)
				}
				b.Run(fmt.Sprintf("N=%d/%s/Naive", size, spec.name), func(b *testing.B) {
					b.ReportAllocs()
					b.ResetTimer()
					for range b.N {
						bitwiseConvolutionBenchmarkSink = quadraticBitwiseConvolve998244353(left, right, spec.kind)
					}
				})
			}

			b.Run(fmt.Sprintf("N=%d/%s/Fast", size, spec.name), func(b *testing.B) {
				b.ReportAllocs()
				b.ResetTimer()
				for range b.N {
					result, err := spec.convolve(left, right)
					if err != nil {
						b.Fatal(err)
					}
					bitwiseConvolutionBenchmarkSink = result
				}
			})
		}
	}
}
