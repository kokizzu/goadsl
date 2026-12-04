package algorithms

import (
	"errors"
	"math/bits"
)

const subsetConvolution998244353MaxBits = 16

// ErrSubsetConvolutionInput reports a universe size outside 0..16 or an input
// whose length is not exactly 2^universeBits.
var ErrSubsetConvolutionInput = errors.New("algorithms: subset convolution requires arrays of length 2^n for 0 <= n <= 16")

// SubsetConvolve998244353 computes
// result[S] = sum(left[T] * right[S\T]) over all T subset of S, modulo
// 998244353. Ranked subset zeta transforms and Möbius inversion reduce the
// direct O(3^n) algorithm to O(n² 2^n) time and O(n 2^n) auxiliary memory.
// The conservative 16-bit universe limit bounds memory and runtime.
func SubsetConvolve998244353(left, right []uint32, universeBits int) ([]uint32, error) {
	if universeBits < 0 || universeBits > subsetConvolution998244353MaxBits {
		return nil, ErrSubsetConvolutionInput
	}
	size := 1 << universeBits
	if len(left) != size || len(right) != size {
		return nil, ErrSubsetConvolutionInput
	}
	rankCount := universeBits + 1
	transformLength := size * rankCount
	leftRanks := make([]uint32, transformLength)
	rightRanks := make([]uint32, transformLength)
	for mask := 0; mask < size; mask++ {
		rank := bits.OnesCount(uint(mask))
		leftRanks[rank*size+mask] = left[mask] % NTT998244353Mod
		rightRanks[rank*size+mask] = right[mask] % NTT998244353Mod
	}

	for bit := 0; bit < universeBits; bit++ {
		bitMask := 1 << bit
		for rank := 0; rank < rankCount; rank++ {
			row := rank * size
			for mask := 0; mask < size; mask++ {
				if mask&bitMask == 0 {
					continue
				}
				index := row + mask
				parent := row + (mask ^ bitMask)
				leftRanks[index] = addMod998244353(leftRanks[index], leftRanks[parent])
				rightRanks[index] = addMod998244353(rightRanks[index], rightRanks[parent])
			}
		}
	}

	products := make([]uint32, transformLength)
	for mask := 0; mask < size; mask++ {
		for rank := 0; rank < rankCount; rank++ {
			var value uint32
			for split := 0; split <= rank; split++ {
				leftValue := leftRanks[split*size+mask]
				rightValue := rightRanks[(rank-split)*size+mask]
				value = addMod998244353(value, ntt998244353Multiply(leftValue, rightValue))
			}
			products[rank*size+mask] = value
		}
	}

	for bit := 0; bit < universeBits; bit++ {
		bitMask := 1 << bit
		for rank := 0; rank < rankCount; rank++ {
			row := rank * size
			for mask := 0; mask < size; mask++ {
				if mask&bitMask == 0 {
					continue
				}
				index := row + mask
				parent := row + (mask ^ bitMask)
				products[index] = subtractMod998244353(products[index], products[parent])
			}
		}
	}

	result := make([]uint32, size)
	for mask := range result {
		rank := bits.OnesCount(uint(mask))
		result[mask] = products[rank*size+mask]
	}
	return result, nil
}
