package collections

import (
	"math/rand"
	"sort"
	"testing"
)

func TestYFastTrieUniverseAndBoundaries(t *testing.T) {
	for _, bits := range []int{0, 65, -1} {
		if _, err := NewYFastTrie(bits, 1); err == nil {
			t.Fatalf("NewYFastTrie(%d) accepted an invalid universe", bits)
		}
	}
	for _, bits := range []int{1, 6, 12, 20, 64} {
		trie, err := NewYFastTrie(bits, 17)
		if err != nil {
			t.Fatalf("NewYFastTrie(%d): %v", bits, err)
		}
		if trie.Bits() != bits || trie.Len() != 0 {
			t.Fatalf("NewYFastTrie(%d) initialized as bits=%d len=%d", bits, trie.Bits(), trie.Len())
		}
		if _, ok := trie.Min(); ok {
			t.Fatalf("empty %d-bit trie has a minimum", bits)
		}
		if _, ok := trie.Max(); ok {
			t.Fatalf("empty %d-bit trie has a maximum", bits)
		}
		max := trie.mask
		for _, key := range []uint64{0, max} {
			if !trie.Insert(key) || trie.Insert(key) {
				t.Fatalf("%d-bit insert duplicate semantics failed for %d", bits, key)
			}
			if !trie.Contains(key) {
				t.Fatalf("%d-bit trie lost key %d", bits, key)
			}
		}
		if bits < 64 && trie.Insert(max+1) {
			t.Fatalf("%d-bit trie accepted out-of-universe key", bits)
		}
		if got, ok := trie.Min(); !ok || got != 0 {
			t.Fatalf("%d-bit minimum = %d, %v; want 0", bits, got, ok)
		}
		if got, ok := trie.Max(); !ok || got != max {
			t.Fatalf("%d-bit maximum = %d, %v; want %d", bits, got, ok, max)
		}
		if got, ok := trie.Predecessor(max); !ok || got != 0 {
			t.Fatalf("%d-bit predecessor(max) = %d, %v; want 0", bits, got, ok)
		}
		if got, ok := trie.Successor(0); !ok || got != max {
			t.Fatalf("%d-bit successor(0) = %d, %v; want %d", bits, got, ok, max)
		}
		if !trie.Delete(0) || trie.Delete(0) || !trie.Delete(max) {
			t.Fatalf("%d-bit delete semantics failed", bits)
		}
		if trie.Len() != 0 {
			t.Fatalf("%d-bit trie length after deleting all keys = %d", bits, trie.Len())
		}
	}
}

func TestYFastTrieRandomizedAgainstSortedSet(t *testing.T) {
	for _, bits := range []int{1, 6, 12, 20, 64} {
		trie, err := NewYFastTrie(bits, uint64(bits)+123)
		if err != nil {
			t.Fatal(err)
		}
		model := make(map[uint64]struct{})
		rng := rand.New(rand.NewSource(int64(bits) + 9001))
		for step := 0; step < 6000; step++ {
			key := rng.Uint64() & trie.mask
			if step%3 != 0 && bits <= 12 {
				key = rng.Uint64() & uint64((1<<bits)-1)
			}
			switch rng.Intn(4) {
			case 0, 1:
				_, existed := model[key]
				if got := trie.Insert(key); got == existed {
					t.Fatalf("bits=%d step=%d Insert(%d)=%v, existed=%v", bits, step, key, got, existed)
				}
				model[key] = struct{}{}
			case 2:
				_, existed := model[key]
				if got := trie.Delete(key); got != existed {
					t.Fatalf("bits=%d step=%d Delete(%d)=%v, existed=%v", bits, step, key, got, existed)
				}
				delete(model, key)
			case 3:
				if got := trie.Contains(key); got != hasYFastKey(model, key) {
					t.Fatalf("bits=%d step=%d Contains(%d)=%v", bits, step, key, got)
				}
			}
			if step%17 == 0 {
				checkYFastTrieAgainstModel(t, trie, model, rng.Uint64()&trie.mask)
			}
		}
		checkYFastTrieAgainstModel(t, trie, model, trie.mask)
	}
}

func TestYFastTrieBucketSplitMergeAndOutsideQueries(t *testing.T) {
	trie, err := NewYFastTrie(8, 44)
	if err != nil {
		t.Fatal(err)
	}
	model := make(map[uint64]struct{})
	for key := uint64(0); key < 256; key++ {
		trie.Insert(key)
		model[key] = struct{}{}
	}
	for key := uint64(0); key < 256; key += 3 {
		trie.Delete(key)
		delete(model, key)
	}
	checkYFastTrieAgainstModel(t, trie, model, 255)
	if got, ok := trie.Predecessor(256); !ok || got != 254 {
		t.Fatalf("Predecessor(outside universe) = %d, %v; want 254", got, ok)
	}
	if _, ok := trie.Successor(256); ok {
		t.Fatal("Successor(outside universe) unexpectedly exists")
	}
}

