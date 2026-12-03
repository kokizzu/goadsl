package trees

import "github.com/kokizzu/goadsl/algorithms"

const bPlusMaxKeys = 7
const bPlusMinLeafKeys = 4
const bPlusMinInternalKeys = 3

type bPlusTreeNode[K, V any] struct {
	keys     [bPlusMaxKeys + 1]K
	values   [bPlusMaxKeys + 1]V
	children [bPlusMaxKeys + 2]*bPlusTreeNode[K, V]
	count    int
	leaf     bool
	next     *bPlusTreeNode[K, V]
}

// BPlusTree is a generic ordered map whose values live only in linked leaves.
// Internal nodes store separator keys and have at most eight children. Search,
// insertion, deletion, and range scans take O(log n), O(log n), O(log n), and
// O(log n + k) time respectively, where k is the number of returned entries.
type BPlusTree[K, V any] struct {
	root *bPlusTreeNode[K, V]
	size int
	less algorithms.Less[K]
}

// NewBPlusTree creates an empty B+ tree using less to order keys.
func NewBPlusTree[K, V any](less algorithms.Less[K]) *BPlusTree[K, V] {
	if less == nil {
		panic("trees: nil B+ tree ordering")
	}
	return &BPlusTree[K, V]{less: less}
}

// Len returns the number of keys in the tree.
func (tree *BPlusTree[K, V]) Len() int { return tree.size }

// Set inserts key/value or replaces the value for an equivalent key. It
// reports true when an existing key was replaced. Equivalent keys retain the
// first key value that was inserted.
func (tree *BPlusTree[K, V]) Set(key K, value V) (replaced bool) {
	if tree.less == nil {
		panic("trees: use NewBPlusTree to set an ordering")
	}
	if tree.root == nil {
		tree.root = &bPlusTreeNode[K, V]{leaf: true}
	}
	leaf, index := bPlusFindLeaf(tree.root, key, tree.less)
	if index < leaf.count && bPlusEquivalent(leaf.keys[index], key, tree.less) {
		leaf.values[index] = value
		return true
	}
	right, separator := bPlusInsertNew(tree.root, key, value, tree.less)
	if right != nil {
		root := &bPlusTreeNode[K, V]{leaf: false, count: 1}
		root.keys[0] = separator
		root.children[0] = tree.root
		root.children[1] = right
		tree.root = root
	}
	tree.size++
	return false
}

// Get returns the value for key and whether key is present.
func (tree *BPlusTree[K, V]) Get(key K) (V, bool) {
	if tree.root != nil {
		leaf, index := bPlusFindLeaf(tree.root, key, tree.less)
		if index < leaf.count && bPlusEquivalent(leaf.keys[index], key, tree.less) {
			return leaf.values[index], true
		}
	}
	var zero V
	return zero, false
}

// Delete removes key and reports whether it existed.
func (tree *BPlusTree[K, V]) Delete(key K) bool {
	if tree.root == nil {
		return false
	}
	leaf, index := bPlusFindLeaf(tree.root, key, tree.less)
	if index >= leaf.count || !bPlusEquivalent(leaf.keys[index], key, tree.less) {
		return false
	}
	bPlusDeleteFrom(tree.root, key, tree.less)
	tree.size--
	if tree.root.count == 0 {
		oldRoot := tree.root
		if oldRoot.leaf {
			tree.root = nil
		} else {
			tree.root = oldRoot.children[0]
			oldRoot.children[0] = nil
		}
		bPlusClearNode(oldRoot)
	}
	return true
}

// Range returns entries whose keys are in the half-open interval [lower, upper)
// according to the tree's ordering.
func (tree *BPlusTree[K, V]) Range(lower, upper K) []Entry[K, V] {
	if tree.root == nil || !tree.less(lower, upper) {
		return nil
	}
	leaf, index := bPlusFindLeaf(tree.root, lower, tree.less)
	entries := make([]Entry[K, V], 0)
	for leaf != nil {
		for ; index < leaf.count; index++ {
			key := leaf.keys[index]
			if !tree.less(key, upper) {
				return entries
			}
			entries = append(entries, Entry[K, V]{Key: key, Value: leaf.values[index]})
		}
		leaf = leaf.next
		index = 0
	}
	return entries
}

// InOrder returns all entries in ascending tree order.
func (tree *BPlusTree[K, V]) InOrder() []Entry[K, V] {
	entries := make([]Entry[K, V], 0, tree.size)
	if tree.root == nil {
		return entries
	}
	leaf := tree.root
	for !leaf.leaf {
		leaf = leaf.children[0]
	}
	for ; leaf != nil; leaf = leaf.next {
		for i := 0; i < leaf.count; i++ {
			entries = append(entries, Entry[K, V]{Key: leaf.keys[i], Value: leaf.values[i]})
		}
	}
	return entries
}

