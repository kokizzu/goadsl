package algorithms

import (
	"math/rand"
	"slices"
	"testing"
)

func TestConvolve998244353FixturesAndEmptyInputs(t *testing.T) {
	for _, fixture := range []struct {
		left, right []uint32
		want        []uint32
	}{
		{left: []uint32{1, 2, 3}, right: []uint32{4, 5}, want: []uint32{4, 13, 22, 15}},
		{left: []uint32{7}, right: []uint32{9}, want: []uint32{63}},
		{left: []uint32{NTT998244353Mod - 1, NTT998244353Mod + 2}, right: []uint32{2}, want: []uint32{998244351, 4}},
		{left: []uint32{}, right: []uint32{1, 2}, want: []uint32{}},
		{left: []uint32{}, right: []uint32{}, want: []uint32{}},
	} {
		got, err := Convolve998244353(fixture.left, fixture.right)
		if err != nil {
			t.Fatalf("Convolve998244353(%v, %v): %v", fixture.left, fixture.right, err)
		}
		if !slices.Equal(got, fixture.want) {
			t.Errorf("Convolve998244353(%v, %v) = %v; want %v", fixture.left, fixture.right, got, fixture.want)
		}
	}
}

func TestConvolve998244353AgainstSchoolbook(t *testing.T) {
	rng := rand.New(rand.NewSource(20261204))
	for trial := 0; trial < 300; trial++ {
		left := make([]uint32, rng.Intn(80))
		right := make([]uint32, rng.Intn(80))
		for index := range left {
			left[index] = uint32(rng.Uint64())
		}
		for index := range right {
			right[index] = uint32(rng.Uint64())
		}
		got, err := Convolve998244353(left, right)
		if err != nil {
			t.Fatalf("trial %d: %v", trial, err)
		}
		want := schoolbookConvolve998244353(left, right)
		if !slices.Equal(got, want) {
			t.Fatalf("trial %d: convolution differs\nleft=%v\nright=%v\ngot=%v\nwant=%v", trial, left, right, got, want)
		}
	}
}

func TestNTT998244353RoundTripAndLengthLimit(t *testing.T) {
	values := []uint32{0, 1, 2, 3, 4, 5, NTT998244353Mod - 1, 17}
	want := slices.Clone(values)
	ntt998244353Transform(values, false)
	ntt998244353Transform(values, true)
	if !slices.Equal(values, want) {
		t.Fatalf("forward/inverse NTT round trip = %v; want %v", values, want)
	}
	if _, ok := ntt998244353ConvolutionLength(1<<23, 2); ok {
		t.Fatal("accepted a convolution whose output exceeds the transform limit")
	}
	if got, ok := ntt998244353ConvolutionLength(1<<22, 1<<22); !ok || got != (1<<23)-1 {
		t.Fatalf("boundary convolution length = %d, %v", got, ok)
	}
	if _, err := Convolve998244353([]uint32{1}, []uint32{1}); err != nil {
		t.Fatal(err)
	}
}

func schoolbookConvolve998244353(left, right []uint32) []uint32 {
	if len(left) == 0 || len(right) == 0 {
		return []uint32{}
	}
	result := make([]uint32, len(left)+len(right)-1)
	for leftIndex, leftValue := range left {
		for rightIndex, rightValue := range right {
			product := uint64(leftValue%NTT998244353Mod) * uint64(rightValue%NTT998244353Mod)
			position := leftIndex + rightIndex
			result[position] = uint32((uint64(result[position]) + product) % uint64(NTT998244353Mod))
		}
	}
	return result
}
