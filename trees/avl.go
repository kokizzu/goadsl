package trees

import "github.com/kokizzu/goadsl/algorithms"

type avlNode[K, V any] struct {
	key                 K
	value               V
	left, right         *avlNode[K, V]
	height, subtreeSize int
}

// AVLTree is a generic ordered map that keeps subtree heights within one.
// Set, Get, Delete, Rank, and Select take O(log n) worst-case time.
type AVLTree[K, V any] struct {
	root *avlNode[K, V]
	size int
	less algorithms.Less[K]
}

// NewAVLTree creates an empty AVL tree using less to order keys.
func NewAVLTree[K, V any](less algorithms.Less[K]) *AVLTree[K, V] {
	if less == nil {
		panic("trees: nil AVL ordering")
	}
	return &AVLTree[K, V]{less: less}
}

// Len returns the number of keys in the tree.
func (tree *AVLTree[K, V]) Len() int { return tree.size }

// Rank returns the number of keys strictly less than key. For a missing key,
// it returns the index where key would appear in an in-order traversal.
func (tree *AVLTree[K, V]) Rank(key K) int {
	rank := 0
	for node := tree.root; node != nil; {
		if tree.less(key, node.key) {
			node = node.left
		} else if tree.less(node.key, key) {
			rank += avlSubtreeSize(node.left) + 1
			node = node.right
		} else {
			return rank + avlSubtreeSize(node.left)
		}
	}
	return rank
}

// Select returns the entry at the zero-based index in ascending key order.
// It returns false when index is outside [0, Len()).
func (tree *AVLTree[K, V]) Select(index int) (Entry[K, V], bool) {
	if index < 0 || index >= tree.size {
		return Entry[K, V]{}, false
	}
	for node := tree.root; node != nil; {
		leftSize := avlSubtreeSize(node.left)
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

// Set inserts key/value or replaces the value for an equivalent key. It
// reports true when an existing key was replaced.
func (tree *AVLTree[K, V]) Set(key K, value V) (replaced bool) {
	if tree.less == nil {
		panic("trees: use NewAVLTree to set an ordering")
	}
	tree.root, replaced = avlInsert(tree.root, key, value, tree.less)
	if !replaced {
		tree.size++
	}
	return replaced
}

// Get returns the value for key and whether key is present.
func (tree *AVLTree[K, V]) Get(key K) (V, bool) {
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
func (tree *AVLTree[K, V]) Delete(key K) bool {
	var deleted bool
	tree.root, deleted = avlDelete(tree.root, key, tree.less)
	if deleted {
		tree.size--
	}
	return deleted
}

// InOrder returns all entries in ascending key order.
func (tree *AVLTree[K, V]) InOrder() []Entry[K, V] {
	entries := make([]Entry[K, V], 0, tree.size)
	stack := make([]*avlNode[K, V], 0)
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

func avlHeight[K, V any](node *avlNode[K, V]) int {
	if node == nil {
		return 0
	}
	return node.height
}

func avlSubtreeSize[K, V any](node *avlNode[K, V]) int {
	if node == nil {
		return 0
	}
	return node.subtreeSize
}

func avlUpdate[K, V any](node *avlNode[K, V]) {
	left, right := avlHeight(node.left), avlHeight(node.right)
	if left < right {
		left = right
	}
	node.height = left + 1
	node.subtreeSize = avlSubtreeSize(node.left) + avlSubtreeSize(node.right) + 1
}

func avlRotateRight[K, V any](root *avlNode[K, V]) *avlNode[K, V] {
	pivot := root.left
	root.left = pivot.right
	pivot.right = root
	avlUpdate(root)
	avlUpdate(pivot)
	return pivot
}

func avlRotateLeft[K, V any](root *avlNode[K, V]) *avlNode[K, V] {
	pivot := root.right
	root.right = pivot.left
	pivot.left = root
	avlUpdate(root)
	avlUpdate(pivot)
	return pivot
}

func avlBalance[K, V any](node *avlNode[K, V]) int {
	return avlHeight(node.left) - avlHeight(node.right)
}

func avlRebalance[K, V any](node *avlNode[K, V]) *avlNode[K, V] {
	if node == nil {
		return nil
	}
	avlUpdate(node)
	balance := avlBalance(node)
	if balance > 1 {
		if avlBalance(node.left) < 0 {
			node.left = avlRotateLeft(node.left)
		}
		return avlRotateRight(node)
	}
	if balance < -1 {
		if avlBalance(node.right) > 0 {
			node.right = avlRotateRight(node.right)
		}
		return avlRotateLeft(node)
	}
	return node
}

func avlInsert[K, V any](node *avlNode[K, V], key K, value V, less algorithms.Less[K]) (*avlNode[K, V], bool) {
	if node == nil {
		return &avlNode[K, V]{key: key, value: value, height: 1, subtreeSize: 1}, false
	}
	if less(key, node.key) {
		var replaced bool
		node.left, replaced = avlInsert(node.left, key, value, less)
		return avlRebalance(node), replaced
	}
	if less(node.key, key) {
		var replaced bool
		node.right, replaced = avlInsert(node.right, key, value, less)
		return avlRebalance(node), replaced
	}
	node.value = value
	return node, true
}

func avlDelete[K, V any](node *avlNode[K, V], key K, less algorithms.Less[K]) (*avlNode[K, V], bool) {
	if node == nil {
		return nil, false
	}
	if less(key, node.key) {
		var deleted bool
		node.left, deleted = avlDelete(node.left, key, less)
		if deleted {
			node = avlRebalance(node)
		}
		return node, deleted
	}
	if less(node.key, key) {
		var deleted bool
		node.right, deleted = avlDelete(node.right, key, less)
		if deleted {
			node = avlRebalance(node)
		}
		return node, deleted
	}
	if node.left == nil {
		return node.right, true
	}
	if node.right == nil {
		return node.left, true
	}
	successor := node.right
	for successor.left != nil {
		successor = successor.left
	}
	node.key, node.value = successor.key, successor.value
	node.right, _ = avlDelete(node.right, successor.key, less)
	return avlRebalance(node), true
}
