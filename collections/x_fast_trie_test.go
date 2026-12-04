package collections

import (
	"math/rand"
	"sort"
	"testing"
)

func TestXFastTrieUniverseBoundaries(t *testing.T) {
	for _, width := range []int{1, 6, 7, 12, 20, 32, 64} {
		t.Run(string(rune('A'+width)), func(t *testing.T) {
			trie, err := NewXFastTrie(width)
			if err != nil {
				t.Fatal(err)
			}
			maximum := ^uint64(0)
			if width < 64 {
				maximum = (uint64(1) << width) - 1
			}
			inserted := make([]uint64, 0, 5)
			for _, key := range []uint64{maximum, 0, maximum / 2, 1, maximum - 1} {
				present := trie.Contains(key)
				if trie.Insert(key) == present {
					t.Fatalf("Insert(%d) disagreed with membership", key)
				}
				if !present {
					inserted = append(inserted, key)
				}
				if trie.Insert(key) {
					t.Fatalf("duplicate Insert(%d) succeeded", key)
				}
			}
			if got, ok := trie.Min(); !ok || got != 0 {
				t.Fatalf("Min() = %d, %v; want 0, true", got, ok)
			}
			if got, ok := trie.Max(); !ok || got != maximum {
				t.Fatalf("Max() = %d, %v; want %d, true", got, ok, maximum)
			}
			if got, ok := trie.Predecessor(maximum); !ok || got != insertedMaxBelow(inserted, maximum) {
				t.Fatalf("Predecessor(maximum) = %d, %v", got, ok)
			}
			if _, ok := trie.Successor(maximum); ok {
				t.Fatal("Successor(maximum) succeeded")
			}
			for _, key := range inserted {
				if !trie.Delete(key) || trie.Delete(key) {
					t.Fatalf("Delete(%d) did not remove exactly once", key)
				}
			}
			if trie.Len() != 0 {
				t.Fatalf("Len() after deleting all keys = %d", trie.Len())
			}
			if !trie.Insert(maximum) || !trie.Insert(0) {
				t.Fatal("trie did not reuse deleted prefix nodes")
			}
			assertXFastInvariant(t, trie)
		})
	}
}

func TestXFastTrieRejectsInvalidUniverseAndKeys(t *testing.T) {
	for _, width := range []int{-1, 0, 65} {
		if _, err := NewXFastTrie(width); err != ErrXFastTrieUniverse {
			t.Fatalf("NewXFastTrie(%d) error = %v", width, err)
		}
	}
	trie, err := NewXFastTrie(8)
	if err != nil {
		t.Fatal(err)
	}
	if trie.Insert(256) || trie.Contains(256) || trie.Delete(256) {
		t.Fatal("out-of-universe key was accepted")
	}
	if _, ok := trie.Predecessor(0); ok {
		t.Fatal("Predecessor succeeded on empty trie")
	}
	if _, ok := trie.Successor(0); ok {
		t.Fatal("Successor succeeded on empty trie")
	}
	var zero XFastTrie
	if zero.Len() != 0 || zero.Insert(0) || zero.Contains(0) || zero.Delete(0) {
		t.Fatal("zero-value trie should be safe and empty")
	}
}

func TestXFastTrieStrictNeighbors(t *testing.T) {
	trie, err := NewXFastTrie(10)
	if err != nil {
		t.Fatal(err)
	}
	for _, key := range []uint64{0, 1, 4, 9, 64, 65, 100, 511, 777, 1023} {
		trie.Insert(key)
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
		if got, ok := trie.Predecessor(check.query); got != check.pred || ok != check.hasPred {
			t.Errorf("Predecessor(%d) = %d, %v; want %d, %v", check.query, got, ok, check.pred, check.hasPred)
		}
		if got, ok := trie.Successor(check.query); got != check.succ || ok != check.hasSucc {
			t.Errorf("Successor(%d) = %d, %v; want %d, %v", check.query, got, ok, check.succ, check.hasSucc)
		}
	}
	assertXFastInvariant(t, trie)
}

func TestXFastTrieRandomizedAgainstMap(t *testing.T) {
	const width = 16
	mask := uint64(1<<width) - 1
	trie, err := NewXFastTrie(width)
	if err != nil {
		t.Fatal(err)
	}
	model := make(map[uint64]struct{})
	rng := rand.New(rand.NewSource(0x7866617374))
	for step := 0; step < 6000; step++ {
		key := rng.Uint64() & mask
		switch rng.Intn(3) {
		case 0, 1:
			_, exists := model[key]
			if got := trie.Insert(key); got == exists {
				t.Fatalf("step %d: Insert(%d) = %v, exists=%v", step, key, got, exists)
			}
			model[key] = struct{}{}
		case 2:
			_, exists := model[key]
			if got := trie.Delete(key); got != exists {
				t.Fatalf("step %d: Delete(%d) = %v, exists=%v", step, key, got, exists)
			}
			delete(model, key)
		}
		if step%89 == 0 || step == 5999 {
			assertXFastMatchesMap(t, trie, model, rng, mask)
			assertXFastInvariant(t, trie)
		}
	}
}

