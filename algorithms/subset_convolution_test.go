package algorithms

import (
	"math/rand"
	"slices"
	"testing"
)

func TestSubsetConvolve998244353FixturesAndValidation(t *testing.T) {
	left := []uint32{1, 2, 3, 4}
	right := []uint32{4, 3, 2, 1}
	want := []uint32{4, 11, 14, 30}
	got, err := SubsetConvolve998244353(left, right, 2)
	if err != nil {
		t.Fatal(err)
	}
	if !slices.Equal(got, want) {
		t.Fatalf("subset convolution = %v; want %v", got, want)
	}
	identity := []uint32{1, 0, 0, 0}
	got, err = SubsetConvolve998244353(identity, right, 2)
	if err != nil {
		t.Fatal(err)
	}
	if !slices.Equal(got, right) {
		t.Fatalf("subset identity convolution = %v; want %v", got, right)
	}
	for _, fixture := range []struct {
		left, right []uint32
		bits        int
	}{
		{left: []uint32{7}, right: []uint32{9}, bits: 0},
		{left: []uint32{1, 2}, right: []uint32{3, 4}, bits: 1},
	} {
		if _, err := SubsetConvolve998244353(fixture.left, fixture.right, fixture.bits); err != nil {
			t.Fatalf("valid universe size %d: %v", fixture.bits, err)
		}
	}
	for _, fixture := range []struct {
		left, right []uint32
		bits        int
	}{
		{left: []uint32{1}, right: []uint32{1}, bits: -1},
		{left: []uint32{1}, right: []uint32{1}, bits: 17},
		{left: []uint32{1, 2}, right: []uint32{1}, bits: 1},
		{left: []uint32{1, 2, 3}, right: []uint32{1, 2, 3}, bits: 1},
	} {
		if got, err := SubsetConvolve998244353(fixture.left, fixture.right, fixture.bits); err != ErrSubsetConvolutionInput || got != nil {
			t.Fatalf("invalid input %v, %v, bits=%d: got %v, %v", fixture.left, fixture.right, fixture.bits, got, err)
		}
	}
}

func TestSubsetConvolve998244353AgainstQuadratic(t *testing.T) {
	rng := rand.New(rand.NewSource(20261212))
	for trial := 0; trial < 300; trial++ {
		universeBits := rng.Intn(8)
		size := 1 << universeBits
		left := make([]uint32, size)
		right := make([]uint32, size)
		for index := range left {
			left[index] = uint32(rng.Uint64())
			right[index] = uint32(rng.Uint64())
		}
		originalLeft := slices.Clone(left)
		originalRight := slices.Clone(right)
		got, err := SubsetConvolve998244353(left, right, universeBits)
		if err != nil {
			t.Fatalf("trial %d bits %d: %v", trial, universeBits, err)
		}
		want := quadraticSubsetConvolve998244353(left, right)
		if !slices.Equal(got, want) {
			t.Fatalf("trial %d bits %d differs\nleft=%v\nright=%v\ngot=%v\nwant=%v", trial, universeBits, left, right, got, want)
		}
		if !slices.Equal(left, originalLeft) || !slices.Equal(right, originalRight) {
			t.Fatalf("trial %d: input arrays were modified", trial)
		}
	}
}

func quadraticSubsetConvolve998244353(left, right []uint32) []uint32 {
	result := make([]uint32, len(left))
	for leftMask, leftValue := range left {
		for rightMask, rightValue := range right {
			if leftMask&rightMask != 0 {
				continue
			}
			mask := leftMask | rightMask
			product := ntt998244353Multiply(leftValue%NTT998244353Mod, rightValue%NTT998244353Mod)
			result[mask] = addMod998244353(result[mask], product)
		}
	}
	return result
}
