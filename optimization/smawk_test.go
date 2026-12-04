package optimization

import (
	"errors"
	"math/rand"
	"reflect"
	"testing"
)

type smawkTestValue struct {
	cost int
	key  string
}

func smawkQuadraticValue(targets []int, row, column int) smawkTestValue {
	delta := 2*column - targets[row]
	return smawkTestValue{cost: delta * delta, key: "value"}
}

func smawkCostLess(first, second smawkTestValue) bool {
	return first.cost < second.cost
}

func TestSMAWKRowMinimaTieAndGenericValues(t *testing.T) {
	targets := []int{0, 1, 2, 5, 8}
	got, err := SMAWKRowMinima(len(targets), 5, targets, smawkQuadraticValue, smawkCostLess)
	if err != nil {
		t.Fatal(err)
	}
	want := []int{0, 0, 1, 2, 4}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("SMAWKRowMinima() = %v; want %v", got, want)
	}
}

func TestSMAWKRowMinimaAgainstBruteForce(t *testing.T) {
	rng := rand.New(rand.NewSource(19870322))
	for trial := 0; trial < 500; trial++ {
		rowCount := 1 + rng.Intn(24)
		columnCount := 1 + rng.Intn(24)
		targets := make([]int, rowCount)
		target := 0
		for row := range targets {
			target += rng.Intn(3)
			if target > 2*(columnCount-1) {
				target = 2 * (columnCount - 1)
			}
			targets[row] = target
		}

		got, err := SMAWKRowMinima(rowCount, columnCount, targets, smawkQuadraticValue, smawkCostLess)
		if err != nil {
			t.Fatalf("trial %d: %v", trial, err)
		}
		for row := 0; row < rowCount; row++ {
			want := 0
			for column := 1; column < columnCount; column++ {
				if smawkQuadraticValue(targets, row, column).cost < smawkQuadraticValue(targets, row, want).cost {
					want = column
				}
			}
			if got[row] != want {
				t.Fatalf("trial %d row %d: got column %d; want %d (targets %v)", trial, row, got[row], want, targets)
			}
		}
	}
}

func TestSMAWKRowMinimaUsesLinearValueQueries(t *testing.T) {
	const rows, columns = 1200, 1600
	targets := make([]int, rows)
	for row := range targets {
		targets[row] = row
	}
	queries := 0
	value := func(targets []int, row, column int) int {
		queries++
		delta := 2*column - targets[row]
		return delta * delta
	}
	minima, err := SMAWKRowMinima(rows, columns, targets, value, func(first, second int) bool { return first < second })
	if err != nil {
		t.Fatal(err)
	}
	if queries > 16*(rows+columns) {
		t.Fatalf("SMAWK evaluated %d matrix values; want O(rows+columns)", queries)
	}
	for row, column := range minima {
		want := targets[row] / 2
		if want >= columns {
			want = columns - 1
		}
		if column != want {
			t.Fatalf("row %d minimum = %d; want %d", row, column, want)
		}
	}
}

func TestSMAWKRowMinimaEmptyAndInvalidInputs(t *testing.T) {
	value := func(targets []int, row, column int) int { return column }
	less := func(first, second int) bool { return first < second }
	if got, err := SMAWKRowMinima(0, 4, []int(nil), value, less); err != nil || len(got) != 0 {
		t.Fatalf("zero rows = %v, %v; want empty, nil", got, err)
	}
	if got, err := SMAWKRowMinima(3, 0, []int(nil), value, less); err != nil || !reflect.DeepEqual(got, []int{-1, -1, -1}) {
		t.Fatalf("zero columns = %v, %v; want [-1 -1 -1], nil", got, err)
	}
	if _, err := SMAWKRowMinima(-1, 2, []int(nil), value, less); !errors.Is(err, ErrSMAWKInvalidDimensions) {
		t.Fatalf("negative rows error = %v; want %v", err, ErrSMAWKInvalidDimensions)
	}
	if _, err := SMAWKRowMinima(1, -1, []int(nil), value, less); !errors.Is(err, ErrSMAWKInvalidDimensions) {
		t.Fatalf("negative columns error = %v; want %v", err, ErrSMAWKInvalidDimensions)
	}
	if _, err := SMAWKRowMinima[int](1, 1, []int(nil), nil, less); !errors.Is(err, ErrSMAWKNilFunction) {
		t.Fatalf("nil value function error = %v; want %v", err, ErrSMAWKNilFunction)
	}
	if _, err := SMAWKRowMinima[int](1, 1, []int(nil), value, nil); !errors.Is(err, ErrSMAWKNilFunction) {
		t.Fatalf("nil comparator error = %v; want %v", err, ErrSMAWKNilFunction)
	}
}
