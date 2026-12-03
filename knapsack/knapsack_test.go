package knapsack

import (
	"math"
	"testing"
)

func TestKnapsack01(t *testing.T) {
	items := []Item{{Weight: 6, Value: 30}, {Weight: 5, Value: 24}, {Weight: 5, Value: 20}, {Weight: 3, Value: 14}}
	value, selected, err := Knapsack01(items, 11)
	if err != nil || value != 54 || len(selected) != 2 || selected[0] != 0 || selected[1] != 1 {
		t.Fatalf("Knapsack01 = %d, %v, %v", value, selected, err)
	}
	zeroWeight, selected, err := Knapsack01([]Item{{Weight: 0, Value: 7}, {Weight: 0, Value: 5}, {Weight: 1, Value: 2}}, 0)
	if err != nil || zeroWeight != 12 || len(selected) != 2 {
		t.Fatalf("zero-weight 0/1 = %d, %v, %v", zeroWeight, selected, err)
	}
}

func TestKnapsackUnbounded(t *testing.T) {
	items := []Item{{Weight: 6, Value: 30}, {Weight: 5, Value: 24}, {Weight: 3, Value: 14}}
	value, counts, err := KnapsackUnbounded(items, 11)
	if err != nil || value != 54 || counts[0] != 1 || counts[1] != 1 || counts[2] != 0 {
		t.Fatalf("KnapsackUnbounded = %d, %v, %v", value, counts, err)
	}
	if _, _, err := KnapsackUnbounded([]Item{{Weight: 0, Value: 3}}, 10); err != ErrInvalidWeight {
		t.Fatalf("zero-weight unbounded error = %v", err)
	}
}

func TestKnapsackValueOverflow(t *testing.T) {
	items := []Item{{Weight: 1, Value: math.MaxInt64}, {Weight: 1, Value: 1}}
	if _, _, err := Knapsack01(items, 2); err != ErrValueOverflow {
		t.Fatalf("0/1 overflow error = %v", err)
	}
	if _, _, err := KnapsackUnbounded(items[:1], 2); err != ErrValueOverflow {
		t.Fatalf("unbounded overflow error = %v", err)
	}
}