func bPlusEquivalent[K any](a, b K, less algorithms.Less[K]) bool {
	return !less(a, b) && !less(b, a)
}

func bPlusLowerBound[K, V any](node *bPlusTreeNode[K, V], key K, less algorithms.Less[K]) int {
	low, high := 0, node.count
	for low < high {
		middle := low + (high-low)/2
		if less(node.keys[middle], key) {
			low = middle + 1
		} else {
			high = middle
		}
	}
	return low
}

func bPlusChildIndex[K, V any](node *bPlusTreeNode[K, V], key K, less algorithms.Less[K]) int {
	index := 0
	for index < node.count && !less(key, node.keys[index]) {
		index++
	}
	return index
}

func bPlusFindLeaf[K, V any](node *bPlusTreeNode[K, V], key K, less algorithms.Less[K]) (*bPlusTreeNode[K, V], int) {
	for !node.leaf {
		node = node.children[bPlusChildIndex(node, key, less)]
	}
	return node, bPlusLowerBound(node, key, less)
}

func bPlusInsertNew[K, V any](node *bPlusTreeNode[K, V], key K, value V, less algorithms.Less[K]) (*bPlusTreeNode[K, V], K) {
	if node.leaf {
		index := bPlusLowerBound(node, key, less)
		for i := node.count; i > index; i-- {
			node.keys[i] = node.keys[i-1]
			node.values[i] = node.values[i-1]
		}
		node.keys[index] = key
		node.values[index] = value
		node.count++
		if node.count <= bPlusMaxKeys {
			var zero K
			return nil, zero
		}
		leftCount := node.count / 2
		right := &bPlusTreeNode[K, V]{leaf: true, count: node.count - leftCount, next: node.next}
		for i := 0; i < right.count; i++ {
			right.keys[i] = node.keys[leftCount+i]
			right.values[i] = node.values[leftCount+i]
		}
		var zeroKey K
		var zeroValue V
		for i := leftCount; i < node.count; i++ {
			node.keys[i] = zeroKey
			node.values[i] = zeroValue
		}
		node.count = leftCount
		node.next = right
		return right, right.keys[0]
	}

	index := bPlusChildIndex(node, key, less)
	right, separator := bPlusInsertNew(node.children[index], key, value, less)
	if right == nil {
		var zero K
		return nil, zero
	}
	for i := node.count; i > index; i-- {
		node.keys[i] = node.keys[i-1]
	}
	for i := node.count; i > index; i-- {
		node.children[i+1] = node.children[i]
	}
	node.keys[index] = separator
	node.children[index+1] = right
	node.count++
	if node.count <= bPlusMaxKeys {
		var zero K
		return nil, zero
	}
	promoteAt := node.count / 2
	promoted := node.keys[promoteAt]
	rightNode := &bPlusTreeNode[K, V]{leaf: false, count: node.count - promoteAt - 1}
	for i := 0; i < rightNode.count; i++ {
		rightNode.keys[i] = node.keys[promoteAt+1+i]
	}
	for i := 0; i <= rightNode.count; i++ {
		rightNode.children[i] = node.children[promoteAt+1+i]
		node.children[promoteAt+1+i] = nil
	}
	var zero K
	for i := promoteAt; i < node.count; i++ {
		node.keys[i] = zero
	}
	node.count = promoteAt
	return rightNode, promoted
}

func bPlusDeleteFrom[K, V any](node *bPlusTreeNode[K, V], key K, less algorithms.Less[K]) bool {
	if node.leaf {
		index := bPlusLowerBound(node, key, less)
		for i := index; i < node.count-1; i++ {
			node.keys[i] = node.keys[i+1]
			node.values[i] = node.values[i+1]
		}
		var zeroKey K
		var zeroValue V
		node.keys[node.count-1] = zeroKey
		node.values[node.count-1] = zeroValue
		node.count--
		return true
	}
	index := bPlusChildIndex(node, key, less)
	if !bPlusDeleteFrom(node.children[index], key, less) {
		return false
	}
	// An internal merge or borrow uses the current lower bound from its
	// separator. Refresh before repairing underflow because deletion may have
	// removed that separator's former leaf minimum.
	bPlusRefreshSeparators(node)
	child := node.children[index]
	minimum := bPlusMinInternalKeys
	if child.leaf {
		minimum = bPlusMinLeafKeys
	}
	if child.count < minimum {
		bPlusRebalanceChild(node, index)
	}
	bPlusRefreshSeparators(node)
	return true
}