func checkYFastTrieAgainstModel(t *testing.T, trie *YFastTrie, model map[uint64]struct{}, query uint64) {
	t.Helper()
	keys := make([]uint64, 0, len(model))
	for key := range model {
		keys = append(keys, key)
	}
	sort.Slice(keys, func(i, j int) bool { return keys[i] < keys[j] })
	if trie.Len() != len(keys) {
		t.Fatalf("Len() = %d, want %d", trie.Len(), len(keys))
	}
	if len(keys) == 0 {
		if _, ok := trie.Min(); ok {
			t.Fatal("empty trie has Min")
		}
		if _, ok := trie.Max(); ok {
			t.Fatal("empty trie has Max")
		}
		return
	}
	if got, ok := trie.Min(); !ok || got != keys[0] {
		t.Fatalf("Min() = %d, %v; want %d", got, ok, keys[0])
	}
	if got, ok := trie.Max(); !ok || got != keys[len(keys)-1] {
		t.Fatalf("Max() = %d, %v; want %d", got, ok, keys[len(keys)-1])
	}
	wantPred, wantHasPred := uint64(0), false
	wantSucc, wantHasSucc := uint64(0), false
	for _, key := range keys {
		if key < query {
			wantPred, wantHasPred = key, true
		}
		if !wantHasSucc && key > query {
			wantSucc, wantHasSucc = key, true
		}
	}
	if got, ok := trie.Predecessor(query); ok != wantHasPred || ok && got != wantPred {
		t.Fatalf("Predecessor(%d) = %d, %v; want %d, %v", query, got, ok, wantPred, wantHasPred)
	}
	if got, ok := trie.Successor(query); ok != wantHasSucc || ok && got != wantSucc {
		t.Fatalf("Successor(%d) = %d, %v; want %d, %v", query, got, ok, wantSucc, wantHasSucc)
	}
	checkYFastTrieStructure(t, trie)
}

func checkYFastTrieStructure(t *testing.T, trie *YFastTrie) {
	t.Helper()
	count := 0
	seen := make(map[uint64]struct{}, trie.count)
	if len(trie.buckets) != trie.reps.Len() {
		t.Fatalf("bucket count=%d representative count=%d", len(trie.buckets), trie.reps.Len())
	}
	for representative, root := range trie.buckets {
		if !trie.reps.Contains(representative) {
			t.Fatalf("bucket representative %d is absent from X-fast index", representative)
		}
		if root < 0 {
			if representative != 0 {
				t.Fatalf("sample representative %d has an empty bucket", representative)
			}
			continue
		}
		minimum, size := checkYFastTreap(t, trie, root, 0, false, 0, false)
		if representative > 0 && minimum != representative {
			t.Fatalf("sample representative %d does not match bucket minimum %d", representative, minimum)
		}
		if next, ok := trie.reps.Successor(representative); ok && trie.maximumKey(root) >= next {
			t.Fatalf("bucket %d crosses next sample %d", representative, next)
		}
		collectYFastTreapKeys(trie, root, seen)
		count += size
	}
	if count != trie.count || len(trie.buckets) == 0 {
		t.Fatalf("bucket keys=%d trie count=%d bucket count=%d", count, trie.count, len(trie.buckets))
	}
	if len(seen) != trie.count {
		t.Fatalf("bucket key uniqueness=%d trie count=%d", len(seen), trie.count)
	}
}

func checkYFastTreap(t *testing.T, trie *YFastTrie, root int, lower uint64, hasLower bool, upper uint64, hasUpper bool) (uint64, int) {
	t.Helper()
	if root < 0 {
		return 0, 0
	}
	node := trie.nodes[root]
	if hasLower && node.key <= lower || hasUpper && node.key >= upper {
		t.Fatalf("treap key %d outside BST bounds", node.key)
	}
	if node.left >= 0 && trie.priorityLess(node.left, root) || node.right >= 0 && trie.priorityLess(node.right, root) {
		t.Fatalf("treap heap invariant failed at key %d", node.key)
	}
	leftMin, leftSize := checkYFastTreap(t, trie, node.left, lower, hasLower, node.key, true)
	rightMin, rightSize := checkYFastTreap(t, trie, node.right, node.key, true, upper, hasUpper)
	wantSize := 1 + leftSize + rightSize
	if node.size != wantSize {
		t.Fatalf("treap size at %d is %d, want %d", node.key, node.size, wantSize)
	}
	minimum := node.key
	if node.left >= 0 {
		minimum = leftMin
	} else if node.right >= 0 && rightMin < minimum {
		minimum = rightMin
	}
	return minimum, wantSize
}

func hasYFastKey(model map[uint64]struct{}, key uint64) bool {
	_, ok := model[key]
	return ok
}

func collectYFastTreapKeys(trie *YFastTrie, root int, keys map[uint64]struct{}) {
	if root < 0 {
		return
	}
	keys[trie.nodes[root].key] = struct{}{}
	collectYFastTreapKeys(trie, trie.nodes[root].left, keys)
	collectYFastTreapKeys(trie, trie.nodes[root].right, keys)
}
