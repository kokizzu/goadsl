package collections

import (
	"math/bits"
	"math/rand"
	"sort"
	"testing"
)

func TestVanEmdeBoasSetUniverseBoundaries(t *testing.T) {
	for _, width := range []int{1, 6, 7, 12, 13, 20} {
		t.Run(string(rune('A'+width)), func(t *testing.T) {
			set, err := NewVanEmdeBoasSet(width)
			if err != nil {
				t.Fatal(err)
			}
			maximum := (uint64(1) << width) - 1
			inserted := make([]uint64, 0, 4)
			for _, key := range []uint64{maximum, 0, maximum / 2, 1} {
				alreadyPresent := set.Contains(key)
				if set.Insert(key) == alreadyPresent {
					t.Fatalf("Insert(%d) result disagreed with existing membership", key)
				}
				if alreadyPresent {
					if set.Insert(key) {
						t.Fatalf("duplicate Insert(%d) succeeded", key)
					}
					continue
				}
				inserted = append(inserted, key)
				if set.Insert(key) {
					t.Fatalf("duplicate Insert(%d) succeeded", key)
				}
			}
			if set.Len() != uint64(len(inserted)) {
				t.Fatalf("Len() = %d", set.Len())
			}
			if got, ok := set.Min(); !ok || got != 0 {
				t.Fatalf("Min() = %d, %v; want 0, true", got, ok)
			}
			if got, ok := set.Max(); !ok || got != maximum {
				t.Fatalf("Max() = %d, %v; want %d, true", got, ok, maximum)
			}
			if got, ok := set.Predecessor(maximum + 1); !ok || got != maximum {
				t.Fatalf("Predecessor(outside) = %d, %v; want %d, true", got, ok, maximum)
			}
			if _, ok := set.Successor(maximum); ok {
				t.Fatal("Successor(maximum) succeeded")
			}
			for _, key := range inserted {
				if !set.Delete(key) || set.Delete(key) {
					t.Fatalf("Delete(%d) did not remove exactly once", key)
				}
			}
			if set.Len() != 0 {
				t.Fatalf("Len() after deleting all keys = %d", set.Len())
			}
			if _, ok := set.Min(); ok {
				t.Fatal("Min() succeeded on an empty set")
			}
			if _, ok := set.Max(); ok {
				t.Fatal("Max() succeeded on an empty set")
			}
			if !set.Insert(maximum) || !set.Insert(0) {
				t.Fatal("set did not reuse emptied clusters")
			}
			assertVanEmdeBoasInvariant(t, set.root)
		})
	}
}

func TestVanEmdeBoasSetRejectsInvalidUniverseAndKeys(t *testing.T) {
	for _, width := range []int{-1, 0, vanEmdeBoasMaxBits + 1} {
		if _, err := NewVanEmdeBoasSet(width); err != ErrVanEmdeBoasUniverse {
			t.Fatalf("NewVanEmdeBoasSet(%d) error = %v", width, err)
		}
	}
	set, err := NewVanEmdeBoasSet(8)
	if err != nil {
		t.Fatal(err)
	}
	if set.Insert(256) || set.Contains(256) || set.Delete(256) {
		t.Fatal("out-of-universe key was accepted")
	}
	if _, ok := set.Predecessor(0); ok {
		t.Fatal("Predecessor succeeded on an empty set")
	}
	if _, ok := set.Successor(0); ok {
		t.Fatal("Successor succeeded on an empty set")
	}
	var zero VanEmdeBoasSet
	if zero.Len() != 0 || zero.Insert(0) || zero.Contains(0) || zero.Delete(0) {
		t.Fatal("zero-value set should be safe and empty")
	}
}

