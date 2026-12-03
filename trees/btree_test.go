package trees

import (
	"math/rand"
	"sort"
	"testing"
)

func TestBTreeMutationsAgainstMap(t *testing.T) {
	less := func(a, b int) bool { return a < b }
	tree := NewBTree[int, int](less)
	want := make(map[int]int)
	rng := rand.New(rand.NewSource(4823))
	for step := 0; step < 2400; step++ {
		key := rng.Intn(500) - 250
		if rng.Intn(3) == 0 {
			_, existed := want[key]
			if got := tree.Delete(key); got != existed {
				t.Fatalf("Delete(%d) = %v, existed %v", key, got, existed)
			}
			delete(want, key)
		} else {
			_, existed := want[key]
			value := step*13 - key
			if got := tree.Set(key, value); got != existed {
				t.Fatalf("Set(%d) replaced = %v, existed %v", key, got, existed)
			}
			want[key] = value
		}
		if tree.Len() != len(want) {
			t.Fatalf("len = %d, want %d", tree.Len(), len(want))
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
		checkBTree(t, tree, less)
	}
}

func TestBTreeSortedInsertAndRandomDelete(t *testing.T) {
	const count = 4096
	less := func(a, b int) bool { return a < b }
	tree := NewBTree[int, int](less)
	for key := 0; key < count; key++ {
		tree.Set(key, key*2)
	}
	checkBTree(t, tree, less)
	for step, key := range rand.New(rand.NewSource(129)).Perm(count) {
		if !tree.Delete(key) {
			t.Fatalf("Delete(%d) failed at step %d", key, step)
		}
		if step%32 == 0 {
			checkBTree(t, tree, less)
		}
	}
	if tree.Len() != 0 || len(tree.InOrder()) != 0 {
		t.Fatalf("after removing all keys: len=%d", tree.Len())
	}
	checkBTree(t, tree, less)
}

func checkBTree[K, V any](t *testing.T, tree *BTree[K, V], less func(K, K) bool) {
	t.Helper()
	if tree.root == nil {
		if tree.size != 0 {
			t.Fatalf("nil root with size %d", tree.size)
		}
		return
	}
	leafDepth := -1
	count := checkBTreeNode(t, tree.root, true, 0, nil, nil, &leafDepth, less)
	if count != tree.size {
		t.Fatalf("tree has %d keys, recorded size %d", count, tree.size)
	}
}

func checkBTreeNode[K, V any](t *testing.T, node *bTreeNode[K, V], root bool, depth int, minimum, maximum *K, leafDepth *int, less func(K, K) bool) int {
	t.Helper()
	if node.count > bTreeMaxKeys || (!root && node.count < bTreeMinKeys) || (root && node.count == 0) {
		t.Fatalf("invalid node key count %d at depth %d", node.count, depth)
	}
	for i := 0; i < node.count; i++ {
		key := node.keys[i]
		if i > 0 && !less(node.keys[i-1], key) {
			t.Fatalf("node keys are not strictly ordered at depth %d", depth)
		}
		if minimum != nil && !less(*minimum, key) {
			t.Fatalf("key violates lower subtree bound at depth %d", depth)
		}
		if maximum != nil && !less(key, *maximum) {
			t.Fatalf("key violates upper subtree bound at depth %d", depth)
		}
	}
	count := node.count
	if node.leaf {
		if *leafDepth < 0 {
			*leafDepth = depth
		} else if *leafDepth != depth {
			t.Fatalf("leaf depth %d differs from %d", depth, *leafDepth)
		}
		for _, child := range node.children {
			if child != nil {
				t.Fatalf("leaf contains a child at depth %d", depth)
			}
		}
		return count
	}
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
		count += checkBTreeNode(t, child, false, depth+1, childMinimum, childMaximum, leafDepth, less)
	}
	for i := node.count + 1; i < len(node.children); i++ {
		if node.children[i] != nil {
			t.Fatalf("unexpected child %d at depth %d", i, depth)
		}
	}
	return count
}
