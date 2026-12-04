package algorithms

import "errors"

// ErrInvalidLinearRecurrence reports that the initial values and recurrence
// coefficients must have the same positive length.
var ErrInvalidLinearRecurrence = errors.New("algorithms: recurrence needs equally sized non-empty initial values and coefficients")

// ErrLinearRecurrenceTooLong reports that the recurrence order exceeds the
// polynomial convolution limit.
var ErrLinearRecurrenceTooLong = errors.New("algorithms: recurrence order exceeds the 998244353 NTT limit")

// LinearRecurrenceNth998244353 returns the zero-based term n for the recurrence
// a[n] = c[0]*a[n-1] + ... + c[k-1]*a[n-k] modulo 998244353. The first k terms
// are initial. Bostan–Mori evaluates distant terms in O(M(k) log n) time, where
// M(k) is the cost of polynomial multiplication. Orders requiring a transform
// longer than 2^23 are rejected.
func LinearRecurrenceNth998244353(initial, recurrence []uint32, n uint64) (uint32, error) {
	if len(initial) == 0 || len(initial) != len(recurrence) {
		return 0, ErrInvalidLinearRecurrence
	}
	order := len(initial)
	if n < uint64(order) {
		return initial[int(n)] % NTT998244353Mod, nil
	}
	if !linearRecurrenceOrderFits(order) {
		return 0, ErrLinearRecurrenceTooLong
	}

	// The generating function is P(x)/Q(x), with Q(x) = 1 - c[0]x - ... .
	denominator := make([]uint32, order+1)
	denominator[0] = 1
	for index, coefficient := range recurrence {
		denominator[index+1] = (NTT998244353Mod - coefficient%NTT998244353Mod) % NTT998244353Mod
	}
	initialProduct, err := Convolve998244353(initial, denominator)
	if err != nil {
		return 0, err
	}
	numerator := make([]uint32, order)
	copy(numerator, initialProduct[:order])

	for n > 0 {
		reflected := make([]uint32, len(denominator))
		for degree, coefficient := range denominator {
			if degree&1 == 0 {
				reflected[degree] = coefficient
			} else {
				reflected[degree] = (NTT998244353Mod - coefficient) % NTT998244353Mod
			}
		}
		numeratorProduct, err := Convolve998244353(numerator, reflected)
		if err != nil {
			return 0, err
		}
		denominatorProduct, err := Convolve998244353(denominator, reflected)
		if err != nil {
			return 0, err
		}

		parity := int(n & 1)
		nextNumerator := make([]uint32, order)
		for index := range nextNumerator {
			coefficient := 2*index + parity
			if coefficient < len(numeratorProduct) {
				nextNumerator[index] = numeratorProduct[coefficient]
			}
		}
		nextDenominator := make([]uint32, order+1)
		for index := range nextDenominator {
			coefficient := 2 * index
			if coefficient < len(denominatorProduct) {
				nextDenominator[index] = denominatorProduct[coefficient]
			}
		}
		numerator = nextNumerator
		denominator = nextDenominator
		n >>= 1
	}

	return numerator[0], nil
}

func linearRecurrenceOrderFits(order int) bool {
	return order > 0 && order <= ntt998244353MaxLength/2-1
}
