package trees

import "github.com/kokizzu/goadsl/algorithms"

type redBlackNode[K, V any] struct {
	key         K
	value       V
	left, right *redBlackNode[K, V]
	parent      *redBlackNode[K, V]
	red         bool
}

// RedBlackTree is a generic ordered map with worst-case O(log n) lookup,
// insertion, and deletion. It uses a caller-supplied strict ordering.
type RedBlackTree[K, V any] struct {
	root *redBlackNode[K, V]
	size int
	less algorithms.Less[K]
}

// NewRedBlackTree creates an empty red-black tree using less to order keys.
func NewRedBlackTree[K, V any](less algorithms.Less[K]) *RedBlackTree[K, V] {
	if less == nil {
		panic("trees: nil red-black ordering")
	}
	return &RedBlackTree[K, V]{less: less}
}

// Len returns the number of keys in the tree.
func (tree *RedBlackTree[K, V]) Len() int { return tree.size }

// Set inserts key/value or replaces the value for an equivalent key. It
// reports true when an existing key was replaced.
func (tree *RedBlackTree[K, V]) Set(key K, value V) (replaced bool) {
	if tree.less == nil {
		panic("trees: use NewRedBlackTree to set an ordering")
	}
	var parent *redBlackNode[K, V]
	node := tree.root
	for node != nil {
		parent = node
		if tree.less(key, node.key) {
			node = node.left
		} else if tree.less(node.key, key) {
			node = node.right
		} else {
			node.value = value
			return true
		}
	}

	added := &redBlackNode[K, V]{key: key, value: value, parent: parent, red: true}
	if parent == nil {
		tree.root = added
	} else if tree.less(key, parent.key) {
		parent.left = added
	} else {
		parent.right = added
	}
	tree.fixAfterInsert(added)
	tree.size++
	return false
}

