package algorithms

import (
	"math/rand"
	"testing"
)

func TestLinearRecurrenceBostanMoriFixtures(t *testing.T) {
	initial := []uint32{0, 1}
	recurrence := []uint32{1, 1}
	want := []uint32{0, 1, 1, 2, 3, 5, 8, 13, 21, 34, 55}
	for n, expected := range want {
		got, err := LinearRecurrenceNth998244353(initial, recurrence, uint64(n))
		if err != nil || got != expected {
			t.Fatalf("Fibonacci term %d = %d, %v; want %d", n, got, err, expected)
		}
	}
	got, err := LinearRecurrenceNth998244353([]uint32{3}, []uint32{2}, 100)
	if err != nil || got != 3*ntt998244353Power(2, 100)%NTT998244353Mod {
		t.Fatalf("geometric recurrence term 100 = %d, %v", got, err)
	}
	largeIndex := uint64(1_000_000_000_000_000_007)
	got, err = LinearRecurrenceNth998244353(initial, recurrence, largeIndex)
	if err != nil {
		t.Fatal(err)
	}
	if want := fibonacciPair998244353(largeIndex).first; got != want {
		t.Fatalf("large Fibonacci term = %d; want %d", got, want)
	}
}

func TestLinearRecurrenceBostanMoriRandomizedAgainstDirectRecurrence(t *testing.T) {
	rng := rand.New(rand.NewSource(20261208))
	for trial := 0; trial < 300; trial++ {
		order := 1 + rng.Intn(10)
		initial := make([]uint32, order)
		recurrence := make([]uint32, order)
		for index := range initial {
			initial[index] = uint32(rng.Uint64())
			recurrence[index] = uint32(rng.Uint64())
		}
		n := order + rng.Intn(300)
		want := directLinearRecurrence998244353(initial, recurrence, n)
		got, err := LinearRecurrenceNth998244353(initial, recurrence, uint64(n))
		if err != nil {
			t.Fatalf("trial %d: %v", trial, err)
		}
		if got != want {
			t.Fatalf("trial %d order %d term %d = %d; want %d", trial, order, n, got, want)
		}
	}
}

func TestLinearRecurrenceBostanMoriValidationAndNormalization(t *testing.T) {
	if _, err := LinearRecurrenceNth998244353(nil, nil, 0); err != ErrInvalidLinearRecurrence {
		t.Fatalf("empty recurrence error = %v", err)
	}
	if _, err := LinearRecurrenceNth998244353([]uint32{1}, []uint32{1, 2}, 0); err != ErrInvalidLinearRecurrence {
		t.Fatalf("mismatched recurrence error = %v", err)
	}
	if linearRecurrenceOrderFits(ntt998244353MaxLength/2) || !linearRecurrenceOrderFits(ntt998244353MaxLength/2-1) {
		t.Fatal("recurrence order validation disagrees at the NTT boundary")
	}
	got, err := LinearRecurrenceNth998244353([]uint32{NTT998244353Mod + 7}, []uint32{NTT998244353Mod + 2}, 0)
	if err != nil || got != 7 {
		t.Fatalf("normalized initial term = %d, %v; want 7, nil", got, err)
	}
}

func directLinearRecurrence998244353(initial, recurrence []uint32, n int) uint32 {
	sequence := make([]uint32, n+1)
	for index, value := range initial {
		if index <= n {
			sequence[index] = value % NTT998244353Mod
		}
	}
	for index := len(initial); index <= n; index++ {
		var value uint64
		for offset, coefficient := range recurrence {
			term := ntt998244353Multiply(coefficient%NTT998244353Mod, sequence[index-offset-1])
			value = (value + uint64(term)) % uint64(NTT998244353Mod)
		}
		sequence[index] = uint32(value)
	}
	return sequence[n]
}

type fibonacciPair998244353Result struct {
	first, second uint32
}

func fibonacciPair998244353(n uint64) fibonacciPair998244353Result {
	if n == 0 {
		return fibonacciPair998244353Result{second: 1}
	}
	pair := fibonacciPair998244353(n >> 1)
	a := uint64(pair.first)
	b := uint64(pair.second)
	modulus := uint64(NTT998244353Mod)
	double := (2*b + modulus - a) % modulus
	c := a * double % modulus
	d := (a*a + b*b) % modulus
	if n&1 == 0 {
		return fibonacciPair998244353Result{first: uint32(c), second: uint32(d)}
	}
	return fibonacciPair998244353Result{first: uint32(d), second: uint32((c + d) % modulus)}
}
