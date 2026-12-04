package collections

import (
	"errors"
	"math"
	"math/rand"
	"sort"
	"testing"
)

func TestEliasFanoAccessAndQueries(t *testing.T) {
	random := rand.New(rand.NewSource(41))
	fixtures := [][]uint64{
		nil,
		{},
		{0},
		{math.MaxUint64},
		{0, 0, 0, 0, 0},
		{math.MaxUint64 - 10, math.MaxUint64 - 10, math.MaxUint64 - 1, math.MaxUint64},
	}
	for _, length := range []int{2, 7, 63, 64, 65, 127, 128, 255, 256, 257, 511, 512, 513, 1025} {
		values := make([]uint64, length)
		var current uint64
		for i := range values {
			current += uint64(random.Intn(4))
			values[i] = current
		}
		fixtures = append(fixtures, values)
	}
	// This fixture selects a seven-bit lower part, forcing packed values to
	// straddle 64-bit word boundaries while the upper vector spans many words.
	crossing := make([]uint64, 128)
	for i := range crossing {
		crossing[i] = uint64(i * 128)
	}
	crossing[len(crossing)-1] = 16383
	fixtures = append(fixtures, crossing)
	spike := make([]uint64, 1025)
	spike[len(spike)-1] = math.MaxUint64
	fixtures = append(fixtures, spike)

	for fixtureNumber, values := range fixtures {
		index, err := NewEliasFano(values)
		if err != nil {
			t.Fatalf("fixture %d: NewEliasFano: %v", fixtureNumber, err)
		}
		if got := index.Len(); got != len(values) {
			t.Fatalf("fixture %d: Len() = %d, want %d", fixtureNumber, got, len(values))
		}
		for position, want := range values {
			got, ok := index.At(position)
			if !ok || got != want {
				t.Fatalf("fixture %d: At(%d) = %d, %v; want %d, true", fixtureNumber, position, got, ok, want)
			}
		}
		if _, ok := index.At(-1); ok {
			t.Fatalf("fixture %d: At(-1) succeeded", fixtureNumber)
		}
		if _, ok := index.At(len(values)); ok {
			t.Fatalf("fixture %d: At(Len()) succeeded", fixtureNumber)
		}

		queries := []uint64{0, 1, 127, 128, 16383, math.MaxUint64}
		for _, value := range values {
			queries = append(queries, value)
			if value > 0 {
				queries = append(queries, value-1)
			}
			if value < math.MaxUint64 {
				queries = append(queries, value+1)
			}
		}
		for _, query := range queries {
			wantLower := sort.Search(len(values), func(i int) bool { return values[i] >= query })
			if got := index.LowerBound(query); got != wantLower {
				t.Fatalf("fixture %d: LowerBound(%d) = %d, want %d", fixtureNumber, query, got, wantLower)
			}
			wantPosition := sort.Search(len(values), func(i int) bool { return values[i] > query }) - 1
			gotPosition, gotValue, gotOK := index.Predecessor(query)
			if wantPosition < 0 {
				if gotOK {
					t.Fatalf("fixture %d: Predecessor(%d) = (%d, %d, true), want no result", fixtureNumber, query, gotPosition, gotValue)
				}
				continue
			}
			if !gotOK || gotPosition != wantPosition || gotValue != values[wantPosition] {
				t.Fatalf("fixture %d: Predecessor(%d) = (%d, %d, %v), want (%d, %d, true)", fixtureNumber, query, gotPosition, gotValue, gotOK, wantPosition, values[wantPosition])
			}
		}
	}

	var nilIndex *EliasFano
	if nilIndex.Len() != 0 || nilIndex.LowerBound(7) != 0 {
		t.Fatal("nil EliasFano should behave as an empty index")
	}
	if _, _, ok := nilIndex.Predecessor(7); ok {
		t.Fatal("nil EliasFano has a predecessor")
	}
}

func TestEliasFanoRejectsDescendingInputAndCompressesDenseSequence(t *testing.T) {
	if _, err := NewEliasFano([]uint64{1, 3, 2}); !errors.Is(err, ErrEliasFanoOrder) {
		t.Fatalf("descending input error = %v, want %v", err, ErrEliasFanoOrder)
	}
	values := make([]uint64, 10000)
	for i := range values {
		values[i] = uint64(i)
	}
	index, err := NewEliasFano(values)
	if err != nil {
		t.Fatal(err)
	}
	if got, raw := index.EncodedBytes(), len(values)*8; got >= raw {
		t.Fatalf("dense sequence uses %d encoded bytes, want less than %d raw bytes", got, raw)
	}
}
