package trees

import (
	"math/rand"
	"sort"
	"testing"
)

func TestBPlusTreeMutationsAndRangesAgainstMap(t *testing.T) {
	less := func(a, b int) bool { return a < b }
	tree := NewBPlusTree[int, int](less)
	want := make(map[int]int)
	rng := rand.New(rand.NewSource(78631))
	for step := 0; step < 3200; step++ {
		key := rng.Intn(601) - 300
		if rng.Intn(4) == 0 {
			_, existed := want[key]
			if got := tree.Delete(key); got != existed {
				t.Fatalf("Delete(%d) = %v, existed %v", key, got, existed)
			}
			delete(want, key)
		} else {
			_, existed := want[key]
			value := step*17 - key
			if got := tree.Set(key, value); got != existed {
				t.Fatalf("Set(%d) replaced = %v, existed %v", key, got, existed)
			}
			want[key] = value
		}
		if tree.Len() != len(want) {
			t.Fatalf("len = %d, want %d at step %d", tree.Len(), len(want), step)
		}
		keys := make([]int, 0, len(want))
		for key := range want {
			keys = append(keys, key)
		}
		sort.Ints(keys)
		entries := tree.InOrder()
		if len(entries) != len(keys) {
			t.Fatalf("entry count = %d, want %d", len(entries), len(keys))
		}
		for i, key := range keys {
			if entries[i] != (Entry[int, int]{Key: key, Value: want[key]}) {
				t.Fatalf("entry[%d] = %+v, want %d:%d", i, entries[i], key, want[key])
			}
			if got, ok := tree.Get(key); !ok || got != want[key] {
				t.Fatalf("Get(%d) = %d, %v; want %d, true", key, got, ok, want[key])
			}
		}
		for _, bounds := range [][2]int{{-350, -100}, {-1, 1}, {75, 290}, {-400, 400}} {
			got := tree.Range(bounds[0], bounds[1])
			wantRange := make([]Entry[int, int], 0)
			for _, key := range keys {
				if key >= bounds[0] && key < bounds[1] {
					wantRange = append(wantRange, Entry[int, int]{Key: key, Value: want[key]})
				}
			}
			if len(got) != len(wantRange) {
				t.Fatalf("Range(%d, %d) has %d entries, want %d", bounds[0], bounds[1], len(got), len(wantRange))
			}
			for i := range got {
				if got[i] != wantRange[i] {
					t.Fatalf("Range(%d, %d)[%d] = %+v, want %+v", bounds[0], bounds[1], i, got[i], wantRange[i])
				}
			}
		}
		checkBPlusTree(t, tree, less)
	}
}

func TestBPlusTreeSortedInsertAndDrain(t *testing.T) {
	const count = 8192
	less := func(a, b int) bool { return a < b }
	tree := NewBPlusTree[int, int](less)
	for key := 0; key < count; key++ {
		tree.Set(key, key*2)
	}
	checkBPlusTree(t, tree, less)
	for step, key := range rand.New(rand.NewSource(129)).Perm(count) {
		if !tree.Delete(key) {
			t.Fatalf("Delete(%d) failed at step %d", key, step)
		}
		checkBPlusTree(t, tree, less)
	}
	if tree.Len() != 0 || len(tree.InOrder()) != 0 || len(tree.Range(0, count)) != 0 {
		t.Fatalf("after removing all keys: len=%d", tree.Len())
	}
	checkBPlusTree(t, tree, less)
}

func TestBPlusTreeComparatorEquivalence(t *testing.T) {
	less := func(a, b string) bool {
		for i := 0; i < len(a) && i < len(b); i++ {
			x, y := a[i], b[i]
			if x >= 'A' && x <= 'Z' {
				x += 'a' - 'A'
			}
			if y >= 'A' && y <= 'Z' {
				y += 'a' - 'A'
			}
			if x != y {
				return x < y
			}
		}
		return len(a) < len(b)
	}
	tree := NewBPlusTree[string, int](less)
	if tree.Set("Alpha", 1) || !tree.Set("ALPHA", 2) || tree.Len() != 1 {
		t.Fatal("comparator-equivalent key did not replace the existing value")
	}
	if value, ok := tree.Get("alpha"); !ok || value != 2 {
		t.Fatalf("Get(alpha) = %d, %v; want 2, true", value, ok)
	}
	entries := tree.InOrder()
	if len(entries) != 1 || entries[0] != (Entry[string, int]{Key: "Alpha", Value: 2}) {
		t.Fatalf("stored entry = %+v; want original key and replacement value", entries)
	}
}