// Get returns the value for key and whether key is present.
func (tree *RedBlackTree[K, V]) Get(key K) (V, bool) {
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
func (tree *RedBlackTree[K, V]) Delete(key K) bool {
	node := tree.find(key)
	if node == nil {
		return false
	}

	removed := node
	removedWasRed := removed.red
	var fixNode, fixParent *redBlackNode[K, V]
	if node.left == nil {
		fixNode = node.right
		fixParent = node.parent
		tree.transplant(node, node.right)
		if fixNode != nil {
			fixParent = fixNode.parent
		}
	} else if node.right == nil {
		fixNode = node.left
		fixParent = node.parent
		tree.transplant(node, node.left)
		if fixNode != nil {
			fixParent = fixNode.parent
		}
	} else {
		removed = redBlackMinimum(node.right)
		removedWasRed = removed.red
		fixNode = removed.right
		if removed.parent == node {
			fixParent = removed
			if fixNode != nil {
				fixNode.parent = removed
			}
		} else {
			fixParent = removed.parent
			tree.transplant(removed, removed.right)
			removed.right = node.right
			removed.right.parent = removed
		}
		tree.transplant(node, removed)
		removed.left = node.left
		removed.left.parent = removed
		removed.red = node.red
	}

	if !removedWasRed {
		tree.fixAfterDelete(fixNode, fixParent)
	}
	var zeroKey K
	var zeroValue V
	node.key, node.value = zeroKey, zeroValue
	node.left, node.right, node.parent = nil, nil, nil
	tree.size--
	return true
}

// InOrder returns all entries in ascending key order.
func (tree *RedBlackTree[K, V]) InOrder() []Entry[K, V] {
	entries := make([]Entry[K, V], 0, tree.size)
	stack := make([]*redBlackNode[K, V], 0)
	for node := tree.root; node != nil || len(stack) != 0; {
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

func (tree *RedBlackTree[K, V]) find(key K) *redBlackNode[K, V] {
	for node := tree.root; node != nil; {
		if tree.less(key, node.key) {
			node = node.left
		} else if tree.less(node.key, key) {
			node = node.right
		} else {
			return node
		}
	}
	return nil
}

func (tree *RedBlackTree[K, V]) rotateLeft(root *redBlackNode[K, V]) {
	pivot := root.right
	root.right = pivot.left
	if pivot.left != nil {
		pivot.left.parent = root
	}
	pivot.parent = root.parent
	if root.parent == nil {
		tree.root = pivot
	} else if root == root.parent.left {
		root.parent.left = pivot
	} else {
		root.parent.right = pivot
	}
	pivot.left = root
	root.parent = pivot
}

func (tree *RedBlackTree[K, V]) rotateRight(root *redBlackNode[K, V]) {
	pivot := root.left
	root.left = pivot.right
	if pivot.right != nil {
		pivot.right.parent = root
	}
	pivot.parent = root.parent
	if root.parent == nil {
		tree.root = pivot
	} else if root == root.parent.right {
		root.parent.right = pivot
	} else {
		root.parent.left = pivot
	}
	pivot.right = root
	root.parent = pivot
}

func (tree *RedBlackTree[K, V]) fixAfterInsert(node *redBlackNode[K, V]) {
	for node != tree.root && node.parent.red {
		parent := node.parent
		grandparent := parent.parent
		if parent == grandparent.left {
			uncle := grandparent.right
			if redBlackIsRed(uncle) {
				parent.red = false
				uncle.red = false
				grandparent.red = true
				node = grandparent
			} else {
				if node == parent.right {
					node = parent
					tree.rotateLeft(node)
					parent = node.parent
					grandparent = parent.parent
				}
				parent.red = false
				grandparent.red = true
				tree.rotateRight(grandparent)
			}
		} else {
			uncle := grandparent.left
			if redBlackIsRed(uncle) {
				parent.red = false
				uncle.red = false
				grandparent.red = true
				node = grandparent
			} else {
				if node == parent.left {
					node = parent
					tree.rotateRight(node)
					parent = node.parent
					grandparent = parent.parent
				}
				parent.red = false
				grandparent.red = true
				tree.rotateLeft(grandparent)
			}
		}
	}
	tree.root.red = false
}

func (tree *RedBlackTree[K, V]) fixAfterDelete(node, parent *redBlackNode[K, V]) {
	for node != tree.root && !redBlackIsRed(node) {
		if parent == nil {
			break
		}
		if node == parent.left {
			sibling := parent.right
			if redBlackIsRed(sibling) {
				sibling.red = false
				parent.red = true
				tree.rotateLeft(parent)
				sibling = parent.right
			}
			if !redBlackIsRed(redBlackLeft(sibling)) && !redBlackIsRed(redBlackRight(sibling)) {
				if sibling != nil {
					sibling.red = true
				}
				node = parent
				parent = node.parent
			} else {
				if !redBlackIsRed(redBlackRight(sibling)) {
					if sibling.left != nil {
						sibling.left.red = false
					}
					sibling.red = true
					tree.rotateRight(sibling)
					sibling = parent.right
				}
				sibling.red = parent.red
				parent.red = false
				if sibling.right != nil {
					sibling.right.red = false
				}
				tree.rotateLeft(parent)
				node = tree.root
				parent = nil
			}
		} else {
			sibling := parent.left
			if redBlackIsRed(sibling) {
				sibling.red = false
				parent.red = true
				tree.rotateRight(parent)
				sibling = parent.left
			}
			if !redBlackIsRed(redBlackRight(sibling)) && !redBlackIsRed(redBlackLeft(sibling)) {
				if sibling != nil {
					sibling.red = true
				}
				node = parent
				parent = node.parent
			} else {
				if !redBlackIsRed(redBlackLeft(sibling)) {
					if sibling.right != nil {
						sibling.right.red = false
					}
					sibling.red = true
					tree.rotateLeft(sibling)
					sibling = parent.left
				}
				sibling.red = parent.red
				parent.red = false
				if sibling.left != nil {
					sibling.left.red = false
				}
				tree.rotateRight(parent)
				node = tree.root
				parent = nil
			}
		}
	}
	if node != nil {
		node.red = false
	}
}

func (tree *RedBlackTree[K, V]) transplant(old, replacement *redBlackNode[K, V]) {
	if old.parent == nil {
		tree.root = replacement
	} else if old == old.parent.left {
		old.parent.left = replacement
	} else {
		old.parent.right = replacement
	}
	if replacement != nil {
		replacement.parent = old.parent
	}
}

func redBlackMinimum[K, V any](node *redBlackNode[K, V]) *redBlackNode[K, V] {
	for node.left != nil {
		node = node.left
	}
	return node
}

func redBlackIsRed[K, V any](node *redBlackNode[K, V]) bool { return node != nil && node.red }

func redBlackLeft[K, V any](node *redBlackNode[K, V]) *redBlackNode[K, V] {
	if node == nil {
		return nil
	}
	return node.left
}

func redBlackRight[K, V any](node *redBlackNode[K, V]) *redBlackNode[K, V] {
	if node == nil {
		return nil
	}
	return node.right
}
