package algorithms

import (
	"math/rand"
	"slices"
	"testing"
)

func TestPolynomialInterpolate998244353FixturesAndValidation(t *testing.T) {
	points := []uint32{0, 1, 2}
	values := []uint32{1, 6, 17}
	got, err := PolynomialInterpolate998244353(points, values)
	if err != nil {
		t.Fatal(err)
	}
	if want := []uint32{1, 2, 3}; !slices.Equal(got, want) {
		t.Fatalf("interpolation = %v; want %v", got, want)
	}
	if got, err := PolynomialInterpolate998244353([]uint32{0}, []uint32{5}); err != nil || !slices.Equal(got, []uint32{5}) {
		t.Fatalf("single point interpolation = %v, %v; want [5], nil", got, err)
	}
	if got, err := PolynomialInterpolate998244353([]uint32{2, 3}, []uint32{0, 0}); err != nil || len(got) != 0 {
		t.Fatalf("zero interpolation = %v, %v; want empty, nil", got, err)
	}
	if got, err := PolynomialInterpolate998244353(nil, nil); err != nil || len(got) != 0 {
		t.Fatalf("empty interpolation = %v, %v; want empty, nil", got, err)
	}
	if _, err := PolynomialInterpolate998244353([]uint32{1}, nil); err != ErrPolynomialInterpolationLengthMismatch {
		t.Fatalf("mismatched lengths error = %v", err)
	}
	if _, err := PolynomialInterpolate998244353([]uint32{3, 3 + NTT998244353Mod}, []uint32{4, 5}); err != ErrPolynomialInterpolationDuplicatePoints {
		t.Fatalf("duplicate normalized points error = %v", err)
	}
}

func TestPolynomialInterpolate998244353RoundTripsRandomPolynomials(t *testing.T) {
	rng := rand.New(rand.NewSource(20261215))
	for trial := 0; trial < 250; trial++ {
		pointCount := rng.Intn(100)
		points := make([]uint32, 0, pointCount)
		seen := make(map[uint32]struct{}, pointCount)
		for len(points) < pointCount {
			point := uint32(rng.Uint64()) % NTT998244353Mod
			if _, exists := seen[point]; exists {
				continue
			}
			seen[point] = struct{}{}
			points = append(points, point)
		}
		coefficients := make([]uint32, 0)
		if pointCount > 0 {
			coefficients = make([]uint32, rng.Intn(pointCount+1))
			for index := range coefficients {
				coefficients[index] = uint32(rng.Uint64())
			}
		}
		values := make([]uint32, pointCount)
		for index, point := range points {
			values[index] = evaluatePolynomial998244353(coefficients, point)
		}
		originalPoints := slices.Clone(points)
		originalValues := slices.Clone(values)
		got, err := PolynomialInterpolate998244353(points, values)
		if err != nil {
			t.Fatalf("trial %d: %v", trial, err)
		}
		want := normalizePolynomial998244353(coefficients)
		if !slices.Equal(got, want) {
			t.Fatalf("trial %d interpolation differs\npoints=%v\nvalues=%v\ngot=%v\nwant=%v", trial, points, values, got, want)
		}
		if !slices.Equal(points, originalPoints) || !slices.Equal(values, originalValues) {
			t.Fatalf("trial %d: input arrays were modified", trial)
		}
	}
}