func bPlusRebalanceChild[K, V any](parent *bPlusTreeNode[K, V], index int) {
	child := parent.children[index]
	minimum := bPlusMinInternalKeys
	if child.leaf {
		minimum = bPlusMinLeafKeys
	}
	if index > 0 && parent.children[index-1].count > minimum {
		bPlusBorrowPrevious(parent, index)
		return
	}
	if index < parent.count && parent.children[index+1].count > minimum {
		bPlusBorrowNext(parent, index)
		return
	}
	if index > 0 {
		bPlusMergeChildren(parent, index-1)
	} else {
		bPlusMergeChildren(parent, index)
	}
}

func bPlusBorrowPrevious[K, V any](parent *bPlusTreeNode[K, V], index int) {
	child, sibling := parent.children[index], parent.children[index-1]
	if child.leaf {
		for i := child.count; i > 0; i-- {
			child.keys[i] = child.keys[i-1]
			child.values[i] = child.values[i-1]
		}
		last := sibling.count - 1
		child.keys[0] = sibling.keys[last]
		child.values[0] = sibling.values[last]
		var zeroKey K
		var zeroValue V
		sibling.keys[last] = zeroKey
		sibling.values[last] = zeroValue
		sibling.count--
		child.count++
		return
	}
	for i := child.count; i > 0; i-- {
		child.keys[i] = child.keys[i-1]
	}
	for i := child.count + 1; i > 0; i-- {
		child.children[i] = child.children[i-1]
	}
	child.keys[0] = parent.keys[index-1]
	child.children[0] = sibling.children[sibling.count]
	sibling.children[sibling.count] = nil
	parent.keys[index-1] = sibling.keys[sibling.count-1]
	var zeroKey K
	sibling.keys[sibling.count-1] = zeroKey
	sibling.count--
	child.count++
}

func bPlusBorrowNext[K, V any](parent *bPlusTreeNode[K, V], index int) {
	child, sibling := parent.children[index], parent.children[index+1]
	if child.leaf {
		child.keys[child.count] = sibling.keys[0]
		child.values[child.count] = sibling.values[0]
		for i := 0; i < sibling.count-1; i++ {
			sibling.keys[i] = sibling.keys[i+1]
			sibling.values[i] = sibling.values[i+1]
		}
		var zeroKey K
		var zeroValue V
		sibling.keys[sibling.count-1] = zeroKey
		sibling.values[sibling.count-1] = zeroValue
		sibling.count--
		child.count++
		return
	}
	child.keys[child.count] = parent.keys[index]
	child.children[child.count+1] = sibling.children[0]
	parent.keys[index] = sibling.keys[0]
	for i := 0; i < sibling.count-1; i++ {
		sibling.keys[i] = sibling.keys[i+1]
	}
	for i := 0; i < sibling.count; i++ {
		sibling.children[i] = sibling.children[i+1]
	}
	var zeroKey K
	sibling.keys[sibling.count-1] = zeroKey
	sibling.children[sibling.count] = nil
	sibling.count--
	child.count++
}

func bPlusMergeChildren[K, V any](parent *bPlusTreeNode[K, V], separatorIndex int) {
	left, right := parent.children[separatorIndex], parent.children[separatorIndex+1]
	if left.leaf {
		for i := 0; i < right.count; i++ {
			left.keys[left.count+i] = right.keys[i]
			left.values[left.count+i] = right.values[i]
		}
		left.count += right.count
		left.next = right.next
	} else {
		left.keys[left.count] = parent.keys[separatorIndex]
		for i := 0; i < right.count; i++ {
			left.keys[left.count+1+i] = right.keys[i]
		}
		for i := 0; i <= right.count; i++ {
			left.children[left.count+1+i] = right.children[i]
			right.children[i] = nil
		}
		left.count += right.count + 1
	}
	oldCount := parent.count
	for i := separatorIndex; i < oldCount-1; i++ {
		parent.keys[i] = parent.keys[i+1]
	}
	for i := separatorIndex + 1; i < oldCount; i++ {
		parent.children[i] = parent.children[i+1]
	}
	var zeroKey K
	parent.keys[oldCount-1] = zeroKey
	parent.children[oldCount] = nil
	parent.count--
	bPlusClearNode(right)
}

func bPlusRefreshSeparators[K, V any](node *bPlusTreeNode[K, V]) {
	for i := 0; i < node.count; i++ {
		node.keys[i] = bPlusSubtreeMinimum(node.children[i+1])
	}
}

func bPlusSubtreeMinimum[K, V any](node *bPlusTreeNode[K, V]) K {
	for !node.leaf {
		node = node.children[0]
	}
	return node.keys[0]
}

func bPlusClearNode[K, V any](node *bPlusTreeNode[K, V]) {
	var zeroKey K
	var zeroValue V
	for i := range node.keys {
		node.keys[i] = zeroKey
		node.values[i] = zeroValue
	}
	for i := range node.children {
		node.children[i] = nil
	}
	node.count = 0
	node.next = nil
	node.leaf = false
}