func TestVanEmdeBoasSetStrictPredecessorAndSuccessor(t *testing.T) {
	set, err := NewVanEmdeBoasSet(10)
	if err != nil {
		t.Fatal(err)
	}
	for _, key := range []uint64{0, 1, 4, 9, 64, 65, 100, 511, 777, 1023} {
		set.Insert(key)
	}
	checks := []struct {
		query   uint64
		pred    uint64
		hasPred bool
		succ    uint64
		hasSucc bool
	}{
		{query: 0, succ: 1, hasSucc: true},
		{query: 1, pred: 0, hasPred: true, succ: 4, hasSucc: true},
		{query: 63, pred: 9, hasPred: true, succ: 64, hasSucc: true},
		{query: 64, pred: 9, hasPred: true, succ: 65, hasSucc: true},
		{query: 66, pred: 65, hasPred: true, succ: 100, hasSucc: true},
		{query: 511, pred: 100, hasPred: true, succ: 777, hasSucc: true},
		{query: 1023, pred: 777, hasPred: true},
	}
	for _, check := range checks {
		if got, ok := set.Predecessor(check.query); got != check.pred || ok != check.hasPred {
			t.Errorf("Predecessor(%d) = %d, %v; want %d, %v", check.query, got, ok, check.pred, check.hasPred)
		}
		if got, ok := set.Successor(check.query); got != check.succ || ok != check.hasSucc {
			t.Errorf("Successor(%d) = %d, %v; want %d, %v", check.query, got, ok, check.succ, check.hasSucc)
		}
	}
	assertVanEmdeBoasInvariant(t, set.root)
}

func TestVanEmdeBoasSetRandomizedAgainstMap(t *testing.T) {
	const width = 12
	mask := uint64(1<<width) - 1
	set, err := NewVanEmdeBoasSet(width)
	if err != nil {
		t.Fatal(err)
	}
	model := make(map[uint64]struct{})
	rng := rand.New(rand.NewSource(0x5eed))
	for step := 0; step < 5000; step++ {
		key := rng.Uint64() & mask
		switch rng.Intn(3) {
		case 0, 1:
			_, exists := model[key]
			if got := set.Insert(key); got == exists {
				t.Fatalf("step %d: Insert(%d) = %v, exists=%v", step, key, got, exists)
			}
			model[key] = struct{}{}
		case 2:
			_, exists := model[key]
			if got := set.Delete(key); got != exists {
				t.Fatalf("step %d: Delete(%d) = %v, exists=%v", step, key, got, exists)
			}
			delete(model, key)
		}
		if step%97 == 0 || step == 4999 {
			assertVanEmdeBoasMatchesMap(t, set, model, rng, mask)
			assertVanEmdeBoasInvariant(t, set.root)
		}
	}
}

func assertVanEmdeBoasMatchesMap(t *testing.T, set *VanEmdeBoasSet, model map[uint64]struct{}, rng *rand.Rand, mask uint64) {
	t.Helper()
	keys := make([]uint64, 0, len(model))
	for key := range model {
		keys = append(keys, key)
	}
	sort.Slice(keys, func(i, j int) bool { return keys[i] < keys[j] })
	if set.Len() != uint64(len(keys)) {
		t.Fatalf("Len() = %d; want %d", set.Len(), len(keys))
	}
	if len(keys) == 0 {
		if _, ok := set.Min(); ok {
			t.Fatal("Min() succeeded for empty model")
		}
		if _, ok := set.Max(); ok {
			t.Fatal("Max() succeeded for empty model")
		}
		return
	}
	if got, ok := set.Min(); !ok || got != keys[0] {
		t.Fatalf("Min() = %d, %v; want %d", got, ok, keys[0])
	}
	if got, ok := set.Max(); !ok || got != keys[len(keys)-1] {
		t.Fatalf("Max() = %d, %v; want %d", got, ok, keys[len(keys)-1])
	}
	for sample := 0; sample < 20; sample++ {
		query := rng.Uint64() & mask
		if set.Contains(query) != containsModelKey(model, query) {
			t.Fatalf("Contains(%d) disagrees with model", query)
		}
		predIndex := sort.Search(len(keys), func(i int) bool { return keys[i] >= query }) - 1
		pred, hasPred := set.Predecessor(query)
		if hasPred != (predIndex >= 0) || hasPred && pred != keys[predIndex] {
			t.Fatalf("Predecessor(%d) = %d, %v; want index %d", query, pred, hasPred, predIndex)
		}
		succIndex := sort.Search(len(keys), func(i int) bool { return keys[i] > query })
		succ, hasSucc := set.Successor(query)
		if hasSucc != (succIndex < len(keys)) || hasSucc && succ != keys[succIndex] {
			t.Fatalf("Successor(%d) = %d, %v; want index %d", query, succ, hasSucc, succIndex)
		}
	}
	if got, ok := set.Predecessor(mask + 1); !ok || got != keys[len(keys)-1] {
		t.Fatalf("Predecessor(outside) = %d, %v; want %d", got, ok, keys[len(keys)-1])
	}
}

