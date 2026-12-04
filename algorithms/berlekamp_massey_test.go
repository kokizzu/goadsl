package algorithms

import (
	"math/rand"
	"slices"
	"testing"
)

func TestBerlekampMassey998244353Fixtures(t *testing.T) {
	fibonacci := make([]uint32, 24)
	fibonacci[0], fibonacci[1] = 0, 1
	for index := 2; index < len(fibonacci); index++ {
		fibonacci[index] = fibonacci[index-1] + fibonacci[index-2]
	}
	if got, want := BerlekampMassey998244353(fibonacci), []uint32{1, 1}; !slices.Equal(got, want) {
		t.Fatalf("Fibonacci recurrence = %v; want %v", got, want)
	}
	geometric := make([]uint32, 20)
	geometric[0] = 3
	for index := 1; index < len(geometric); index++ {
		geometric[index] = geometric[index-1] * 2
	}
	if got, want := BerlekampMassey998244353(geometric), []uint32{2}; !slices.Equal(got, want) {
		t.Fatalf("geometric recurrence = %v; want %v", got, want)
	}
	if got := BerlekampMassey998244353(make([]uint32, 32)); len(got) != 0 {
		t.Fatalf("zero sequence recurrence = %v; want empty", got)
	}
	if got := BerlekampMassey998244353(nil); len(got) != 0 {
		t.Fatalf("empty sequence recurrence = %v; want empty", got)
	}
}

func TestBerlekampMassey998244353RandomSequencesSatisfyRecoveredRecurrence(t *testing.T) {
	rng := rand.New(rand.NewSource(20261209))
	for trial := 0; trial < 300; trial++ {
		sequence := make([]uint32, rng.Intn(160))
		for index := range sequence {
			sequence[index] = uint32(rng.Uint64())
		}
		recurrence := BerlekampMassey998244353(sequence)
		for index := len(recurrence); index < len(sequence); index++ {
			got := recurrenceValue998244353(sequence, recurrence, index)
			want := sequence[index] % NTT998244353Mod
			if got != want {
				t.Fatalf("trial %d index %d: recovered recurrence gives %d; want %d", trial, index, got, want)
			}
		}
	}
}

func TestBerlekampMassey998244353RecoversAndExtendsGeneratedSequences(t *testing.T) {
	rng := rand.New(rand.NewSource(20261210))
	for trial := 0; trial < 200; trial++ {
		order := 1 + rng.Intn(10)
		initial := make([]uint32, order)
		recurrence := make([]uint32, order)
		for index := range initial {
			initial[index] = uint32(rng.Uint64())
			recurrence[index] = uint32(rng.Uint64())
		}
		initial[0] = 1
		observed := make([]uint32, order*8)
		for index, value := range initial {
			observed[index] = value % NTT998244353Mod
		}
		for index := order; index < len(observed); index++ {
			observed[index] = directLinearRecurrence998244353(observed[:order], recurrence, index)
		}

		trainingLength := order * 3
		found := BerlekampMassey998244353(observed[:trainingLength])
		if len(found) == 0 {
			t.Fatalf("trial %d: nonzero sequence produced empty recurrence", trial)
		}
		predicted := directLinearRecurrence998244353(observed[:len(found)], found, len(observed)-1)
		if predicted != observed[len(observed)-1] {
			t.Fatalf("trial %d: inferred recurrence predicts %d at final observed term; want %d", trial, predicted, observed[len(observed)-1])
		}
		for index := len(found); index < len(observed); index++ {
			if recurrenceValue998244353(observed, found, index) != observed[index] {
				t.Fatalf("trial %d: inferred recurrence diverges at term %d", trial, index)
			}
		}
		if got, err := LinearRecurrenceNth998244353(observed[:len(found)], found, uint64(len(observed)-1)); err != nil || got != observed[len(observed)-1] {
			t.Fatalf("trial %d: Bostan-Mori extension = %d, %v; want %d", trial, got, err, observed[len(observed)-1])
		}
	}
}

func recurrenceValue998244353(sequence, recurrence []uint32, index int) uint32 {
	var value uint64
	for offset, coefficient := range recurrence {
		term := ntt998244353Multiply(coefficient, sequence[index-offset-1]%NTT998244353Mod)
		value = (value + uint64(term)) % uint64(NTT998244353Mod)
	}
	return uint32(value)
}
