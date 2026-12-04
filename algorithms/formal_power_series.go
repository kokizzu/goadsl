package algorithms

import "errors"

// ErrFormalSeriesZeroConstant reports that a series with zero constant term
// cannot be inverted.
var ErrFormalSeriesZeroConstant = errors.New("algorithms: formal power series has zero constant term")

// ErrFormalSeriesTooLong reports that a requested series operation exceeds the
// size supported by the current NTT convolution implementation.
var ErrFormalSeriesTooLong = errors.New("algorithms: formal power series operation exceeds 2^22 coefficients")

// ErrFormalSeriesIntegralTooLong reports that integration would divide by a
// coefficient index that is zero modulo 998244353.
var ErrFormalSeriesIntegralTooLong = errors.New("algorithms: formal power series integral reaches the field characteristic")

// ErrFormalSeriesLogConstant reports that the logarithm requires a constant
// coefficient of one.
var ErrFormalSeriesLogConstant = errors.New("algorithms: formal power series logarithm requires constant coefficient one")

// ErrFormalSeriesExpConstant reports that the exponential requires a constant
// coefficient of zero.
var ErrFormalSeriesExpConstant = errors.New("algorithms: formal power series exponential requires constant coefficient zero")

// Derivative998244353 returns the formal derivative of coefficients modulo
// 998244353. Coefficients are in ascending degree order.
func Derivative998244353(coefficients []uint32) []uint32 {
	if len(coefficients) < 2 {
		return []uint32{}
	}
	result := make([]uint32, len(coefficients)-1)
	for degree := 1; degree < len(coefficients); degree++ {
		scalar := uint32(uint64(degree) % uint64(NTT998244353Mod))
		result[degree-1] = ntt998244353Multiply(coefficients[degree]%NTT998244353Mod, scalar)
	}
	return result
}

// Integral998244353 returns the formal integral with zero constant term,
// modulo 998244353. It returns an error if any required degree is zero in the
// field, which occurs when the input has at least 998244353 coefficients.
func Integral998244353(coefficients []uint32) ([]uint32, error) {
	if !formalSeriesIntegralFits(len(coefficients)) {
		return nil, ErrFormalSeriesIntegralTooLong
	}
	result := make([]uint32, len(coefficients)+1)
	if len(coefficients) == 0 {
		return result, nil
	}

	inverses := make([]uint32, len(coefficients)+1)
	inverses[1] = 1
	modulus := uint64(NTT998244353Mod)
	for denominator := 2; denominator <= len(coefficients); denominator++ {
		index := modulus % uint64(denominator)
		inverses[denominator] = uint32(modulus - (modulus/uint64(denominator))*uint64(inverses[index])%modulus)
	}
	for degree, coefficient := range coefficients {
		result[degree+1] = ntt998244353Multiply(coefficient%NTT998244353Mod, inverses[degree+1])
	}
	return result, nil
}

func formalSeriesIntegralFits(length int) bool {
	return length >= 0 && uint64(length) < uint64(NTT998244353Mod)
}

// InverseSeries998244353 returns the first length coefficients of the formal
// inverse of coefficients modulo 998244353. The input must have a nonzero
// constant coefficient modulo the field. Newton iteration doubles the known
// precision at each step; the current NTT implementation supports up to 2^22
// requested coefficients for this operation.
func InverseSeries998244353(coefficients []uint32, length int) ([]uint32, error) {
	if length < 0 || length > ntt998244353MaxLength/2 {
		return nil, ErrFormalSeriesTooLong
	}
	if length == 0 {
		return []uint32{}, nil
	}
	if len(coefficients) == 0 || coefficients[0]%NTT998244353Mod == 0 {
		return nil, ErrFormalSeriesZeroConstant
	}

	result := []uint32{ntt998244353Power(coefficients[0]%NTT998244353Mod, NTT998244353Mod-2)}
	for len(result) < length {
		nextLength := len(result) * 2
		if nextLength > length {
			nextLength = length
		}

		prefixLength := len(coefficients)
		if prefixLength > nextLength {
			prefixLength = nextLength
		}
		prefix := make([]uint32, prefixLength)
		for index := range prefix {
			prefix[index] = coefficients[index] % NTT998244353Mod
		}
		product, err := Convolve998244353(prefix, result)
		if err != nil {
			return nil, err
		}

		correction := make([]uint32, nextLength)
		for index := range correction {
			value := uint32(0)
			if index < len(product) {
				value = product[index]
			}
			if index == 0 {
				correction[index] = (2 + NTT998244353Mod - value) % NTT998244353Mod
			} else {
				correction[index] = (NTT998244353Mod - value) % NTT998244353Mod
			}
		}

		updated, err := Convolve998244353(result, correction)
		if err != nil {
			return nil, err
		}
		result = updated[:nextLength]
	}
	return result, nil
}

// LogSeries998244353 returns the first length coefficients of the formal
// logarithm modulo 998244353. The input must have constant coefficient one.
// The result is represented in ascending degree order.
func LogSeries998244353(coefficients []uint32, length int) ([]uint32, error) {
	if length < 0 || length > ntt998244353MaxLength/2 {
		return nil, ErrFormalSeriesTooLong
	}
	if length == 0 {
		return []uint32{}, nil
	}
	if len(coefficients) == 0 || coefficients[0]%NTT998244353Mod != 1 {
		return nil, ErrFormalSeriesLogConstant
	}
	if length == 1 {
		return []uint32{0}, nil
	}

	prefixLength := min(len(coefficients), length)
	prefix := coefficients[:prefixLength]
	derivative := Derivative998244353(prefix)
	inverse, err := InverseSeries998244353(prefix, length-1)
	if err != nil {
		return nil, err
	}
	product, err := Convolve998244353(derivative, inverse)
	if err != nil {
		return nil, err
	}
	if len(product) > length-1 {
		product = product[:length-1]
	}
	integral, err := Integral998244353(product)
	if err != nil {
		return nil, err
	}
	result := make([]uint32, length)
	copy(result, integral)
	return result, nil
}

// ExpSeries998244353 returns the first length coefficients of the formal
// exponential modulo 998244353. The input must have constant coefficient
// zero; an empty input is treated as the zero series.
func ExpSeries998244353(coefficients []uint32, length int) ([]uint32, error) {
	if length < 0 || length > ntt998244353MaxLength/2 {
		return nil, ErrFormalSeriesTooLong
	}
	if length == 0 {
		return []uint32{}, nil
	}
	if len(coefficients) > 0 && coefficients[0]%NTT998244353Mod != 0 {
		return nil, ErrFormalSeriesExpConstant
	}

	result := []uint32{1}
	for len(result) < length {
		nextLength := len(result) * 2
		if nextLength > length {
			nextLength = length
		}
		logarithm, err := LogSeries998244353(result, nextLength)
		if err != nil {
			return nil, err
		}
		correction := make([]uint32, nextLength)
		for index := range correction {
			value := uint32(0)
			if index < len(coefficients) {
				value = coefficients[index] % NTT998244353Mod
			}
			if index < len(logarithm) {
				value = (value + NTT998244353Mod - logarithm[index]) % NTT998244353Mod
			}
			if index == 0 {
				value = (value + 1) % NTT998244353Mod
			}
			correction[index] = value
		}
		updated, err := Convolve998244353(result, correction)
		if err != nil {
			return nil, err
		}
		result = updated[:nextLength]
	}
	return result, nil
}
