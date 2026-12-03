package trees

import (
	"math/bits"
	"math/rand"
	"sort"
	"testing"
)

func TestAVLTreeMutationsMaintainOrderAndBalance(t *testing.T) {
	tree := NewAVLTree[int, string](func(a, b int) bool { return a < b })
	want := make(map[int]string)
	rng := rand.New(rand.NewSource(2217))
	for step := 0; step < 1800; step++ {
		key := rng.Intn(240) - 120
		if rng.Intn(3) == 0 {
			_, existed := want[key]
			if got := tree.Delete(key); got != existed {
				t.Fatalf("Delete(%d) = %v, existed %v", key, got, existed)
			}
			delete(want, key)
		} else {
			_, existed := want[key]
			value := string(rune(step + 1))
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
			if entries[i] != (Entry[int, string]{Key: key, Value: want[key]}) {
				t.Fatalf("entry[%d] = %+v, want key %d value %q", i, entries[i], key, want[key])
			}
			if got, ok := tree.Get(key); !ok || got != want[key] {
				t.Fatalf("Get(%d) = %q, %v; want %q", key, got, ok, want[key])
			}
			if got := tree.Rank(key); got != i {
				t.Fatalf("Rank(%d) = %d, want %d", key, got, i)
			}
			if got, ok := tree.Select(i); !ok || got != entries[i] {
				t.Fatalf("Select(%d) = %+v, %v; want %+v, true", i, got, ok, entries[i])
			}
		}
		for key := -121; key <= 120; key++ {
			if got, want := tree.Rank(key), sort.SearchInts(keys, key); got != want {
				t.Fatalf("Rank(%d) = %d, want insertion rank %d", key, got, want)
			}
		}
		checkAVL(t, tree.root)
	}
	if _, ok := tree.Select(-1); ok {
		t.Fatal("Select(-1) succeeded")
	}
	if _, ok := tree.Select(tree.Len()); ok {
		t.Fatal("Select(Len()) succeeded")
	}
}

func TestAVLTreeSortedInsertionStaysShallow(t *testing.T) {
	const count = 10000
	tree := NewAVLTree[int, int](func(a, b int) bool { return a < b })
	for key := 0; key < count; key++ {
		tree.Set(key, key)
	}
	if tree.Len() != count {
		t.Fatalf("len = %d, want %d", tree.Len(), count)
	}
	if tree.root.height > 2*bits.Len(uint(count)) {
		t.Fatalf("height = %d for %d sorted inserts", tree.root.height, count)
	}
	checkAVL(t, tree.root)
}

func checkAVL[K, V any](t *testing.T, node *avlNode[K, V]) int {
	t.Helper()
	if node == nil {
		return 0
	}
	leftHeight := checkAVL(t, node.left)
	rightHeight := checkAVL(t, node.right)
	if delta := leftHeight - rightHeight; delta < -1 || delta > 1 {
		t.Fatalf("node %v balance factor = %d", node.key, delta)
	}
	height := leftHeight + 1
	if rightHeight > leftHeight {
		height = rightHeight + 1
	}
	if node.height != height {
		t.Fatalf("node %v height = %d, want %d", node.key, node.height, height)
	}
	return height
}
