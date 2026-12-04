package algorithms

import "errors"

var (
	// ErrPolynomialInterpolationLengthMismatch reports different point and value counts.
	ErrPolynomialInterpolationLengthMismatch = errors.New("algorithms: polynomial interpolation point and value counts differ")
	// ErrPolynomialInterpolationDuplicatePoints reports points that are equal modulo 998244353.
	ErrPolynomialInterpolationDuplicatePoints = errors.New("algorithms: polynomial interpolation points must be distinct modulo 998244353")
)

// PolynomialInterpolate998244353 returns the unique polynomial of degree less
// than len(points) that takes values[i] at points[i], over the field modulo
// 998244353. Coefficients are returned in ascending degree order; the zero
// polynomial is an empty slice. Points and values are reduced modulo the field,
// and inputs are not modified. Duplicate points modulo the field and mismatched
// input lengths are rejected. The implementation uses a subproduct tree and
// fast Lagrange interpolation in O(M(n) log n) time, supporting up to 2^20
// points.
func PolynomialInterpolate998244353(points, values []uint32) ([]uint32, error) {
	if len(points) != len(values) {
		return nil, ErrPolynomialInterpolationLengthMismatch
	}
	if len(points) > polynomialMultipoint998244353MaxPoints {
		return nil, ErrPolynomialMultipointTooLong
	}
	if len(points) == 0 {
		return []uint32{}, nil
	}

	tree, err := newPolynomialProductTree998244353(points)
	if err != nil {
		return nil, err
	}
	root := tree.nodePolynomial(1)
	derivative := make([]uint32, len(root)-1)
	for degree := 1; degree < len(root); degree++ {
		derivative[degree-1] = ntt998244353Multiply(root[degree], uint32(degree)%NTT998244353Mod)
	}
	derivativeValues := make([]uint32, len(points))
	if err := tree.evaluate(derivative, points, 1, 0, tree.base, derivativeValues); err != nil {
		return nil, err
	}

	// Batch-invert P'(x_i) with one field inversion instead of one inversion
	// per point. A zero derivative identifies a repeated point in the field.
	prefixProducts := make([]uint32, len(points))
	product := uint32(1)
	for index, denominator := range derivativeValues {
		if denominator == 0 {
			return nil, ErrPolynomialInterpolationDuplicatePoints
		}
		prefixProducts[index] = product
		product = ntt998244353Multiply(product, denominator)
	}
	inverseProduct := ntt998244353Power(product, NTT998244353Mod-2)
	weights := make([]uint32, len(points))
	for index := len(points) - 1; index >= 0; index-- {
		inverseDerivative := ntt998244353Multiply(inverseProduct, prefixProducts[index])
		inverseProduct = ntt998244353Multiply(inverseProduct, derivativeValues[index])
		weights[index] = ntt998244353Multiply(values[index]%NTT998244353Mod, inverseDerivative)
	}

	// Each leaf starts with y_i/P'(x_i). Combining two children multiplies
	// each partial interpolant by the sibling's product polynomial and adds.
	interpolants := make([][]uint32, tree.base*2)
	for index, weight := range weights {
		interpolants[tree.base+index] = []uint32{weight}
	}
	for node := tree.base - 1; node > 0; node-- {
		leftNode, rightNode := node*2, node*2+1
		var leftTerm, rightTerm []uint32
		if len(interpolants[leftNode]) > 0 {
			leftTerm, err = Convolve998244353(interpolants[leftNode], tree.nodePolynomial(rightNode))
			if err != nil {
				return nil, err
			}
		}
		if len(interpolants[rightNode]) > 0 {
			rightTerm, err = Convolve998244353(interpolants[rightNode], tree.nodePolynomial(leftNode))
			if err != nil {
				return nil, err
			}
		}
		length := max(len(leftTerm), len(rightTerm))
		combined := make([]uint32, length)
		for index := range combined {
			if index < len(leftTerm) {
				combined[index] = leftTerm[index]
			}
			if index < len(rightTerm) {
				combined[index] = addMod998244353(combined[index], rightTerm[index])
			}
		}
		interpolants[node] = trimPolynomial998244353(combined)
	}
	return trimPolynomial998244353(interpolants[1]), nil
}