func containsModelKey(model map[uint64]struct{}, key uint64) bool {
	_, ok := model[key]
	return ok
}

func assertVanEmdeBoasInvariant(t *testing.T, node *vanEmdeBoasNode) (uint64, uint64, uint64) {
	t.Helper()
	if node.bits <= vanEmdeBoasBaseBits {
		count := uint64(bits.OnesCount64(node.bitmap))
		if count != node.count {
			t.Fatalf("base node count=%d, bitmap count=%d", node.count, count)
		}
		if count == 0 {
			if node.min != 0 || node.max != 0 {
				t.Fatalf("empty base node has bounds [%d,%d]", node.min, node.max)
			}
			return 0, 0, 0
		}
		minimum := uint64(bits.TrailingZeros64(node.bitmap))
		maximum := uint64(63 - bits.LeadingZeros64(node.bitmap))
		if node.min != minimum || node.max != maximum {
			t.Fatalf("base node bounds=[%d,%d], want [%d,%d]", node.min, node.max, minimum, maximum)
		}
		return count, minimum, maximum
	}

	summaryCount, _, _ := assertVanEmdeBoasInvariant(t, node.summary)
	lowBits := node.bits / 2
	var count, active uint64
	var maximum uint64
	for high, child := range node.clusters {
		if child == nil {
			continue
		}
		childCount, childMin, childMax := assertVanEmdeBoasInvariant(t, child)
		if childCount == 0 {
			if containsVanEmdeBoas(node.summary, uint64(high)) {
				t.Fatalf("empty cluster %d remains in summary", high)
			}
			continue
		}
		if !containsVanEmdeBoas(node.summary, uint64(high)) {
			t.Fatalf("nonempty cluster %d missing from summary", high)
		}
		active++
		count += childCount
		clusterMin := uint64(high)<<lowBits | childMin
		clusterMax := uint64(high)<<lowBits | childMax
		if clusterMin <= node.min {
			t.Fatalf("cluster minimum %d is not greater than cached minimum %d", clusterMin, node.min)
		}
		if clusterMax > maximum {
			maximum = clusterMax
		}
	}
	if active != summaryCount {
		t.Fatalf("summary count=%d, active clusters=%d", summaryCount, active)
	}
	if node.count == 0 {
		if count != 0 || node.min != 0 || node.max != 0 {
			t.Fatalf("empty node has child count=%d and bounds [%d,%d]", count, node.min, node.max)
		}
		return 0, 0, 0
	}
	if count+1 != node.count {
		t.Fatalf("node count=%d, child count plus cached minimum=%d", node.count, count+1)
	}
	if node.count == 1 {
		if active != 0 || node.min != node.max {
			t.Fatalf("singleton has %d active clusters and bounds [%d,%d]", active, node.min, node.max)
		}
	} else if node.max != maximum {
		t.Fatalf("node max=%d, child maximum=%d", node.max, maximum)
	}
	return node.count, node.min, node.max
}
