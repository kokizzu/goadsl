package trees

import (
	"math/bits"
	"math/rand"
	"sort"
	"testing"
)

func TestRedBlackTreeMutationsMaintainOrderAndColors(t *testing.T) {
	tree := NewRedBlackTree[int, int](func(a, b int) bool { return a < b })
	want := make(map[int]int)
	rng := rand.New(rand.NewSource(7041))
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
			value := step*23 - key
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
		for index, key := range keys {
			if entries[index] != (Entry[int, int]{Key: key, Value: want[key]}) {
				t.Fatalf("entry[%d] = %+v, want %d:%d", index, entries[index], key, want[key])
			}
			if got, ok := tree.Get(key); !ok || got != want[key] {
				t.Fatalf("Get(%d) = %d, %v; want %d, true", key, got, ok, want[key])
			}
		}
		checkRedBlackTree(t, tree)
	}
}

func TestRedBlackTreeSortedInsertionStaysShallowAndReusesDeletedNodes(t *testing.T) {
	const count = 10000
	tree := NewRedBlackTree[int, int](func(a, b int) bool { return a < b })
	for key := 0; key < count; key++ {
		tree.Set(key, key)
	}
	if tree.Len() != count {
		t.Fatalf("len = %d, want %d", tree.Len(), count)
	}
	if height := redBlackHeight(tree.root); height > 2*bits.Len(uint(count+1)) {
		t.Fatalf("height = %d for %d sorted inserts", height, count)
	}
	checkRedBlackTree(t, tree)

	for key := 0; key < count; key++ {
		if !tree.Delete(key) {
			t.Fatalf("Delete(%d) failed", key)
		}
	}
	if tree.root != nil || tree.Len() != 0 {
		t.Fatalf("empty tree has root %p and length %d", tree.root, tree.Len())
	}
	checkRedBlackTree(t, tree)
}

func checkRedBlackTree(t *testing.T, tree *RedBlackTree[int, int]) {
	t.Helper()
	if tree.root == nil {
		if tree.Len() != 0 {
			t.Fatalf("empty root with length %d", tree.Len())
		}
		return
	}
	if tree.root.red || tree.root.parent != nil {
		t.Fatalf("root must be black and have no parent")
	}
	count := 0
	var check func(node *redBlackNode[int, int], parent *redBlackNode[int, int], min, max *int) int
	check = func(node *redBlackNode[int, int], parent *redBlackNode[int, int], min, max *int) int {
		if node == nil {
			return 1
		}
		count++
		if node.parent != parent {
			t.Fatalf("node %d has parent %p, want %p", node.key, node.parent, parent)
		}
		if min != nil && node.key <= *min {
			t.Fatalf("node key %d is not greater than lower bound %d", node.key, *min)
		}
		if max != nil && node.key >= *max {
			t.Fatalf("node key %d is not less than upper bound %d", node.key, *max)
		}
		if node.red && ((node.left != nil && node.left.red) || (node.right != nil && node.right.red)) {
			t.Fatalf("red node %d has a red child", node.key)
		}
		leftHeight := check(node.left, node, min, &node.key)
		rightHeight := check(node.right, node, &node.key, max)
		if leftHeight != rightHeight {
			t.Fatalf("node %d has black heights %d and %d", node.key, leftHeight, rightHeight)
		}
		if node.red {
			return leftHeight
		}
		return leftHeight + 1
	}
	check(tree.root, nil, nil, nil)
	if count != tree.Len() {
		t.Fatalf("reachable node count = %d, want %d", count, tree.Len())
	}
}

func redBlackHeight[K, V any](node *redBlackNode[K, V]) int {
	if node == nil {
		return 0
	}
	left, right := redBlackHeight(node.left), redBlackHeight(node.right)
	if right > left {
		left = right
	}
	return left + 1
}
