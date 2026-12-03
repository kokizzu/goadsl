// Package trees contains generic ordered trees with explicit key ordering.
package trees

import "github.com/kokizzu/goadsl/algorithms"

// Entry is one key/value pair returned by an ordered traversal.
type Entry[K, V any] struct {
	Key   K
	Value V
}

type bstNode[K, V any] struct {
	key         K
	value       V
	left, right *bstNode[K, V]
}

// BST is an unbalanced binary-search map. Insert order determines its height.
// Use a self-balancing tree when adversarial or sorted input is expected.
type BST[K, V any] struct {
	root *bstNode[K, V]
	size int
	less algorithms.Less[K]
}

func NewBST[K, V any](less algorithms.Less[K]) *BST[K, V] {
	if less == nil {
		panic("trees: nil BST ordering")
	}
	return &BST[K, V]{less: less}
}

func (t *BST[K, V]) Len() int { return t.size }

// Set inserts key/value or replaces the value for an equivalent key. It
// reports true when an existing key was replaced.
func (t *BST[K, V]) Set(key K, value V) (replaced bool) {
	if t.less == nil {
		panic("trees: use NewBST to set an ordering")
	}
	if t.root == nil {
		t.root = &bstNode[K, V]{key: key, value: value}
		t.size = 1
		return false
	}
	for node := t.root; ; {
		if t.less(key, node.key) {
			if node.left == nil {
				node.left = &bstNode[K, V]{key: key, value: value}
				t.size++
				return false
			}
			node = node.left
		} else if t.less(node.key, key) {
			if node.right == nil {
				node.right = &bstNode[K, V]{key: key, value: value}
				t.size++
				return false
			}
			node = node.right
		} else {
			node.value = value
			return true
		}
	}
}

func (t *BST[K, V]) Get(key K) (V, bool) {
	for node := t.root; node != nil; {
		if t.less(key, node.key) {
			node = node.left
		} else if t.less(node.key, key) {
			node = node.right
		} else {
			return node.value, true
		}
	}
	var zero V
	return zero, false
}

func (t *BST[K, V]) Delete(key K) bool {
	link := &t.root
	for *link != nil {
		node := *link
		if t.less(key, node.key) {
			link = &node.left
			continue
		}
		if t.less(node.key, key) {
			link = &node.right
			continue
		}
		if node.left == nil {
			*link = node.right
		} else if node.right == nil {
			*link = node.left
		} else {
			successorLink := &node.right
			for (*successorLink).left != nil {
				successorLink = &(*successorLink).left
			}
			successor := *successorLink
			node.key, node.value = successor.key, successor.value
			*successorLink = successor.right
		}
		t.size--
		return true
	}
	return false
}

func (t *BST[K, V]) InOrder() []Entry[K, V] {
	entries := make([]Entry[K, V], 0, t.size)
	stack := make([]*bstNode[K, V], 0)
	for node := t.root; node != nil || len(stack) != 0; {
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

type splayNode[K, V any] struct {
	key         K
	value       V
	left, right *splayNode[K, V]
	parent      *splayNode[K, V]
}

// SplayTree is a self-adjusting ordered map. Successful and unsuccessful
// searches move the last accessed node to the root.
type SplayTree[K, V any] struct {
	root *splayNode[K, V]
	size int
	less algorithms.Less[K]
}

func NewSplayTree[K, V any](less algorithms.Less[K]) *SplayTree[K, V] {
	if less == nil {
		panic("trees: nil splay-tree ordering")
	}
	return &SplayTree[K, V]{less: less}
}

func (t *SplayTree[K, V]) Len() int { return t.size }

func (t *SplayTree[K, V]) Set(key K, value V) (replaced bool) {
	if t.less == nil {
		panic("trees: use NewSplayTree to set an ordering")
	}
	if t.root == nil {
		t.root = &splayNode[K, V]{key: key, value: value}
		t.size = 1
		return false
	}
	for node := t.root; ; {
		if t.less(key, node.key) {
			if node.left == nil {
				node.left = &splayNode[K, V]{key: key, value: value, parent: node}
				t.size++
				t.splay(node.left)
				return false
			}
			node = node.left
		} else if t.less(node.key, key) {
			if node.right == nil {
				node.right = &splayNode[K, V]{key: key, value: value, parent: node}
				t.size++
				t.splay(node.right)
				return false
			}
			node = node.right
		} else {
			node.value = value
			t.splay(node)
			return true
		}
	}
}

func (t *SplayTree[K, V]) Get(key K) (V, bool) {
	var last *splayNode[K, V]
	for node := t.root; node != nil; {
		last = node
		if t.less(key, node.key) {
			node = node.left
		} else if t.less(node.key, key) {
			node = node.right
		} else {
			t.splay(node)
			return node.value, true
		}
	}
	if last != nil {
		t.splay(last)
	}
	var zero V
	return zero, false
}

func (t *SplayTree[K, V]) Delete(key K) bool {
	_, ok := t.Get(key)
	if !ok {
		return false
	}
	root := t.root
	left, right := root.left, root.right
	if left != nil {
		left.parent = nil
	}
	if right != nil {
		right.parent = nil
	}
	if left == nil {
		t.root = right
	} else {
		t.root = left
		max := left
		for max.right != nil {
			max = max.right
		}
		t.splay(max)
		t.root.right = right
		if right != nil {
			right.parent = t.root
		}
	}
	root.left, root.right, root.parent = nil, nil, nil
	var zero K
	root.key = zero
	var zeroValue V
	root.value = zeroValue
	t.size--
	return true
}

func (t *SplayTree[K, V]) InOrder() []Entry[K, V] {
	entries := make([]Entry[K, V], 0, t.size)
	stack := make([]*splayNode[K, V], 0)
	for node := t.root; node != nil || len(stack) != 0; {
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

func (t *SplayTree[K, V]) splay(node *splayNode[K, V]) {
	for node.parent != nil {
		parent := node.parent
		grand := parent.parent
		if grand == nil {
			t.rotate(node)
		} else if (grand.left == parent) == (parent.left == node) {
			t.rotate(parent)
			t.rotate(node)
		} else {
			t.rotate(node)
			t.rotate(node)
		}
	}
}

func (t *SplayTree[K, V]) rotate(node *splayNode[K, V]) {
	parent := node.parent
	grand := parent.parent
	if parent.left == node {
		parent.left = node.right
		if node.right != nil {
			node.right.parent = parent
		}
		node.right = parent
	} else {
		parent.right = node.left
		if node.left != nil {
			node.left.parent = parent
		}
		node.left = parent
	}
	parent.parent = node
	node.parent = grand
	if grand == nil {
		t.root = node
	} else if grand.left == parent {
		grand.left = node
	} else {
		grand.right = node
	}
}
