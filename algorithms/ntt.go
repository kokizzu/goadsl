package algorithms

import "errors"

// NTT998244353Mod is the prime modulus used by the radix-2 number-theoretic
// transform. The modulus supports transform lengths through 2^23.
const NTT998244353Mod uint32 = 998244353

const ntt998244353MaxLength = 1 << 23

// ErrNTTConvolutionTooLong reports that the linear convolution would require a
// transform longer than the modulus supports.
var ErrNTTConvolutionTooLong = errors.New("algorithms: NTT convolution exceeds the 2^23 transform limit")

// Convolve998244353 returns the linear convolution of left and right modulo
// 998244353. Inputs may contain values larger than the modulus; they are
// reduced before transforming. The empty input produces an empty result.
// The transform takes O(n log n) time and supports output lengths through 2^23.
func Convolve998244353(left, right []uint32) ([]uint32, error) {
	resultLength, ok := ntt998244353ConvolutionLength(len(left), len(right))
	if !ok {
		return nil, ErrNTTConvolutionTooLong
	}
	if resultLength == 0 {
		return []uint32{}, nil
	}

	transformLength := 1
	for transformLength < resultLength {
		transformLength <<= 1
	}
	a := make([]uint32, transformLength)
	b := make([]uint32, transformLength)
	for index, value := range left {
		a[index] = value % NTT998244353Mod
	}
	for index, value := range right {
		b[index] = value % NTT998244353Mod
	}
	ntt998244353Transform(a, false)
	ntt998244353Transform(b, false)
	for index := range a {
		a[index] = ntt998244353Multiply(a[index], b[index])
	}
	ntt998244353Transform(a, true)
	return a[:resultLength], nil
}

func ntt998244353ConvolutionLength(leftLength, rightLength int) (int, bool) {
	if leftLength < 0 || rightLength < 0 {
		return 0, false
	}
	if leftLength == 0 || rightLength == 0 {
		return 0, true
	}
	if leftLength > ntt998244353MaxLength || rightLength > ntt998244353MaxLength || leftLength > ntt998244353MaxLength-rightLength+1 {
		return 0, false
	}
	return leftLength + rightLength - 1, true
}

func ntt998244353Transform(values []uint32, inverse bool) {
	length := len(values)
	for index, reversed := 1, 0; index < length; index++ {
		bit := length >> 1
		for reversed&bit != 0 {
			reversed ^= bit
			bit >>= 1
		}
		reversed ^= bit
		if index < reversed {
			values[index], values[reversed] = values[reversed], values[index]
		}
	}

	for stageLength := 2; stageLength <= length; stageLength <<= 1 {
		root := ntt998244353Power(3, (NTT998244353Mod-1)/uint32(stageLength))
		if inverse {
			root = ntt998244353Power(root, NTT998244353Mod-2)
		}
		half := stageLength / 2
		for start := 0; start < length; start += stageLength {
			factor := uint32(1)
			for offset := 0; offset < half; offset++ {
				even := values[start+offset]
				odd := ntt998244353Multiply(values[start+offset+half], factor)
				sum := even + odd
				if sum >= NTT998244353Mod {
					sum -= NTT998244353Mod
				}
				difference := even
				if difference < odd {
					difference += NTT998244353Mod
				}
				values[start+offset] = sum
				values[start+offset+half] = difference - odd
				factor = ntt998244353Multiply(factor, root)
			}
		}
	}
	if inverse {
		inverseLength := ntt998244353Power(uint32(length), NTT998244353Mod-2)
		for index := range values {
			values[index] = ntt998244353Multiply(values[index], inverseLength)
		}
	}
}

func ntt998244353Power(base, exponent uint32) uint32 {
	result := uint64(1)
	value := uint64(base)
	for exponent > 0 {
		if exponent&1 != 0 {
			result = result * value % uint64(NTT998244353Mod)
		}
		value = value * value % uint64(NTT998244353Mod)
		exponent >>= 1
	}
	return uint32(result)
}

func ntt998244353Multiply(left, right uint32) uint32 {
	return uint32(uint64(left) * uint64(right) % uint64(NTT998244353Mod))
}
