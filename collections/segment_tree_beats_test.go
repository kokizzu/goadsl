package collections

import (
	"math"
	"math/rand"
	"testing"
)

func TestSegmentTreeBeatsKnownUpdatesAndBounds(t *testing.T) {
	values := []int64{5, 1, 7, 3, 9, 2}
	tree, err := NewSegmentTreeBeats(values)
	if err != nil {
		t.Fatal(err)
	}
	if tree.Len() != len(values) || !tree.Chmin(1, 5, 4) || !tree.Chmax(0, 4, 3) {
		t.Fatal("valid construction or range update failed")
	}
	for _, test := range []struct {
		start, end int
		minimum    int64
		maximum    int64
	}{{0, 6, 2, 5}, {1, 5, 3, 4}, {2, 3, 4, 4}} {
		if minimum, maximum, ok := tree.RangeMinMax(test.start, test.end); !ok || minimum != test.minimum || maximum != test.maximum {
			t.Errorf("RangeMinMax(%d,%d) = %d,%d,%t; want %d,%d", test.start, test.end, minimum, maximum, ok, test.minimum, test.maximum)
		}
	}
	if !tree.Chmin(3, 3, math.MinInt64) || !tree.Chmax(6, 6, math.MaxInt64) {
		t.Fatal("empty valid update failed")
	}
	if tree.Chmin(-1, 1, 0) || tree.Chmax(0, 7, 0) || tree.Chmin(4, 3, 0) {
		t.Fatal("invalid bounds were accepted")
	}
	if _, _, ok := tree.RangeMinMax(2, 2); ok {
		t.Fatal("empty query succeeded")
	}
	if _, _, ok := tree.RangeMinMax(-1, 2); ok {
		t.Fatal("empty or invalid query succeeded")
	}
}

func TestSegmentTreeBeatsAgainstSlice(t *testing.T) {
	rng := rand.New(rand.NewSource(20261204))
	values := make([]int64, 97)
	for index := range values {
		values[index] = int64(rng.Intn(101) - 50)
	}
	tree, err := NewSegmentTreeBeats(values)
	if err != nil {
		t.Fatal(err)
	}
	for step := 0; step < 4000; step++ {
		start := rng.Intn(len(values) + 1)
		end := start + rng.Intn(len(values)-start+1)
		limit := int64(rng.Intn(121) - 60)
		switch rng.Intn(3) {
		case 0:
			if !tree.Chmin(start, end, limit) {
				t.Fatalf("step %d: Chmin rejected valid bounds", step)
			}
			for index := start; index < end; index++ {
				if values[index] > limit {
					values[index] = limit
				}
			}
		case 1:
			if !tree.Chmax(start, end, limit) {
				t.Fatalf("step %d: Chmax rejected valid bounds", step)
			}
			for index := start; index < end; index++ {
				if values[index] < limit {
					values[index] = limit
				}
			}
		}
		queryStart := rng.Intn(len(values))
		queryEnd := queryStart + rng.Intn(len(values)-queryStart) + 1
		wantMin, wantMax := values[queryStart], values[queryStart]
		for _, value := range values[queryStart+1 : queryEnd] {
			if value < wantMin {
				wantMin = value
			}
			if value > wantMax {
				wantMax = value
			}
		}
		if gotMin, gotMax, ok := tree.RangeMinMax(queryStart, queryEnd); !ok || gotMin != wantMin || gotMax != wantMax {
			t.Fatalf("step %d: RangeMinMax(%d,%d) = %d,%d,%t; want %d,%d", step, queryStart, queryEnd, gotMin, gotMax, ok, wantMin, wantMax)
		}
	}
}

func TestSegmentTreeBeatsExtremeValuesAndDuplicates(t *testing.T) {
	values := []int64{math.MinInt64, math.MinInt64, 0, math.MaxInt64, math.MaxInt64}
	tree, err := NewSegmentTreeBeats(values)
	if err != nil {
		t.Fatal(err)
	}
	if !tree.Chmin(0, len(values), math.MaxInt64-1) || !tree.Chmax(0, len(values), math.MinInt64+1) {
		t.Fatal("extreme clamp failed")
	}
	if minimum, maximum, ok := tree.RangeMinMax(0, len(values)); !ok || minimum != math.MinInt64+1 || maximum != math.MaxInt64-1 {
		t.Fatalf("extreme range = %d,%d,%t", minimum, maximum, ok)
	}
}

func TestSegmentTreeBeatsEmptyAndNil(t *testing.T) {
	tree, err := NewSegmentTreeBeats(nil)
	if err != nil || tree.Len() != 0 {
		t.Fatalf("empty tree = %v, %v", tree, err)
	}
	if !tree.Chmin(0, 0, 1) || !tree.Chmax(0, 0, 1) {
		t.Fatal("empty tree rejected an empty update")
	}
	if tree.Chmin(0, 1, 1) || tree.Chmax(-1, 0, 1) {
		t.Fatal("empty tree accepted invalid update bounds")
	}
	if _, _, ok := tree.RangeMinMax(0, 0); ok {
		t.Fatal("empty range query succeeded")
	}
	var nilTree *SegmentTreeBeats
	if nilTree.Len() != 0 || nilTree.Chmin(0, 0, 0) || nilTree.Chmax(0, 0, 0) {
		t.Fatal("nil tree reported an operation success")
	}
}
