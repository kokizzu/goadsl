package algorithms

import "errors"

const bitwiseConvolution998244353MaxLength = 1 << 23

// ErrBitwiseConvolutionInvalidLength reports unequal, non-power-of-two, or
// oversized inputs to a bitwise convolution.
var ErrBitwiseConvolutionInvalidLength = errors.New("algorithms: bitwise convolution requires equal power-of-two lengths through 2^23")

type bitwiseConvolutionKind uint8

const (
	bitwiseXOR bitwiseConvolutionKind = iota
	bitwiseOR
	bitwiseAND
)

// WalshHadamard998244353 applies the in-place Walsh–Hadamard transform over
// the field modulo 998244353. Set inverse to true for the inverse transform.
// Empty input is accepted as a no-op; other lengths must be powers of two no
// greater than 2^23. Values are reduced modulo the field before transforming.
func WalshHadamard998244353(values []uint32, inverse bool) error {
	if !bitwiseConvolution998244353LengthFits(len(values)) {
		return ErrBitwiseConvolutionInvalidLength
	}
	for index := range values {
		values[index] %= NTT998244353Mod
	}
	walshHadamard998244353(values, inverse)
	return nil
}

// XORConvolve998244353 returns the XOR convolution of equal-length,
// power-of-two inputs modulo 998244353 in O(n log n) time. Empty inputs return
// an empty result.
func XORConvolve998244353(left, right []uint32) ([]uint32, error) {
	return bitwiseConvolve998244353(left, right, bitwiseXOR)
}

// ORConvolve998244353 returns c[k] = sum(left[i]*right[j]) for i|j == k,
// modulo 998244353, in O(n log n) time.
func ORConvolve998244353(left, right []uint32) ([]uint32, error) {
	return bitwiseConvolve998244353(left, right, bitwiseOR)
}

// ANDConvolve998244353 returns c[k] = sum(left[i]*right[j]) for i&j == k,
// modulo 998244353, in O(n log n) time.
func ANDConvolve998244353(left, right []uint32) ([]uint32, error) {
	return bitwiseConvolve998244353(left, right, bitwiseAND)
}

func bitwiseConvolve998244353(left, right []uint32, kind bitwiseConvolutionKind) ([]uint32, error) {
	if len(left) != len(right) || !bitwiseConvolution998244353LengthFits(len(left)) {
		return nil, ErrBitwiseConvolutionInvalidLength
	}
	result := make([]uint32, len(left))
	if len(left) == 0 {
		return result, nil
	}
	a := make([]uint32, len(left))
	b := make([]uint32, len(right))
	for index := range left {
		a[index] = left[index] % NTT998244353Mod
		b[index] = right[index] % NTT998244353Mod
	}
	bitwiseConvolutionTransform998244353(a, kind, false)
	bitwiseConvolutionTransform998244353(b, kind, false)
	for index := range a {
		a[index] = ntt998244353Multiply(a[index], b[index])
	}
	bitwiseConvolutionTransform998244353(a, kind, true)
	copy(result, a)
	return result, nil
}

func bitwiseConvolution998244353LengthFits(length int) bool {
	return length == 0 || length <= bitwiseConvolution998244353MaxLength && length&(length-1) == 0
}

func bitwiseConvolutionTransform998244353(values []uint32, kind bitwiseConvolutionKind, inverse bool) {
	switch kind {
	case bitwiseXOR:
		walshHadamard998244353(values, inverse)
	case bitwiseOR:
		for bit := 1; bit < len(values); bit <<= 1 {
			for mask := range values {
				if mask&bit == 0 {
					continue
				}
				if inverse {
					values[mask] = subtractMod998244353(values[mask], values[mask^bit])
				} else {
					values[mask] = addMod998244353(values[mask], values[mask^bit])
				}
			}
		}
	case bitwiseAND:
		for bit := 1; bit < len(values); bit <<= 1 {
			for mask := range values {
				if mask&bit != 0 {
					continue
				}
				if inverse {
					values[mask] = subtractMod998244353(values[mask], values[mask|bit])
				} else {
					values[mask] = addMod998244353(values[mask], values[mask|bit])
				}
			}
		}
	}
}

func walshHadamard998244353(values []uint32, inverse bool) {
	for half := 1; half < len(values); half <<= 1 {
		block := half << 1
		for start := 0; start < len(values); start += block {
			for offset := 0; offset < half; offset++ {
				left := values[start+offset]
				right := values[start+half+offset]
				values[start+offset] = addMod998244353(left, right)
				values[start+half+offset] = subtractMod998244353(left, right)
			}
		}
	}
	if inverse && len(values) > 0 {
		inverseLength := ntt998244353Power(uint32(len(values)), NTT998244353Mod-2)
		for index := range values {
			values[index] = ntt998244353Multiply(values[index], inverseLength)
		}
	}
}

func addMod998244353(left, right uint32) uint32 {
	sum := left + right
	if sum >= NTT998244353Mod {
		sum -= NTT998244353Mod
	}
	return sum
}

func subtractMod998244353(left, right uint32) uint32 {
	if left < right {
		left += NTT998244353Mod
	}
	return left - right
}
