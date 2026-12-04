package algorithms

import (
	"fmt"
	"slices"
	"testing"
)

const polynomialConvolutionBenchmarkChecksumMod uint64 = 1_000_000_007

var polynomialConvolutionBenchmarkSink []uint32

func polynomialConvolutionBenchmarkSplitMix64(state *uint64) uint64 {
	*state += 0x9e3779b97f4a7c15
	value := *state
	value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
	value = (value ^ (value >> 27)) * 0x94d049bb133111eb
	return value ^ (value >> 31)
}

func polynomialConvolutionBenchmarkInputs(size int) ([]uint32, []uint32) {
	left := make([]uint32, size)
	right := make([]uint32, size)
	state := uint64(20261207)
	for index := range left {
		left[index] = uint32(polynomialConvolutionBenchmarkSplitMix64(&state) % uint64(NTT998244353Mod))
		right[index] = uint32(polynomialConvolutionBenchmarkSplitMix64(&state) % uint64(NTT998244353Mod))
	}
	return left, right
}

func polynomialConvolutionBenchmarkChecksum(values []uint32) uint64 {
	var checksum uint64
	for index, value := range values {
		checksum = (checksum + uint64(index+1)*uint64(value)) % polynomialConvolutionBenchmarkChecksumMod
	}
	return checksum
}

func polynomialConvolutionBenchmarkEvaluate(values []uint32, point uint32) uint32 {
	result := uint64(0)
	for index := len(values) - 1; index >= 0; index-- {
		result = (result*uint64(point) + uint64(values[index])) % uint64(NTT998244353Mod)
	}
	return uint32(result)
}

func verifyPolynomialConvolutionBenchmarkFixture(t testing.TB, size int, left, right, result []uint32) {
	t.Helper()
	if len(result) != 2*size-1 {
		t.Fatalf("convolution output length = %d, want %d", len(result), 2*size-1)
	}
	if size <= 2048 {
		want := schoolbookConvolve998244353(left, right)
		if !slices.Equal(result, want) {
			t.Fatalf("NTT convolution differs from schoolbook at size %d", size)
		}
		return
	}
	for _, point := range []uint32{1, 2, 17, 99991} {
		leftValue := polynomialConvolutionBenchmarkEvaluate(left, point)
		rightValue := polynomialConvolutionBenchmarkEvaluate(right, point)
		got := polynomialConvolutionBenchmarkEvaluate(result, point)
		want := uint64(leftValue) * uint64(rightValue) % uint64(NTT998244353Mod)
		if uint64(got) != want {
			t.Fatalf("convolution evaluation at %d = %d, want %d", point, got, want)
		}
	}
}

func TestPolynomialConvolutionBenchmarkFixtures(t *testing.T) {
	wantChecksums := map[int]uint64{
		256:   530882615,
		2048:  412736664,
		32768: 600465638,
	}
	wantProbes := map[int]uint32{
		256:   495562287,
		2048:  167628344,
		32768: 166411440,
	}
	for _, size := range []int{256, 2048, 32768} {
		t.Run(fmt.Sprintf("N=%d", size), func(t *testing.T) {
			left, right := polynomialConvolutionBenchmarkInputs(size)
			result, err := Convolve998244353(left, right)
			if err != nil {
				t.Fatal(err)
			}
			verifyPolynomialConvolutionBenchmarkFixture(t, size, left, right, result)
			if got := polynomialConvolutionBenchmarkChecksum(result); got != wantChecksums[size] {
				t.Fatalf("checksum = %d, want %d", got, wantChecksums[size])
			}
			if got := result[len(result)/2]; got != wantProbes[size] {
				t.Fatalf("probe = %d, want %d", got, wantProbes[size])
			}
		})
	}
}

func BenchmarkPolynomialConvolution(b *testing.B) {
	for _, size := range []int{256, 2048, 32768} {
		left, right := polynomialConvolutionBenchmarkInputs(size)
		nttResult, err := Convolve998244353(left, right)
		if err != nil {
			b.Fatal(err)
		}
		verifyPolynomialConvolutionBenchmarkFixture(b, size, left, right, nttResult)

		if size <= 2048 {
			naiveResult := schoolbookConvolve998244353(left, right)
			if !slices.Equal(naiveResult, nttResult) {
				b.Fatalf("schoolbook convolution differs from NTT at size %d", size)
			}
			b.Run(fmt.Sprintf("N=%d/Schoolbook", size), func(b *testing.B) {
				b.ReportAllocs()
				b.ResetTimer()
				for range b.N {
					polynomialConvolutionBenchmarkSink = schoolbookConvolve998244353(left, right)
				}
			})
		}

		b.Run(fmt.Sprintf("N=%d/NTT", size), func(b *testing.B) {
			b.ReportAllocs()
			b.ResetTimer()
			for range b.N {
				result, err := Convolve998244353(left, right)
				if err != nil {
					b.Fatal(err)
				}
				polynomialConvolutionBenchmarkSink = result
			}
		})
	}
}
