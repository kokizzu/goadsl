package algorithms

import "errors"

const polynomialMultipoint998244353MaxPoints = 1 << 20

// ErrPolynomialMultipointTooLong reports a polynomial or point list beyond
// the limits supported by the NTT-backed product and remainder trees.
var ErrPolynomialMultipointTooLong = errors.New("algorithms: multipoint evaluation supports at most 2^22 coefficients and 2^20 points")

type polynomialProductTree998244353 struct {
	pointCount   int
	base         int
	offsets      []int
	lengths      []int
	coefficients []uint32
}

// PolynomialEvaluateMany998244353 evaluates coefficients at every point over
// the field modulo 998244353. A subproduct tree and Newton-division remainder
// tree avoid repeating Horner evaluation for every point. The polynomial may
// contain at most 2^22 coefficients and the point list at most 2^20 entries.
// Duplicate points are supported, and the inputs are not modified.
func PolynomialEvaluateMany998244353(coefficients, points []uint32) ([]uint32, error) {
	if len(coefficients) > polynomialDivision998244353MaxLength || len(points) > polynomialMultipoint998244353MaxPoints {
		return nil, ErrPolynomialMultipointTooLong
	}
	if len(points) == 0 {
		return []uint32{}, nil
	}
	tree, err := newPolynomialProductTree998244353(points)
	if err != nil {
		return nil, err
	}
	values := make([]uint32, len(points))
	polynomial := normalizePolynomial998244353(coefficients)
	if err := tree.evaluate(polynomial, points, 1, 0, tree.base, values); err != nil {
		return nil, err
	}
	return values, nil
}

func newPolynomialProductTree998244353(points []uint32) (*polynomialProductTree998244353, error) {
	base := 1
	for base < len(points) {
		base <<= 1
	}
	tree := &polynomialProductTree998244353{
		pointCount: len(points),
		base:       base,
		lengths:    make([]int, base*2),
		offsets:    make([]int, base*2),
	}
	for index := 0; index < base; index++ {
		if index < len(points) {
			tree.lengths[base+index] = 2
		} else {
			tree.lengths[base+index] = 1
		}
	}
	for node := base - 1; node > 0; node-- {
		tree.lengths[node] = tree.lengths[node*2] + tree.lengths[node*2+1] - 1
	}
	totalLength := 0
	for node := 1; node < len(tree.lengths); node++ {
		tree.offsets[node] = totalLength
		totalLength += tree.lengths[node]
	}
	tree.coefficients = make([]uint32, totalLength)
	for index := 0; index < base; index++ {
		node := base + index
		offset := tree.offsets[node]
		if index < len(points) {
			point := points[index] % NTT998244353Mod
			if point != 0 {
				tree.coefficients[offset] = NTT998244353Mod - point
			}
			tree.coefficients[offset+1] = 1
		} else {
			tree.coefficients[offset] = 1
		}
	}
	for node := base - 1; node > 0; node-- {
		left := node * 2
		right := left + 1
		product, err := Convolve998244353(tree.nodePolynomial(left), tree.nodePolynomial(right))
		if err != nil {
			return nil, err
		}
		if len(product) != tree.lengths[node] {
			return nil, ErrNTTConvolutionTooLong
		}
		copy(tree.coefficients[tree.offsets[node]:tree.offsets[node]+tree.lengths[node]], product)
	}
	return tree, nil
}

func (tree *polynomialProductTree998244353) nodePolynomial(node int) []uint32 {
	start := tree.offsets[node]
	return tree.coefficients[start : start+tree.lengths[node]]
}

func (tree *polynomialProductTree998244353) evaluate(polynomial, points []uint32, node, low, high int, values []uint32) error {
	if low >= tree.pointCount {
		return nil
	}
	activeHigh := min(high, tree.pointCount)
	if activeHigh-low == 1 {
		values[low] = evaluatePolynomial998244353(polynomial, points[low])
		return nil
	}

	product := tree.nodePolynomial(node)
	var remainder []uint32
	if len(polynomial) >= len(product) {
		_, dividedRemainder, err := PolynomialDivMod998244353(polynomial, product)
		if err != nil {
			return err
		}
		remainder = dividedRemainder
	} else {
		remainder = normalizePolynomial998244353(polynomial)
	}
	middle := low + (high-low)/2
	if err := tree.evaluate(remainder, points, node*2, low, middle, values); err != nil {
		return err
	}
	return tree.evaluate(remainder, points, node*2+1, middle, high, values)
}

func evaluatePolynomial998244353(coefficients []uint32, point uint32) uint32 {
	point %= NTT998244353Mod
	var value uint32
	for index := len(coefficients) - 1; index >= 0; index-- {
		value = addMod998244353(ntt998244353Multiply(value, point), coefficients[index]%NTT998244353Mod)
	}
	return value
}
