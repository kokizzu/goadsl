package trees

import (
	"math/bits"
	"math/rand"
	"sort"
	"testing"
)

func TestTreapMapMutationsMaintainOrderAndSizes(t *testing.T) {
	tree := NewTreapMap[int, string](func(a, b int) bool { return a < b }, 0x20261204)
	want := make(map[int]string)
	rng := rand.New(rand.NewSource(0x20261204))
	for step := 0; step < 2400; step++ {
		key := rng.Intn(320) - 160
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
			t.Fatalf("Len() = %d, want %d", tree.Len(), len(want))
		}
		checkTreap(t, tree)

		keys := make([]int, 0, len(want))
		for key := range want {
			keys = append(keys, key)
		}
		sort.Ints(keys)
		entries := tree.InOrder()
		if len(entries) != len(keys) {
			t.Fatalf("InOrder() returned %d entries, want %d", len(entries), len(keys))
		}
		for index, key := range keys {
			if entries[index] != (Entry[int, string]{Key: key, Value: want[key]}) {
				t.Fatalf("InOrder()[%d] = %+v, want key %d value %q", index, entries[index], key, want[key])
			}
			if got, ok := tree.Get(key); !ok || got != want[key] {
				t.Fatalf("Get(%d) = %q, %v; want %q, true", key, got, ok, want[key])
			}
			if got := tree.Rank(key); got != index {
				t.Fatalf("Rank(%d) = %d, want %d", key, got, index)
			}
			if got, ok := tree.Select(index); !ok || got != entries[index] {
				t.Fatalf("Select(%d) = %+v, %v; want %+v, true", index, got, ok, entries[index])
			}
		}
		for query := -161; query <= 160; query++ {
			if got, want := tree.Rank(query), sort.SearchInts(keys, query); got != want {
				t.Fatalf("Rank(%d) = %d, want insertion rank %d", query, got, want)
			}
		}
	}
	if _, ok := tree.Select(-1); ok {
		t.Fatal("Select(-1) succeeded")
	}
	if _, ok := tree.Select(tree.Len()); ok {
		t.Fatal("Select(Len()) succeeded")
	}
	if value, ok := tree.Get(10000); ok || value != "" {
		t.Fatalf("Get(missing) = %q, %v; want empty, false", value, ok)
	}
}

func TestTreapMapSortedInputAndClear(t *testing.T) {
	const count = 10000
	tree := NewTreapMap[int, int](func(a, b int) bool { return a < b }, 7)
	for key := 0; key < count; key++ {
		tree.Set(key, key)
	}
	if tree.Len() != count {
		t.Fatalf("Len() = %d, want %d", tree.Len(), count)
	}
	if height := treapHeight(tree.root); height > 4*bits.Len(uint(count)) {
		t.Fatalf("height = %d for %d sorted keys", height, count)
	}
	checkTreap(t, tree)
	tree.Clear()
	if tree.Len() != 0 || len(tree.InOrder()) != 0 {
		t.Fatal("Clear did not empty the map")
	}
	if tree.Set(3, 30) || tree.Len() != 1 {
		t.Fatal("map was not reusable after Clear")
	}
}

func TestTreapMapDescendingComparator(t *testing.T) {
	tree := NewTreapMap[int, int](func(a, b int) bool { return a > b }, 99)
	for _, key := range []int{4, 1, 9, 2, 7} {
		tree.Set(key, key*10)
	}
	for index, want := range []int{9, 7, 4, 2, 1} {
		entry, ok := tree.Select(index)
		if !ok || entry.Key != want || entry.Value != want*10 {
			t.Fatalf("Select(%d) = %+v, %v; want key %d", index, entry, ok, want)
		}
		if got := tree.Rank(want); got != index {
			t.Fatalf("Rank(%d) = %d, want %d", want, got, index)
		}
	}
}

func checkTreap[K, V any](t *testing.T, tree *TreapMap[K, V]) int {
	t.Helper()
	count := checkTreapNode(t, tree.root, nil, nil, false, nil, false, tree.less)
	if count != tree.size {
		t.Fatalf("tree has %d nodes, size is %d", count, tree.size)
	}
	return count
}

func checkTreapNode[K, V any](t *testing.T, node, parent *treapNode[K, V], lower *K, hasLower bool, upper *K, hasUpper bool, less func(K, K) bool) int {
	t.Helper()
	if node == nil {
		return 0
	}
	if parent != nil && node.priority > parent.priority {
		t.Fatalf("child priority %d exceeds parent priority %d", node.priority, parent.priority)
	}
	if hasLower && !less(*lower, node.key) {
		t.Fatalf("key %v does not follow lower bound %v", node.key, *lower)
	}
	if hasUpper && !less(node.key, *upper) {
		t.Fatalf("key %v does not precede upper bound %v", node.key, *upper)
	}
	leftSize := checkTreapNode(t, node.left, node, lower, hasLower, &node.key, true, less)
	rightSize := checkTreapNode(t, node.right, node, &node.key, true, upper, hasUpper, less)
	wantSize := leftSize + rightSize + 1
	if node.subtreeSize != wantSize {
		t.Fatalf("key %v subtree size = %d, want %d", node.key, node.subtreeSize, wantSize)
	}
	return wantSize
}

func treapHeight[K, V any](node *treapNode[K, V]) int {
	if node == nil {
		return 0
	}
	left, right := treapHeight(node.left), treapHeight(node.right)
	if right > left {
		left = right
	}
	return left + 1
}
