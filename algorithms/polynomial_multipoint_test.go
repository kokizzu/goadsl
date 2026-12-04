package algorithms

import (
	"math/rand"
	"slices"
	"testing"
)

func TestPolynomialEvaluateMany998244353Fixtures(t *testing.T) {
	points := []uint32{0, 1, 2, NTT998244353Mod - 1, 1}
	got, err := PolynomialEvaluateMany998244353([]uint32{1, 2, 3}, points)
	if err != nil {
		t.Fatal(err)
	}
	if want := []uint32{1, 6, 17, 2, 6}; !slices.Equal(got, want) {
		t.Fatalf("multipoint evaluation = %v; want %v", got, want)
	}
	if got, err := PolynomialEvaluateMany998244353(nil, points); err != nil || !slices.Equal(got, make([]uint32, len(points))) {
		t.Fatalf("zero polynomial evaluations = %v, %v", got, err)
	}
	if got, err := PolynomialEvaluateMany998244353([]uint32{7}, nil); err != nil || len(got) != 0 {
		t.Fatalf("empty point list = %v, %v; want empty, nil", got, err)
	}
	if got, err := PolynomialEvaluateMany998244353([]uint32{NTT998244353Mod + 2, 1}, []uint32{2}); err != nil || !slices.Equal(got, []uint32{4}) {
		t.Fatalf("normalized coefficients = %v, %v; want [4], nil", got, err)
	}
}

func TestPolynomialEvaluateMany998244353AgainstHorner(t *testing.T) {
	rng := rand.New(rand.NewSource(20261214))
	for trial := 0; trial < 300; trial++ {
		coefficients := make([]uint32, rng.Intn(160))
		points := make([]uint32, rng.Intn(80))
		for index := range coefficients {
			coefficients[index] = uint32(rng.Uint64())
		}
		for index := range points {
			points[index] = uint32(rng.Uint64())
		}
		originalCoefficients := slices.Clone(coefficients)
		originalPoints := slices.Clone(points)
		got, err := PolynomialEvaluateMany998244353(coefficients, points)
		if err != nil {
			t.Fatalf("trial %d: %v", trial, err)
		}
		want := make([]uint32, len(points))
		for index, point := range points {
			want[index] = evaluatePolynomial998244353(coefficients, point)
		}
		if !slices.Equal(got, want) {
			t.Fatalf("trial %d evaluations differ\ncoefficients=%v\npoints=%v\ngot=%v\nwant=%v", trial, coefficients, points, got, want)
		}
		if !slices.Equal(coefficients, originalCoefficients) || !slices.Equal(points, originalPoints) {
			t.Fatalf("trial %d: input arrays were modified", trial)
		}
	}
}
