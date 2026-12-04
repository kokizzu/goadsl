package algorithms

import (
	"math/rand"
	"slices"
	"testing"
)

func TestFormalPowerSeriesDerivativeAndIntegral(t *testing.T) {
	coefficients := []uint32{7, 2, 3, NTT998244353Mod + 4}
	derivative := Derivative998244353(coefficients)
	if want := []uint32{2, 6, 12}; !slices.Equal(derivative, want) {
		t.Fatalf("Derivative998244353(%v) = %v; want %v", coefficients, derivative, want)
	}
	integral, err := Integral998244353(derivative)
	if err != nil {
		t.Fatal(err)
	}
	if want := []uint32{0, 2, 3, 4}; !slices.Equal(integral, want) {
		t.Fatalf("Integral998244353(%v) = %v; want %v", derivative, integral, want)
	}
	if got, err := Integral998244353(nil); err != nil || !slices.Equal(got, []uint32{0}) {
		t.Fatalf("Integral998244353(nil) = %v, %v; want [0], nil", got, err)
	}
	if got := Derivative998244353([]uint32{9}); len(got) != 0 {
		t.Fatalf("derivative of a constant = %v; want empty", got)
	}
}

func TestFormalPowerSeriesDerivativeIntegralRandomized(t *testing.T) {
	rng := rand.New(rand.NewSource(20261206))
	for trial := 0; trial < 300; trial++ {
		coefficients := make([]uint32, rng.Intn(128))
		for index := range coefficients {
			coefficients[index] = uint32(rng.Uint64())
		}
		integral, err := Integral998244353(Derivative998244353(coefficients))
		if err != nil {
			t.Fatalf("trial %d: %v", trial, err)
		}
		wantLength := len(coefficients)
		if wantLength == 0 {
			wantLength = 1
		}
		want := make([]uint32, wantLength)
		for index := 1; index < len(coefficients); index++ {
			want[index] = coefficients[index] % NTT998244353Mod
		}
		if !slices.Equal(integral, want) {
			t.Fatalf("trial %d: integrate(derivative(%v)) = %v; want %v", trial, coefficients, integral, want)
		}
	}
}

func TestFormalPowerSeriesInverseFixtures(t *testing.T) {
	for _, fixture := range []struct {
		coefficients []uint32
		length       int
		want         []uint32
	}{
		{coefficients: []uint32{1, 1}, length: 8, want: []uint32{1, 998244352, 1, 998244352, 1, 998244352, 1, 998244352}},
		{coefficients: []uint32{2}, length: 4, want: []uint32{499122177, 0, 0, 0}},
		{coefficients: []uint32{NTT998244353Mod + 2, 1}, length: 3, want: []uint32{499122177, 249561088, 873463809}},
	} {
		got, err := InverseSeries998244353(fixture.coefficients, fixture.length)
		if err != nil {
			t.Fatalf("InverseSeries998244353(%v, %d): %v", fixture.coefficients, fixture.length, err)
		}
		if !slices.Equal(got, fixture.want) {
			t.Errorf("InverseSeries998244353(%v, %d) = %v; want %v", fixture.coefficients, fixture.length, got, fixture.want)
		}
	}
	if got, err := InverseSeries998244353(nil, 0); err != nil || len(got) != 0 {
		t.Fatalf("zero-length inverse = %v, %v; want empty, nil", got, err)
	}
}

func TestFormalPowerSeriesInverseRandomizedAgainstProductIdentity(t *testing.T) {
	rng := rand.New(rand.NewSource(20261205))
	for trial := 0; trial < 300; trial++ {
		inputLength := rng.Intn(100)
		coefficients := make([]uint32, inputLength)
		for index := range coefficients {
			coefficients[index] = uint32(rng.Uint64())
		}
		if len(coefficients) == 0 {
			coefficients = append(coefficients, 1)
		}
		if coefficients[0]%NTT998244353Mod == 0 {
			coefficients[0] = 1
		}
		length := 1 + rng.Intn(128)
		inverse, err := InverseSeries998244353(coefficients, length)
		if err != nil {
			t.Fatalf("trial %d: %v", trial, err)
		}
		prefixLength := min(len(coefficients), length)
		product, err := Convolve998244353(coefficients[:prefixLength], inverse)
		if err != nil {
			t.Fatalf("trial %d product: %v", trial, err)
		}
		for degree := 0; degree < length; degree++ {
			want := uint32(0)
			if degree == 0 {
				want = 1
			}
			got := uint32(0)
			if degree < len(product) {
				got = product[degree]
			}
			if got != want {
				t.Fatalf("trial %d degree %d: A*inverse = %d; want %d", trial, degree, got, want)
			}
		}
	}
}

func TestFormalPowerSeriesErrorsAndNormalization(t *testing.T) {
	if _, err := InverseSeries998244353([]uint32{0, 1}, 3); err != ErrFormalSeriesZeroConstant {
		t.Fatalf("zero-constant inverse error = %v", err)
	}
	if _, err := InverseSeries998244353(nil, 1); err != ErrFormalSeriesZeroConstant {
		t.Fatalf("empty-series inverse error = %v", err)
	}
	if _, err := InverseSeries998244353([]uint32{1}, -1); err != ErrFormalSeriesTooLong {
		t.Fatalf("negative-length inverse error = %v", err)
	}
	if _, err := InverseSeries998244353([]uint32{1}, ntt998244353MaxLength/2+1); err != ErrFormalSeriesTooLong {
		t.Fatalf("oversized inverse error = %v", err)
	}
	if formalSeriesIntegralFits(int(NTT998244353Mod)) || formalSeriesIntegralFits(-1) || !formalSeriesIntegralFits(int(NTT998244353Mod)-1) {
		t.Fatal("formal integral length validation disagrees at the field characteristic")
	}
	if got, err := InverseSeries998244353([]uint32{1, NTT998244353Mod + 1}, 2); err != nil || !slices.Equal(got, []uint32{1, 998244352}) {
		t.Fatalf("normalized inverse = %v, %v; want [1 998244352], nil", got, err)
	}
}
