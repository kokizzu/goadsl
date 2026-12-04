package trees

import (
	"math/bits"
	"math/rand"
	"sort"
	"testing"
)

func TestZipTreeMapMutationsMaintainOrder(t *testing.T) {
	less := func(a, b int) bool { return a < b }
	tree := NewZipTreeMap[int, string](less, 0x20261204)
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
		checkZipTree(t, tree)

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
		}
	}
	if value, ok := tree.Get(10000); ok || value != "" {
		t.Fatalf("Get(missing) = %q, %v; want empty, false", value, ok)
	}
}

func TestZipTreeRankStream(t *testing.T) {
	state := uint64(0x20261204)
	want := []uint8{0, 2, 1, 2, 0, 1, 0, 0, 1, 0, 0, 1}
	for index, rank := range want {
		if got := zipNextRank(&state); got != rank {
			t.Fatalf("rank %d = %d, want %d", index, got, rank)
		}
	}
}

func TestZipTreeMapSortedInputAndTieBreak(t *testing.T) {
	const count = 10000
	less := func(a, b int) bool { return a < b }
	tree := NewZipTreeMap[int, int](less, 7)
	for key := 0; key < count; key++ {
		tree.Set(key, key)
	}
	if tree.Len() != count {
		t.Fatalf("Len() = %d, want %d", tree.Len(), count)
	}
	if height := zipHeight(tree.root); height > 4*bits.Len(uint(count)) {
		t.Fatalf("height = %d for %d sorted keys", height, count)
	}
	checkZipTree(t, tree)
	if zipAbove(&zipNode[int, int]{key: 9, rank: 4}, &zipNode[int, int]{key: 10, rank: 4}, less) != true {
		t.Fatal("equal ranks must put the smaller key above the larger key")
	}
	if zipAbove(&zipNode[int, int]{key: 11, rank: 4}, &zipNode[int, int]{key: 10, rank: 4}, less) {
		t.Fatal("equal ranks must not put the larger key above the smaller key")
	}
}

func TestZipTreeMapDescendingComparator(t *testing.T) {
	tree := NewZipTreeMap[int, int](func(a, b int) bool { return a > b }, 99)
	for _, key := range []int{4, 1, 9, 2, 7} {
		tree.Set(key, key*10)
	}
	for index, want := range []int{9, 7, 4, 2, 1} {
		entry := tree.InOrder()[index]
		if entry.Key != want || entry.Value != want*10 {
			t.Fatalf("InOrder()[%d] = %+v, want key %d", index, entry, want)
		}
	}
	checkZipTree(t, tree)
}

func checkZipTree[K, V any](t *testing.T, tree *ZipTreeMap[K, V]) int {
	t.Helper()
	count := checkZipNode(t, tree.root, nil, nil, false, nil, false, tree.less)
	if count != tree.size {
		t.Fatalf("tree has %d nodes, size is %d", count, tree.size)
	}
	return count
}

func checkZipNode[K, V any](t *testing.T, node, parent *zipNode[K, V], lower *K, hasLower bool, upper *K, hasUpper bool, less func(K, K) bool) int {
	t.Helper()
	if node == nil {
		return 0
	}
	if parent != nil {
		if less(node.key, parent.key) && node.rank >= parent.rank {
			t.Fatalf("left child rank %d is not below parent rank %d", node.rank, parent.rank)
		}
		if less(parent.key, node.key) && node.rank > parent.rank {
			t.Fatalf("right child rank %d exceeds parent rank %d", node.rank, parent.rank)
		}
	}
	if hasLower && !less(*lower, node.key) {
		t.Fatalf("key %v does not follow lower bound %v", node.key, *lower)
	}
	if hasUpper && !less(node.key, *upper) {
		t.Fatalf("key %v does not precede upper bound %v", node.key, *upper)
	}
	leftCount := checkZipNode(t, node.left, node, lower, hasLower, &node.key, true, less)
	rightCount := checkZipNode(t, node.right, node, &node.key, true, upper, hasUpper, less)
	return leftCount + rightCount + 1
}

func zipHeight[K, V any](node *zipNode[K, V]) int {
	if node == nil {
		return 0
	}
	left, right := zipHeight(node.left), zipHeight(node.right)
	if right > left {
		left = right
	}
	return left + 1
}
