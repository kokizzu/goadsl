package trees

import "github.com/kokizzu/goadsl/algorithms"

type treapNode[K, V any] struct {
	key         K
	value       V
	priority    uint64
	left, right *treapNode[K, V]
	subtreeSize int
}

// TreapMap is a generic ordered map whose keys obey the search-tree order and
// whose nodes obey a randomized max-heap priority order. Operations take
// expected O(log n) time and O(n) worst-case time. Rank and Select use cached
// subtree sizes and have the same bounds.
type TreapMap[K, V any] struct {
	root *treapNode[K, V]
	size int
	less algorithms.Less[K]
	rng  uint64
}

// NewTreapMap creates an empty ordered map. seed controls the deterministic
// priority stream; use a seed independent of input keys when adversarial keys
// are possible.
func NewTreapMap[K, V any](less algorithms.Less[K], seed uint64) *TreapMap[K, V] {
	if less == nil {
		panic("trees: nil treap ordering")
	}
	return &TreapMap[K, V]{less: less, rng: seed}
}

// Len returns the number of distinct keys in the map.
func (tree *TreapMap[K, V]) Len() int { return tree.size }

// Set inserts key/value or replaces the value for an equivalent key. It
// reports true when an existing key was replaced.
func (tree *TreapMap[K, V]) Set(key K, value V) (replaced bool) {
	if tree.less == nil {
		panic("trees: use NewTreapMap to set an ordering")
	}
	tree.root, replaced = treapInsert(tree.root, key, value, &tree.rng, tree.less)
	if !replaced {
		tree.size++
	}
	return replaced
}

// Get returns the value for key and whether key is present.
func (tree *TreapMap[K, V]) Get(key K) (V, bool) {
	for node := tree.root; node != nil; {
		if tree.less(key, node.key) {
			node = node.left
		} else if tree.less(node.key, key) {
			node = node.right
		} else {
			return node.value, true
		}
	}
	var zero V
	return zero, false
}

// Delete removes key and reports whether it existed.
func (tree *TreapMap[K, V]) Delete(key K) bool {
	var deleted bool
	tree.root, deleted = treapDelete(tree.root, key, tree.less)
	if deleted {
		tree.size--
	}
	return deleted
}

// Rank returns the number of keys strictly less than key. For a missing key,
// it returns the index where key would appear in an in-order traversal.
func (tree *TreapMap[K, V]) Rank(key K) int {
	rank := 0
	for node := tree.root; node != nil; {
		if tree.less(key, node.key) {
			node = node.left
		} else if tree.less(node.key, key) {
			rank += treapSubtreeSize(node.left) + 1
			node = node.right
		} else {
			return rank + treapSubtreeSize(node.left)
		}
	}
	return rank
}

// Select returns the entry at the zero-based index in ascending key order.
// It returns false when index is outside [0, Len()).
func (tree *TreapMap[K, V]) Select(index int) (Entry[K, V], bool) {
	if index < 0 || index >= tree.size {
		return Entry[K, V]{}, false
	}
	for node := tree.root; node != nil; {
		leftSize := treapSubtreeSize(node.left)
		switch {
		case index < leftSize:
			node = node.left
		case index == leftSize:
			return Entry[K, V]{Key: node.key, Value: node.value}, true
		default:
			index -= leftSize + 1
			node = node.right
		}
	}
	return Entry[K, V]{}, false
}

// InOrder returns all entries in ascending key order.
func (tree *TreapMap[K, V]) InOrder() []Entry[K, V] {
	entries := make([]Entry[K, V], 0, tree.size)
	stack := make([]*treapNode[K, V], 0)
	for node := tree.root; node != nil || len(stack) > 0; {
		for node != nil {
			stack = append(stack, node)
			node = node.left
		}
		node = stack[len(stack)-1]
		stack = stack[:len(stack)-1]
		entries = append(entries, Entry[K, V]{Key: node.key, Value: node.value})
		node = node.right
	}
	return entries
}

// Clear removes all entries and resets the root while preserving the
// deterministic priority stream's current state.
func (tree *TreapMap[K, V]) Clear() {
	tree.root = nil
	tree.size = 0
}

func treapNextPriority(state *uint64) uint64 {
	*state += 0x9e3779b97f4a7c15
	value := *state
	value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
	value = (value ^ (value >> 27)) * 0x94d049bb133111eb
	return value ^ (value >> 31)
}

func treapSubtreeSize[K, V any](node *treapNode[K, V]) int {
	if node == nil {
		return 0
	}
	return node.subtreeSize
}

func treapUpdate[K, V any](node *treapNode[K, V]) {
	node.subtreeSize = treapSubtreeSize(node.left) + treapSubtreeSize(node.right) + 1
}

func treapRotateRight[K, V any](root *treapNode[K, V]) *treapNode[K, V] {
	pivot := root.left
	root.left = pivot.right
	pivot.right = root
	treapUpdate(root)
	treapUpdate(pivot)
	return pivot
}

func treapRotateLeft[K, V any](root *treapNode[K, V]) *treapNode[K, V] {
	pivot := root.right
	root.right = pivot.left
	pivot.left = root
	treapUpdate(root)
	treapUpdate(pivot)
	return pivot
}

func treapInsert[K, V any](node *treapNode[K, V], key K, value V, rng *uint64, less algorithms.Less[K]) (*treapNode[K, V], bool) {
	if node == nil {
		return &treapNode[K, V]{key: key, value: value, priority: treapNextPriority(rng), subtreeSize: 1}, false
	}
	if less(key, node.key) {
		var replaced bool
		node.left, replaced = treapInsert(node.left, key, value, rng, less)
		if node.left.priority > node.priority {
			node = treapRotateRight(node)
		} else {
			treapUpdate(node)
		}
		return node, replaced
	}
	if less(node.key, key) {
		var replaced bool
		node.right, replaced = treapInsert(node.right, key, value, rng, less)
		if node.right.priority > node.priority {
			node = treapRotateLeft(node)
		} else {
			treapUpdate(node)
		}
		return node, replaced
	}
	node.value = value
	return node, true
}

func treapDelete[K, V any](node *treapNode[K, V], key K, less algorithms.Less[K]) (*treapNode[K, V], bool) {
	if node == nil {
		return nil, false
	}
	if less(key, node.key) {
		var deleted bool
		node.left, deleted = treapDelete(node.left, key, less)
		if deleted {
			treapUpdate(node)
		}
		return node, deleted
	}
	if less(node.key, key) {
		var deleted bool
		node.right, deleted = treapDelete(node.right, key, less)
		if deleted {
			treapUpdate(node)
		}
		return node, deleted
	}
	return treapMerge(node.left, node.right), true
}

func treapMerge[K, V any](left, right *treapNode[K, V]) *treapNode[K, V] {
	if left == nil {
		return right
	}
	if right == nil {
		return left
	}
	if left.priority >= right.priority {
		left.right = treapMerge(left.right, right)
		treapUpdate(left)
		return left
	}
	right.left = treapMerge(left, right.left)
	treapUpdate(right)
	return right
}
