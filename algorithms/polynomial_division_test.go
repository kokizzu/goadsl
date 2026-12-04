package algorithms

import (
	"math/rand"
	"slices"
	"testing"
)

func TestPolynomialDivMod998244353FixturesAndNormalization(t *testing.T) {
	quotient, remainder, err := PolynomialDivMod998244353([]uint32{1, 2, 3, 4}, []uint32{1, 1})
	if err != nil {
		t.Fatal(err)
	}
	if want := []uint32{3, NTT998244353Mod - 1, 4}; !slices.Equal(quotient, want) {
		t.Fatalf("quotient = %v; want %v", quotient, want)
	}
	if want := []uint32{NTT998244353Mod - 2}; !slices.Equal(remainder, want) {
		t.Fatalf("remainder = %v; want %v", remainder, want)
	}
	quotient, remainder, err = PolynomialDivMod998244353([]uint32{12, 18, 0}, []uint32{6, 0})
	if err != nil {
		t.Fatal(err)
	}
	if !slices.Equal(quotient, []uint32{2, 3}) || len(remainder) != 0 {
		t.Fatalf("constant divisor: quotient=%v remainder=%v", quotient, remainder)
	}
	quotient, remainder, err = PolynomialDivMod998244353([]uint32{5, 7, 0}, []uint32{1, 2, 3, 0})
	if err != nil || len(quotient) != 0 || !slices.Equal(remainder, []uint32{5, 7}) {
		t.Fatalf("lower-degree dividend: quotient=%v remainder=%v err=%v", quotient, remainder, err)
	}
	quotient, remainder, err = PolynomialDivMod998244353([]uint32{0, NTT998244353Mod}, []uint32{9})
	if err != nil || len(quotient) != 0 || len(remainder) != 0 {
		t.Fatalf("zero polynomial division: quotient=%v remainder=%v err=%v", quotient, remainder, err)
	}
	if _, _, err := PolynomialDivMod998244353([]uint32{1}, []uint32{0, NTT998244353Mod}); err != ErrPolynomialDivisionByZero {
		t.Fatalf("zero divisor error = %v", err)
	}
}

func TestPolynomialDivMod998244353AgainstLongDivision(t *testing.T) {
	rng := rand.New(rand.NewSource(20261213))
	for trial := 0; trial < 400; trial++ {
		dividend := make([]uint32, rng.Intn(128))
		divisor := make([]uint32, 1+rng.Intn(64))
		for index := range dividend {
			dividend[index] = uint32(rng.Uint64())
		}
		for index := range divisor {
			divisor[index] = uint32(rng.Uint64())
		}
		if divisor[len(divisor)-1]%NTT998244353Mod == 0 {
			divisor[len(divisor)-1] = 1
		}
		gotQuotient, gotRemainder, err := PolynomialDivMod998244353(dividend, divisor)
		if err != nil {
			t.Fatalf("trial %d: %v", trial, err)
		}
		wantQuotient, wantRemainder := quadraticPolynomialDivMod998244353(dividend, divisor)
		if !slices.Equal(gotQuotient, wantQuotient) || !slices.Equal(gotRemainder, wantRemainder) {
			t.Fatalf("trial %d division differs\ndividend=%v\ndivisor=%v\ngot quotient=%v remainder=%v\nwant quotient=%v remainder=%v", trial, dividend, divisor, gotQuotient, gotRemainder, wantQuotient, wantRemainder)
		}
	}
}

func quadraticPolynomialDivMod998244353(dividend, divisor []uint32) ([]uint32, []uint32) {
	a := normalizePolynomial998244353(dividend)
	b := normalizePolynomial998244353(divisor)
	if len(a) < len(b) {
		return []uint32{}, a
	}
	quotient := make([]uint32, len(a)-len(b)+1)
	inverseLeading := ntt998244353Power(b[len(b)-1], NTT998244353Mod-2)
	for len(a) >= len(b) {
		shift := len(a) - len(b)
		factor := ntt998244353Multiply(a[len(a)-1], inverseLeading)
		quotient[shift] = factor
		for index, coefficient := range b {
			product := ntt998244353Multiply(factor, coefficient)
			a[shift+index] = subtractMod998244353(a[shift+index], product)
		}
		a = trimPolynomial998244353(a)
	}
	return trimPolynomial998244353(quotient), a
}
