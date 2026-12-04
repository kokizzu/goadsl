package algorithms

import (
	"errors"
	"math/bits"
	"sort"
)

// ErrFactorizationZero is returned because zero has no finite prime
// factorization.
var ErrFactorizationZero = errors.New("algorithms: zero has no finite prime factorization")

var smallPrimesUint64 = [...]uint64{2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37}

var millerRabinBasesUint64 = [...]uint64{2, 325, 9375, 28178, 450775, 9780504, 1795265022}

// IsPrimeUint64 reports whether n is prime. The seven deterministic
// Miller–Rabin bases make the result exact for every uint64 value. It uses
// O(log n) modular multiplications.
func IsPrimeUint64(n uint64) bool {
	if n < 2 {
		return false
	}
	for _, prime := range smallPrimesUint64 {
		if n == prime {
			return true
		}
		if n%prime == 0 {
			return false
		}
	}

	d := n - 1
	s := bits.TrailingZeros64(d)
	d >>= s
	for _, base := range millerRabinBasesUint64 {
		base %= n
		if base == 0 {
			continue
		}
		x := powModUint64(base, d, n)
		if x == 1 || x == n-1 {
			continue
		}
		composite := true
		for round := 1; round < s; round++ {
			x = multiplyModUint64(x, x, n)
			if x == n-1 {
				composite = false
				break
			}
		}
		if composite {
			return false
		}
	}
	return true
}

// FactorizeUint64 returns n's prime factors in ascending order, repeating
// factors according to multiplicity. The result for n == 1 is empty. Pollard–
// Brent splitting is deterministic for a given input but has expected
// O(p^(1/2)) work for its smallest remaining prime factor p. Zero returns
// ErrFactorizationZero.
func FactorizeUint64(n uint64) ([]uint64, error) {
	if n == 0 {
		return nil, ErrFactorizationZero
	}
	factors := make([]uint64, 0, 16)
	for _, prime := range smallPrimesUint64 {
		for n%prime == 0 {
			factors = append(factors, prime)
			n /= prime
		}
	}
	if n > 1 {
		pending := []uint64{n}
		for len(pending) > 0 {
			value := pending[len(pending)-1]
			pending = pending[:len(pending)-1]
			if value == 1 {
				continue
			}
			if IsPrimeUint64(value) {
				factors = append(factors, value)
				continue
			}
			divisor := pollardBrentUint64(value)
			pending = append(pending, divisor, value/divisor)
		}
	}
	sort.Slice(factors, func(i, j int) bool { return factors[i] < factors[j] })
	return factors, nil
}

func powModUint64(base, exponent, modulus uint64) uint64 {
	result := uint64(1)
	for exponent > 0 {
		if exponent&1 != 0 {
			result = multiplyModUint64(result, base, modulus)
		}
		base = multiplyModUint64(base, base, modulus)
		exponent >>= 1
	}
	return result
}

func multiplyModUint64(a, b, modulus uint64) uint64 {
	high, low := bits.Mul64(a, b)
	_, remainder := bits.Div64(high, low, modulus)
	return remainder
}

func addModUint64(a, b, modulus uint64) uint64 {
	if a >= modulus-b {
		return a - (modulus - b)
	}
	return a + b
}

func pollardBrentUint64(n uint64) uint64 {
	if n%2 == 0 {
		return 2
	}
	if n%3 == 0 {
		return 3
	}
	if n%5 == 0 {
		return 5
	}
	state := n ^ 0x9e3779b97f4a7c15
	if state == 0 {
		state = 0xd1b54a32d192ed03
	}
	for {
		y := splitMix64(&state)%(n-1) + 1
		constant := splitMix64(&state)%(n-1) + 1
		factor, cycleLength := uint64(1), uint64(1)
		var x, savedY uint64
		for factor == 1 && cycleLength < 1<<63 {
			x = y
			for step := uint64(0); step < cycleLength; step++ {
				y = pollardStepUint64(y, constant, n)
			}
			for offset := uint64(0); offset < cycleLength && factor == 1; {
				savedY = y
				batch := uint64(128)
				if cycleLength-offset < batch {
					batch = cycleLength - offset
				}
				product := uint64(1)
				for step := uint64(0); step < batch; step++ {
					y = pollardStepUint64(y, constant, n)
					difference := x - y
					if x < y {
						difference = y - x
					}
					product = multiplyModUint64(product, difference, n)
				}
				factor = gcdUint64(product, n)
				offset += batch
			}
			cycleLength <<= 1
		}
		if factor == n {
			factor = 1
			for factor == 1 {
				savedY = pollardStepUint64(savedY, constant, n)
				difference := x - savedY
				if x < savedY {
					difference = savedY - x
				}
				factor = gcdUint64(difference, n)
			}
		}
		if factor > 1 && factor < n {
			return factor
		}
	}
}

func pollardStepUint64(value, constant, modulus uint64) uint64 {
	return addModUint64(multiplyModUint64(value, value, modulus), constant, modulus)
}

func gcdUint64(a, b uint64) uint64 {
	for b != 0 {
		a, b = b, a%b
	}
	return a
}

func splitMix64(state *uint64) uint64 {
	*state += 0x9e3779b97f4a7c15
	value := *state
	value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
	value = (value ^ (value >> 27)) * 0x94d049bb133111eb
	return value ^ (value >> 31)
}