func assertXFastMatchesMap(t *testing.T, trie *XFastTrie, model map[uint64]struct{}, rng *rand.Rand, mask uint64) {
	t.Helper()
	keys := make([]uint64, 0, len(model))
	for key := range model {
		keys = append(keys, key)
	}
	sort.Slice(keys, func(i, j int) bool { return keys[i] < keys[j] })
	if trie.Len() != len(keys) {
		t.Fatalf("Len() = %d; want %d", trie.Len(), len(keys))
	}
	if len(keys) == 0 {
		if _, ok := trie.Min(); ok {
			t.Fatal("Min() succeeded for empty model")
		}
		if _, ok := trie.Max(); ok {
			t.Fatal("Max() succeeded for empty model")
		}
		return
	}
	if got, ok := trie.Min(); !ok || got != keys[0] {
		t.Fatalf("Min() = %d, %v; want %d", got, ok, keys[0])
	}
	if got, ok := trie.Max(); !ok || got != keys[len(keys)-1] {
		t.Fatalf("Max() = %d, %v; want %d", got, ok, keys[len(keys)-1])
	}
	for sample := 0; sample < 20; sample++ {
		query := rng.Uint64() & mask
		if trie.Contains(query) != xFastModelContains(model, query) {
			t.Fatalf("Contains(%d) disagrees with model", query)
		}
		predIndex := sort.Search(len(keys), func(i int) bool { return keys[i] >= query }) - 1
		pred, hasPred := trie.Predecessor(query)
		if hasPred != (predIndex >= 0) || hasPred && pred != keys[predIndex] {
			t.Fatalf("Predecessor(%d) = %d, %v; want index %d", query, pred, hasPred, predIndex)
		}
		succIndex := sort.Search(len(keys), func(i int) bool { return keys[i] > query })
		succ, hasSucc := trie.Successor(query)
		if hasSucc != (succIndex < len(keys)) || hasSucc && succ != keys[succIndex] {
			t.Fatalf("Successor(%d) = %d, %v; want index %d", query, succ, hasSucc, succIndex)
		}
	}
	if mask != ^uint64(0) {
		if got, ok := trie.Predecessor(mask + 1); !ok || got != keys[len(keys)-1] {
			t.Fatalf("Predecessor(outside) = %d, %v; want %d", got, ok, keys[len(keys)-1])
		}
	}
}

func xFastModelContains(model map[uint64]struct{}, key uint64) bool {
	_, ok := model[key]
	return ok
}

func insertedMaxBelow(keys []uint64, maximum uint64) uint64 {
	var result uint64
	for _, key := range keys {
		if key < maximum && key > result {
			result = key
		}
	}
	return result
}

func assertXFastInvariant(t *testing.T, trie *XFastTrie) {
	t.Helper()
	var leaves []int
	activeNodes := 0
	var walk func(int, int, uint64)
	walk = func(index, depth int, prefix uint64) {
		node := trie.nodes[index]
		if int(node.depth) != depth || node.prefix != prefix {
			t.Fatalf("node %d has depth/prefix %d/%d, want %d/%d", index, node.depth, node.prefix, depth, prefix)
		}
		if trie.findPrefix(depth, prefix) != index {
			t.Fatalf("prefix map missed node at depth %d prefix %d", depth, prefix)
		}
		activeNodes++
		if depth == int(trie.bits) {
			if node.children[0] >= 0 || node.children[1] >= 0 || node.key != prefix || node.minLeaf != index || node.maxLeaf != index {
				t.Fatalf("invalid leaf node %d", index)
			}
			leaves = append(leaves, index)
			return
		}
		minimum, maximum := -1, -1
		for branch, child := range node.children {
			if child < 0 {
				continue
			}
			if trie.nodes[child].parent != index {
				t.Fatalf("node %d has incorrect parent", child)
			}
			walk(child, depth+1, prefix<<1|uint64(branch))
			childMin, childMax := trie.nodes[child].minLeaf, trie.nodes[child].maxLeaf
			if minimum < 0 || trie.nodes[childMin].key < trie.nodes[minimum].key {
				minimum = childMin
			}
			if maximum < 0 || trie.nodes[childMax].key > trie.nodes[maximum].key {
				maximum = childMax
			}
		}
		if node.minLeaf != minimum || node.maxLeaf != maximum {
			t.Fatalf("node %d caches leaves %d/%d, want %d/%d", index, node.minLeaf, node.maxLeaf, minimum, maximum)
		}
		if index != trie.root && minimum < 0 {
			t.Fatalf("empty non-root node %d remains indexed", index)
		}
	}
	walk(trie.root, 0, 0)
	if len(leaves) != trie.count {
		t.Fatalf("leaf count=%d, trie count=%d", len(leaves), trie.count)
	}
	levelEntries := 0
	for depth, level := range trie.levels {
		levelEntries += len(level)
		for prefix, index := range level {
			if index < 0 || int(trie.nodes[index].depth) != depth || trie.nodes[index].prefix != prefix {
				t.Fatalf("invalid prefix entry at depth %d prefix %d", depth, prefix)
			}
		}
	}
	if levelEntries != activeNodes || activeNodes != len(trie.nodes)-len(trie.free) {
		t.Fatalf("prefix entries=%d, active nodes=%d, pool active=%d", levelEntries, activeNodes, len(trie.nodes)-len(trie.free))
	}
	previous := -1
	leaf := trie.nodes[trie.root].minLeaf
	for i, expected := range leaves {
		if leaf != expected || trie.nodes[leaf].previous != previous {
			t.Fatalf("leaf thread differs at rank %d", i)
		}
		previous, leaf = leaf, trie.nodes[leaf].next
	}
	if leaf >= 0 || previous != trie.nodes[trie.root].maxLeaf {
		t.Fatal("leaf thread has incorrect tail")
	}
}
