package collections

import (
	"errors"
	"math/rand"
	"testing"
)

type affineTransform struct {
	multiplier int64
	shift      int64
}

func composeTransforms(first, second affineTransform) affineTransform {
	return affineTransform{
		multiplier: first.multiplier * second.multiplier,
		shift:      first.shift*second.multiplier + second.shift,
	}
}

func TestSegmentTreePreservesNonCommutativeOrder(t *testing.T) {
	values := []affineTransform{{multiplier: 1, shift: 1}, {multiplier: 2}, {multiplier: 1, shift: 3}}
	tree, err := NewSegmentTree(values, affineTransform{multiplier: 1}, composeTransforms)
	if err != nil {
		t.Fatal(err)
	}
	values[0] = affineTransform{}
	if got, ok := tree.Prod(0, 2); !ok || got != (affineTransform{multiplier: 2, shift: 2}) {
		t.Fatalf("Prod(0, 2) = %+v, %v", got, ok)
	}
	if got := tree.AllProd(); got != (affineTransform{multiplier: 2, shift: 5}) {
		t.Fatalf("AllProd() = %+v", got)
	}
	if got, ok := tree.Get(0); !ok || got != (affineTransform{multiplier: 1, shift: 1}) {
		t.Fatalf("Get(0) = %+v, %v", got, ok)
	}
	if !tree.Set(1, affineTransform{multiplier: 1}) {
		t.Fatal("Set rejected a valid index")
	}
	if got, ok := tree.Prod(0, 2); !ok || got != (affineTransform{multiplier: 1, shift: 1}) {
		t.Fatalf("Prod after Set = %+v, %v", got, ok)
	}
}

func TestSegmentTreeBoundarySearch(t *testing.T) {
	tree, err := NewSegmentTree([]int64{2, 1, 3, 0, 4, 2}, int64(0), func(a, b int64) int64 { return a + b })
	if err != nil {
		t.Fatal(err)
	}
	withinFour := func(sum int64) bool { return sum <= 4 }
	if got, ok := tree.MaxRight(1, withinFour); !ok || got != 4 {
		t.Fatalf("MaxRight(1) = %d, %v; want 4, true", got, ok)
	}
	if got, ok := tree.MinLeft(5, withinFour); !ok || got != 3 {
		t.Fatalf("MinLeft(5) = %d, %v; want 3, true", got, ok)
	}
	if got, ok := tree.MaxRight(tree.Len(), withinFour); !ok || got != tree.Len() {
		t.Fatalf("MaxRight(Len()) = %d, %v", got, ok)
	}
	if got, ok := tree.MinLeft(0, withinFour); !ok || got != 0 {
		t.Fatalf("MinLeft(0) = %d, %v", got, ok)
	}
	if _, ok := tree.MaxRight(-1, withinFour); ok {
		t.Fatal("MaxRight accepted an invalid start")
	}
	if _, ok := tree.MinLeft(tree.Len()+1, withinFour); ok {
		t.Fatal("MinLeft accepted an invalid end")
	}
	if _, ok := tree.MaxRight(0, func(int64) bool { return false }); ok {
		t.Fatal("MaxRight accepted a predicate that rejects the identity")
	}
}

func TestSegmentTreeBoundarySearchAgainstSlice(t *testing.T) {
	rng := rand.New(rand.NewSource(76823))
	for trial := 0; trial < 120; trial++ {
		values := make([]int64, 1+rng.Intn(24))
		for i := range values {
			values[i] = int64(rng.Intn(9))
		}
		tree, err := NewSegmentTree(values, int64(0), func(a, b int64) int64 { return a + b })
		if err != nil {
			t.Fatal(err)
		}
		for limit := int64(0); limit <= 48; limit++ {
			withinLimit := func(sum int64) bool { return sum <= limit }
			for start := 0; start <= len(values); start++ {
				end, sum := start, int64(0)
				for end < len(values) && sum+values[end] <= limit {
					sum += values[end]
					end++
				}
				if got, ok := tree.MaxRight(start, withinLimit); !ok || got != end {
					t.Fatalf("trial %d limit %d MaxRight(%d) = %d, %v; want %d", trial, limit, start, got, ok, end)
				}
			}
			for end := 0; end <= len(values); end++ {
				start, sum := end, int64(0)
				for start > 0 && values[start-1]+sum <= limit {
					start--
					sum += values[start]
				}
				if got, ok := tree.MinLeft(end, withinLimit); !ok || got != start {
					t.Fatalf("trial %d limit %d MinLeft(%d) = %d, %v; want %d", trial, limit, end, got, ok, start)
				}
			}
		}
	}
}

func TestSegmentTreeAgainstSlice(t *testing.T) {
	rng := rand.New(rand.NewSource(314159))
	want := make([]int64, 73)
	for i := range want {
		want[i] = int64(rng.Intn(21))
	}
	tree, err := NewSegmentTree(want, int64(0), func(a, b int64) int64 { return a + b })
	if err != nil {
		t.Fatal(err)
	}
	for step := 0; step < 300; step++ {
		index := rng.Intn(len(want))
		want[index] = int64(rng.Intn(21))
		if !tree.Set(index, want[index]) {
			t.Fatalf("step %d: Set(%d) rejected", step, index)
		}
		var total int64
		for _, value := range want {
			total += value
		}
		if got := tree.AllProd(); got != total {
			t.Fatalf("step %d AllProd() = %d, want %d", step, got, total)
		}
		for start := 0; start <= len(want); start++ {
			var sum int64
			for end := start; end <= len(want); end++ {
				if end > start {
					sum += want[end-1]
				}
				if got, ok := tree.Prod(start, end); !ok || got != sum {
					t.Fatalf("step %d Prod(%d, %d) = %d, %v; want %d", step, start, end, got, ok, sum)
				}
			}
		}
	}
}

func TestSegmentTreeEmptyAndInvalidInput(t *testing.T) {
	if _, err := NewSegmentTree([]int64(nil), int64(0), nil); !errors.Is(err, ErrSegmentTreeOperation) {
		t.Fatalf("nil operation error = %v", err)
	}
	empty, err := NewSegmentTree([]int64(nil), int64(7), func(a, b int64) int64 { return a + b - 7 })
	if err != nil {
		t.Fatal(err)
	}
	if empty.Len() != 0 || empty.AllProd() != 7 {
		t.Fatalf("empty tree Len/AllProd = %d/%d", empty.Len(), empty.AllProd())
	}
	if got, ok := empty.Prod(0, 0); !ok || got != 7 {
		t.Fatalf("empty Prod = %d, %v", got, ok)
	}
	if empty.Set(0, 1) {
		t.Fatal("empty tree accepted Set")
	}
	if _, ok := empty.Get(0); ok {
		t.Fatal("empty tree accepted Get")
	}
	if _, ok := empty.Prod(0, 1); ok {
		t.Fatal("empty tree accepted an invalid range")
	}
}
