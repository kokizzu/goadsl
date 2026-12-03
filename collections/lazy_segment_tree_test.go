package collections

import (
	"errors"
	"math/rand"
	"testing"
)

type rangeSummary struct {
	sum   int64
	count int64
}

type affineAction struct {
	multiplier int64
	shift      int64
}

func combineRangeSummary(first, second rangeSummary) rangeSummary {
	return rangeSummary{sum: first.sum + second.sum, count: first.count + second.count}
}

func mapRangeSummary(action affineAction, summary rangeSummary) rangeSummary {
	return rangeSummary{sum: action.multiplier*summary.sum + action.shift*summary.count, count: summary.count}
}

func composeRangeActions(newAction, oldAction affineAction) affineAction {
	return affineAction{
		multiplier: newAction.multiplier * oldAction.multiplier,
		shift:      newAction.multiplier*oldAction.shift + newAction.shift,
	}
}

func buildRangeSummaries(values []int64) []rangeSummary {
	summaries := make([]rangeSummary, len(values))
	for i, value := range values {
		summaries[i] = rangeSummary{sum: value, count: 1}
	}
	return summaries
}

func TestLazySegmentTreeComposesActionsAndPushesForPointUpdates(t *testing.T) {
	values := []int64{1, 2, 3, 4, 5}
	tree, err := NewLazySegmentTree(buildRangeSummaries(values), rangeSummary{}, affineAction{multiplier: 1}, combineRangeSummary, mapRangeSummary, composeRangeActions)
	if err != nil {
		t.Fatal(err)
	}
	if !tree.Apply(0, 4, affineAction{multiplier: 2, shift: 1}) || !tree.Apply(0, 4, affineAction{multiplier: 3, shift: 4}) {
		t.Fatal("valid range action was rejected")
	}
	if got, ok := tree.Prod(0, 4); !ok || got != (rangeSummary{sum: 88, count: 4}) {
		t.Fatalf("composed Prod(0, 4) = %+v, %v; want sum 88 count 4", got, ok)
	}
	if got := tree.AllProd(); got != (rangeSummary{sum: 93, count: 5}) {
		t.Fatalf("AllProd() = %+v; want sum 93 count 5", got)
	}
	if !tree.Apply(1, 3, affineAction{shift: 5}) {
		t.Fatal("partial range action was rejected")
	}
	if got, ok := tree.Get(2); !ok || got != (rangeSummary{sum: 5, count: 1}) {
		t.Fatalf("Get(2) after lazy action = %+v, %v", got, ok)
	}
	if !tree.Set(2, rangeSummary{sum: 9, count: 1}) {
		t.Fatal("Set rejected a valid index")
	}
	if got, ok := tree.Prod(1, 4); !ok || got != (rangeSummary{sum: 45, count: 3}) {
		t.Fatalf("Prod after Set = %+v, %v; want sum 45 count 3", got, ok)
	}
	if !tree.Apply(3, 3, affineAction{multiplier: 9}) {
		t.Fatal("empty valid range was rejected")
	}
}

func TestLazySegmentTreeAgainstSlice(t *testing.T) {
	rng := rand.New(rand.NewSource(11923))
	values := make([]int64, 61)
	for i := range values {
		values[i] = int64(rng.Intn(41) - 20)
	}
	tree, err := NewLazySegmentTree(buildRangeSummaries(values), rangeSummary{}, affineAction{multiplier: 1}, combineRangeSummary, mapRangeSummary, composeRangeActions)
	if err != nil {
		t.Fatal(err)
	}
	for step := 0; step < 600; step++ {
		start := rng.Intn(len(values) + 1)
		end := start + rng.Intn(len(values)-start+1)
		switch rng.Intn(3) {
		case 0:
			action := affineAction{multiplier: int64(rng.Intn(2)), shift: int64(rng.Intn(7) - 3)}
			if !tree.Apply(start, end, action) {
				t.Fatalf("step %d: Apply(%d, %d) rejected", step, start, end)
			}
			for i := start; i < end; i++ {
				values[i] = action.multiplier*values[i] + action.shift
			}
		case 1:
			if start == len(values) {
				continue
			}
			value := int64(rng.Intn(41) - 20)
			values[start] = value
			if !tree.Set(start, rangeSummary{sum: value, count: 1}) {
				t.Fatalf("step %d: Set(%d) rejected", step, start)
			}
		case 2:
			var sum int64
			for i := start; i < end; i++ {
				sum += values[i]
			}
			if got, ok := tree.Prod(start, end); !ok || got != (rangeSummary{sum: sum, count: int64(end - start)}) {
				t.Fatalf("step %d: Prod(%d, %d) = %+v, %v; want sum %d count %d", step, start, end, got, ok, sum, end-start)
			}
		}
		for _, bounds := range [][2]int{{0, len(values)}, {start, end}} {
			var sum int64
			for i := bounds[0]; i < bounds[1]; i++ {
				sum += values[i]
			}
			if got, ok := tree.Prod(bounds[0], bounds[1]); !ok || got != (rangeSummary{sum: sum, count: int64(bounds[1] - bounds[0])}) {
				t.Fatalf("step %d: Prod(%d, %d) = %+v, %v; want sum %d count %d", step, bounds[0], bounds[1], got, ok, sum, bounds[1]-bounds[0])
			}
		}
	}
}

func TestLazySegmentTreeConstructorAndBounds(t *testing.T) {
	values := buildRangeSummaries(nil)
	if _, err := NewLazySegmentTree(values, rangeSummary{}, affineAction{multiplier: 1}, nil, mapRangeSummary, composeRangeActions); !errors.Is(err, ErrLazySegmentTreeOperations) {
		t.Fatalf("nil combine error = %v", err)
	}
	if _, err := NewLazySegmentTree(values, rangeSummary{}, affineAction{multiplier: 1}, combineRangeSummary, nil, composeRangeActions); !errors.Is(err, ErrLazySegmentTreeOperations) {
		t.Fatalf("nil mapping error = %v", err)
	}
	if _, err := NewLazySegmentTree(values, rangeSummary{}, affineAction{multiplier: 1}, combineRangeSummary, mapRangeSummary, nil); !errors.Is(err, ErrLazySegmentTreeOperations) {
		t.Fatalf("nil composition error = %v", err)
	}
	tree, err := NewLazySegmentTree(values, rangeSummary{}, affineAction{multiplier: 1}, combineRangeSummary, mapRangeSummary, composeRangeActions)
	if err != nil {
		t.Fatal(err)
	}
	if got, ok := tree.Prod(0, 0); !ok || got != (rangeSummary{}) || tree.AllProd() != (rangeSummary{}) {
		t.Fatalf("empty tree Prod/AllProd = %+v/%+v, %v", got, tree.AllProd(), ok)
	}
	if !tree.Apply(0, 0, affineAction{shift: 1}) {
		t.Fatal("empty range action was rejected")
	}
	if tree.Apply(-1, 0, affineAction{}) || tree.Apply(0, 1, affineAction{}) || tree.Set(0, rangeSummary{}) {
		t.Fatal("empty tree accepted invalid bounds")
	}
}
