package algorithms

import (
	"math/rand"
	"slices"
	"testing"
)

func TestBitwiseConvolution998244353FixturesAndValidation(t *testing.T) {
	for _, fixture := range []struct {
		name     string
		convolve func([]uint32, []uint32) ([]uint32, error)
		left     []uint32
		right    []uint32
		want     []uint32
	}{
		{"xor", XORConvolve998244353, []uint32{1, 2, 3, 4}, []uint32{4, 3, 2, 1}, []uint32{20, 22, 28, 30}},
		{"or", ORConvolve998244353, []uint32{1, 2, 3, 4}, []uint32{4, 3, 2, 1}, []uint32{4, 17, 20, 59}},
		{"and", ANDConvolve998244353, []uint32{1, 2, 3, 4}, []uint32{4, 3, 2, 1}, []uint32{59, 20, 17, 4}},
	} {
		t.Run(fixture.name, func(t *testing.T) {
			got, err := fixture.convolve(fixture.left, fixture.right)
			if err != nil {
				t.Fatal(err)
			}
			if !slices.Equal(got, fixture.want) {
				t.Fatalf("convolution = %v; want %v", got, fixture.want)
			}
		})
	}
	for _, convolve := range []func([]uint32, []uint32) ([]uint32, error){
		XORConvolve998244353,
		ORConvolve998244353,
		ANDConvolve998244353,
	} {
		if got, err := convolve(nil, nil); err != nil || len(got) != 0 {
			t.Fatalf("empty convolution = %v, %v; want empty, nil", got, err)
		}
		if got, err := convolve([]uint32{1, 2}, []uint32{1}); err != ErrBitwiseConvolutionInvalidLength || got != nil {
			t.Fatalf("mismatched inputs = %v, %v; want nil, invalid length", got, err)
		}
		if got, err := convolve([]uint32{1, 2, 3}, []uint32{4, 5, 6}); err != ErrBitwiseConvolutionInvalidLength || got != nil {
			t.Fatalf("non-power-of-two inputs = %v, %v; want nil, invalid length", got, err)
		}
	}
	if err := WalshHadamard998244353(make([]uint32, 3), false); err != ErrBitwiseConvolutionInvalidLength {
		t.Fatalf("non-power-of-two Walsh transform error = %v; want invalid length", err)
	}
}

func TestBitwiseConvolution998244353AgainstQuadratic(t *testing.T) {
	rng := rand.New(rand.NewSource(20261211))
	for trial := 0; trial < 300; trial++ {
		length := 1 << rng.Intn(8)
		left := make([]uint32, length)
		right := make([]uint32, length)
		for index := range left {
			left[index] = uint32(rng.Uint64())
			right[index] = uint32(rng.Uint64())
		}
		for _, fixture := range []struct {
			name     string
			kind     bitwiseConvolutionKind
			convolve func([]uint32, []uint32) ([]uint32, error)
		}{
			{"xor", bitwiseXOR, XORConvolve998244353},
			{"or", bitwiseOR, ORConvolve998244353},
			{"and", bitwiseAND, ANDConvolve998244353},
		} {
			got, err := fixture.convolve(left, right)
			if err != nil {
				t.Fatalf("trial %d %s: %v", trial, fixture.name, err)
			}
			want := quadraticBitwiseConvolve998244353(left, right, fixture.kind)
			if !slices.Equal(got, want) {
				t.Fatalf("trial %d %s convolution differs\nleft=%v\nright=%v\ngot=%v\nwant=%v", trial, fixture.name, left, right, got, want)
			}
		}
	}
}

func TestWalshHadamard998244353RoundTrip(t *testing.T) {
	for _, length := range []int{0, 1, 2, 4, 8, 32, 256} {
		values := make([]uint32, length)
		for index := range values {
			values[index] = uint32(index*37+11) % (NTT998244353Mod * 2)
		}
		want := make([]uint32, length)
		for index, value := range values {
			want[index] = value % NTT998244353Mod
		}
		if err := WalshHadamard998244353(values, false); err != nil {
			t.Fatal(err)
		}
		if err := WalshHadamard998244353(values, true); err != nil {
			t.Fatal(err)
		}
		if !slices.Equal(values, want) {
			t.Fatalf("round trip length %d = %v; want %v", length, values, want)
		}
	}
}

func quadraticBitwiseConvolve998244353(left, right []uint32, kind bitwiseConvolutionKind) []uint32 {
	result := make([]uint32, len(left))
	for leftIndex, leftValue := range left {
		for rightIndex, rightValue := range right {
			target := leftIndex ^ rightIndex
			switch kind {
			case bitwiseOR:
				target = leftIndex | rightIndex
			case bitwiseAND:
				target = leftIndex & rightIndex
			}
			product := ntt998244353Multiply(leftValue%NTT998244353Mod, rightValue%NTT998244353Mod)
			result[target] = addMod998244353(result[target], product)
		}
	}
	return result
}