type bPlusCheckResult[K any] struct {
	count int
	min   K
	max   K
}

func checkBPlusTree[K, V any](t *testing.T, tree *BPlusTree[K, V], less func(K, K) bool) {
	t.Helper()
	if tree.root == nil {
		if tree.size != 0 {
			t.Fatalf("nil root with size %d", tree.size)
		}
		return
	}
	leafDepth := -1
	result := checkBPlusNode(t, tree.root, true, 0, nil, nil, &leafDepth, less)
	if result.count != tree.size {
		t.Fatalf("tree contains %d keys, recorded size %d", result.count, tree.size)
	}
	leaf := tree.root
	for !leaf.leaf {
		leaf = leaf.children[0]
	}
	var linked []Entry[K, V]
	for leaf != nil {
		if !leaf.leaf {
			t.Fatal("leaf chain contains an internal node")
		}
		for i := 0; i < leaf.count; i++ {
			linked = append(linked, Entry[K, V]{Key: leaf.keys[i], Value: leaf.values[i]})
		}
		leaf = leaf.next
	}
	if len(linked) != tree.size {
		t.Fatalf("leaf chain contains %d keys, want %d", len(linked), tree.size)
	}
	for i, entry := range tree.InOrder() {
		if !equivalentBPlusKey(linked[i].Key, entry.Key, less) {
			t.Fatalf("leaf chain entry[%d] = %+v, traversal returned %+v", i, linked[i], entry)
		}
	}
}

func checkBPlusNode[K, V any](t *testing.T, node *bPlusTreeNode[K, V], root bool, depth int, minimum, maximum *K, leafDepth *int, less func(K, K) bool) bPlusCheckResult[K] {
	t.Helper()
	minimumKeys := bPlusMinInternalKeys
	if node.leaf {
		minimumKeys = bPlusMinLeafKeys
	}
	if node.count > bPlusMaxKeys || (!root && node.count < minimumKeys) || (root && node.count == 0) {
		t.Fatalf("invalid node key count %d at depth %d (leaf=%v)", node.count, depth, node.leaf)
	}
	for i := 0; i < node.count; i++ {
		key := node.keys[i]
		if i > 0 && !less(node.keys[i-1], key) {
			t.Fatalf("node keys are not strictly ordered at depth %d", depth)
		}
		if minimum != nil && less(key, *minimum) {
			t.Fatalf("key violates lower subtree bound at depth %d", depth)
		}
		if maximum != nil && !less(key, *maximum) {
			t.Fatalf("key violates upper subtree bound at depth %d", depth)
		}
	}
	if node.leaf {
		if *leafDepth < 0 {
			*leafDepth = depth
		} else if *leafDepth != depth {
			t.Fatalf("leaf depth %d differs from %d", depth, *leafDepth)
		}
		for _, child := range node.children {
			if child != nil {
				t.Fatalf("leaf contains an internal child at depth %d", depth)
			}
		}
		return bPlusCheckResult[K]{count: node.count, min: node.keys[0], max: node.keys[node.count-1]}
	}
	for i := node.count + 1; i < len(node.children); i++ {
		if node.children[i] != nil {
			t.Fatalf("unexpected child %d at depth %d", i, depth)
		}
	}
	var result bPlusCheckResult[K]
	for i := 0; i <= node.count; i++ {
		child := node.children[i]
		if child == nil {
			t.Fatalf("missing child %d at depth %d", i, depth)
		}
		childMinimum, childMaximum := minimum, maximum
		if i > 0 {
			childMinimum = &node.keys[i-1]
		}
		if i < node.count {
			childMaximum = &node.keys[i]
		}
		childResult := checkBPlusNode(t, child, false, depth+1, childMinimum, childMaximum, leafDepth, less)
		if i == 0 {
			result.min = childResult.min
		} else if !equivalentBPlusKey(childResult.min, node.keys[i-1], less) {
			t.Fatalf("separator %d at depth %d is %v, right subtree minimum is %v; node keys=%v child count=%d", i-1, depth, node.keys[i-1], childResult.min, node.keys[:node.count], node.children[i].count)
		}
		if i == node.count {
			result.max = childResult.max
		}
		result.count += childResult.count
	}
	return result
}

func equivalentBPlusKey[K any](a, b K, less func(K, K) bool) bool {
	return !less(a, b) && !less(b, a)
}
