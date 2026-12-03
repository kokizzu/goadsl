package collections

import (
	"errors"
	"math/rand"
	"strconv"
	"strings"
	"testing"
)

func TestImplicitTreapSequenceAndOrderedFolds(t *testing.T) {
	tree, err := NewImplicitTreap([]string{"a", "b", "c", "d"}, "", func(a, b string) string { return a + b }, 123)
	if err != nil {
		t.Fatal(err)
	}
	if got := tree.AllFold(); got != "abcd" {
		t.Fatalf("all fold = %q, want abcd", got)
	}
	if got, ok := tree.Fold(1, 4); !ok || got != "bcd" {
		t.Fatalf("range fold = %q, %v; want bcd", got, ok)
	}
	if !tree.Reverse(1, 4) || tree.AllFold() != "adcb" {
		t.Fatalf("reversed sequence fold = %q; want adcb", tree.AllFold())
	}
	if !tree.Insert(2, "x") || tree.AllFold() != "adxcb" {
		t.Fatalf("inserted sequence fold = %q; want adxcb", tree.AllFold())
	}
	if value, ok := tree.Delete(3); !ok || value != "c" || tree.AllFold() != "adxb" {
		t.Fatalf("deleted value = %q, %v; sequence fold = %q", value, ok, tree.AllFold())
	}
	if !tree.Set(2, "z") || tree.AllFold() != "adzb" {
		t.Fatalf("set sequence fold = %q; want adzb", tree.AllFold())
	}
	if value, ok := tree.At(2); !ok || value != "z" {
		t.Fatalf("value at 2 = %q, %v; want z", value, ok)
	}
	if value, ok := tree.Fold(2, 2); !ok || value != "" {
		t.Fatalf("empty fold = %q, %v", value, ok)
	}
	if tree.Reverse(-1, 2) || tree.Reverse(3, 2) || tree.Reverse(0, 5) || tree.Insert(5, "x") || tree.Set(-1, "x") {
		t.Fatal("invalid mutation was accepted")
	}
	if _, ok := tree.Delete(4); ok {
		t.Fatal("out-of-range deletion succeeded")
	}
	if _, ok := tree.Fold(0, 5); ok {
		t.Fatal("out-of-range fold succeeded")
	}
	if tree.Len() != 4 || tree.AllFold() != "adzb" {
		t.Fatalf("invalid operation changed sequence: len=%d fold=%q", tree.Len(), tree.AllFold())
	}
	if _, err := NewImplicitTreap([]int(nil), 0, nil, 1); !errors.Is(err, ErrImplicitTreapCombine) {
		t.Fatalf("nil combine error = %v", err)
	}
}

func TestImplicitTreapAgainstSliceModel(t *testing.T) {
	tree, err := NewImplicitTreap([]string(nil), "", func(a, b string) string { return a + b }, 20261204)
	if err != nil {
		t.Fatal(err)
	}
	rng := rand.New(rand.NewSource(20261204))
	values := make([]string, 0)
	for step := 0; step < 2000; step++ {
		switch rng.Intn(5) {
		case 0:
			index := rng.Intn(len(values) + 1)
			value := strconv.Itoa(rng.Intn(10))
			if !tree.Insert(index, value) {
				t.Fatalf("step %d: insert at %d failed", step, index)
			}
			values = append(values, "")
			copy(values[index+1:], values[index:])
			values[index] = value
		case 1:
			if len(values) > 0 {
				index := rng.Intn(len(values))
				got, ok := tree.Delete(index)
				if !ok || got != values[index] {
					t.Fatalf("step %d: delete(%d) = %q, %v; want %q", step, index, got, ok, values[index])
				}
				values = append(values[:index], values[index+1:]...)
			}
		case 2:
			if len(values) > 0 {
				index := rng.Intn(len(values))
				value := strconv.Itoa(rng.Intn(10))
				if !tree.Set(index, value) {
					t.Fatalf("step %d: set(%d) failed", step, index)
				}
				values[index] = value
			}
		case 3:
			start := rng.Intn(len(values) + 1)
			end := start + rng.Intn(len(values)-start+1)
			if !tree.Reverse(start, end) {
				t.Fatalf("step %d: reverse(%d, %d) failed", step, start, end)
			}
			for left, right := start, end-1; left < right; left, right = left+1, right-1 {
				values[left], values[right] = values[right], values[left]
			}
		case 4:
			start := rng.Intn(len(values) + 1)
			end := start + rng.Intn(len(values)-start+1)
			got, ok := tree.Fold(start, end)
			want := strings.Join(values[start:end], "")
			if !ok || got != want {
				t.Fatalf("step %d: fold(%d, %d) = %q, %v; want %q", step, start, end, got, ok, want)
			}
		}

		if tree.Len() != len(values) || tree.AllFold() != strings.Join(values, "") {
			t.Fatalf("step %d: len=%d fold=%q; want len=%d fold=%q", step, tree.Len(), tree.AllFold(), len(values), strings.Join(values, ""))
		}
		for index, want := range values {
			if got, ok := tree.At(index); !ok || got != want {
				t.Fatalf("step %d: At(%d) = %q, %v; want %q", step, index, got, ok, want)
			}
		}
	}
}
