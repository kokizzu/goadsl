package algorithms

import "errors"

const polynomialDivision998244353MaxLength = 1 << 22

var (
	// ErrPolynomialDivisionByZero reports division by a zero polynomial.
	ErrPolynomialDivisionByZero = errors.New("algorithms: division by the zero polynomial")
	// ErrPolynomialDivisionTooLong reports inputs beyond the current NTT-backed
	// polynomial division limit.
	ErrPolynomialDivisionTooLong = errors.New("algorithms: polynomial division exceeds the 2^22 coefficient limit")
)

// PolynomialDivMod998244353 divides dividend by divisor over the field modulo
// 998244353 and returns the canonical ascending-order quotient and remainder.
// Reversing both polynomials reduces quotient computation to a truncated
// power-series inverse; the remainder is then dividend − quotient·divisor.
// The operation takes O(M(n)) time and accepts inputs through 2^22 coefficients.
func PolynomialDivMod998244353(dividend, divisor []uint32) (quotient, remainder []uint32, err error) {
	if len(dividend) > polynomialDivision998244353MaxLength || len(divisor) > polynomialDivision998244353MaxLength {
		return nil, nil, ErrPolynomialDivisionTooLong
	}
	a := normalizePolynomial998244353(dividend)
	b := normalizePolynomial998244353(divisor)
	if len(b) == 0 {
		return nil, nil, ErrPolynomialDivisionByZero
	}
	if len(a) == 0 {
		return []uint32{}, []uint32{}, nil
	}
	if len(a) < len(b) {
		return []uint32{}, a, nil
	}
	if len(b) == 1 {
		inverse := ntt998244353Power(b[0], NTT998244353Mod-2)
		quotient = make([]uint32, len(a))
		for index, coefficient := range a {
			quotient[index] = ntt998244353Multiply(coefficient, inverse)
		}
		return quotient, []uint32{}, nil
	}

	quotientLength := len(a) - len(b) + 1
	reversedDividend := make([]uint32, quotientLength)
	for index := range reversedDividend {
		reversedDividend[index] = a[len(a)-1-index]
	}
	reversedDivisor := make([]uint32, len(b))
	for index := range reversedDivisor {
		reversedDivisor[index] = b[len(b)-1-index]
	}
	inverse, err := InverseSeries998244353(reversedDivisor, quotientLength)
	if err != nil {
		return nil, nil, err
	}
	quotientReversed, err := Convolve998244353(reversedDividend, inverse)
	if err != nil {
		return nil, nil, err
	}
	quotient = make([]uint32, quotientLength)
	for index := range quotient {
		quotient[index] = quotientReversed[quotientLength-1-index]
	}
	product, err := Convolve998244353(quotient, b)
	if err != nil {
		return nil, nil, err
	}
	remainder = make([]uint32, len(a))
	for index, coefficient := range a {
		productCoefficient := uint32(0)
		if index < len(product) {
			productCoefficient = product[index]
		}
		remainder[index] = subtractMod998244353(coefficient, productCoefficient)
	}
	return quotient, trimPolynomial998244353(remainder), nil
}

func normalizePolynomial998244353(coefficients []uint32) []uint32 {
	result := make([]uint32, len(coefficients))
	for index, coefficient := range coefficients {
		result[index] = coefficient % NTT998244353Mod
	}
	return trimPolynomial998244353(result)
}

func trimPolynomial998244353(coefficients []uint32) []uint32 {
	length := len(coefficients)
	for length > 0 && coefficients[length-1] == 0 {
		length--
	}
	return coefficients[:length]
}
