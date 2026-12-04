package algorithms

import (
	"errors"
	"math"
	"slices"
	"testing"
)

func TestIsPrimeUint64Fixtures(t *testing.T) {
	for _, value := range []uint64{0, 1, 4, 9, 341550071728321, 3825123056546413051, math.MaxUint64} {
		if IsPrimeUint64(value) {
			t.Errorf("IsPrimeUint64(%d) = true; want composite", value)
		}
	}
	for _, value := range []uint64{2, 3, 37, 1_000_003, 18_446_744_073_709_551_557} {
		if !IsPrimeUint64(value) {
			t.Errorf("IsPrimeUint64(%d) = false; want prime", value)
		}
	}
}

func TestIsPrimeUint64AgainstTrialDivision(t *testing.T) {
	for value := uint64(0); value <= 10_000; value++ {
		want := value >= 2
		for divisor := uint64(2); want && divisor <= value/divisor; divisor++ {
			if value%divisor == 0 {
				want = false
			}
		}
		if got := IsPrimeUint64(value); got != want {
			t.Fatalf("IsPrimeUint64(%d) = %v; want %v", value, got, want)
		}
	}
}

func TestFactorizeUint64Fixtures(t *testing.T) {
	for _, fixture := range []struct {
		value uint64
		want  []uint64
	}{
		{value: 1, want: []uint64{}},
		{value: 2, want: []uint64{2}},
		{value: 600_851_475_143, want: []uint64{71, 839, 1471, 6857}},
		{value: 1_000_036_000_099, want: []uint64{1_000_003, 1_000_033}},
		{value: uint64(1) << 63, want: repeatedUint64(2, 63)},
		{value: 18_446_744_073_709_551_557, want: []uint64{18_446_744_073_709_551_557}},
	} {
		got, err := FactorizeUint64(fixture.value)
		if err != nil || !slices.Equal(got, fixture.want) {
			t.Fatalf("FactorizeUint64(%d) = %v, %v; want %v", fixture.value, got, err, fixture.want)
		}
		assertFactorization(t, fixture.value, got)
	}
	if got, err := FactorizeUint64(0); !errors.Is(err, ErrFactorizationZero) || got != nil {
		t.Fatalf("FactorizeUint64(0) = %v, %v; want zero-input error", got, err)
	}
}

func repeatedUint64(value uint64, count int) []uint64 {
	values := make([]uint64, count)
	for index := range values {
		values[index] = value
	}
	return values
}

func assertFactorization(t *testing.T, value uint64, factors []uint64) {
	t.Helper()
	remaining := value
	for _, factor := range factors {
		if !IsPrimeUint64(factor) || remaining%factor != 0 {
			t.Fatalf("invalid factor %d in factorization of %d: %v", factor, value, factors)
		}
		remaining /= factor
	}
	if remaining != 1 {
		t.Fatalf("factors %v leave remainder %d for %d", factors, remaining, value)
	}
}
