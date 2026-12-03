package trees

import "github.com/kokizzu/goadsl/algorithms"

const bTreeDegree = 4
const bTreeMaxKeys = 2*bTreeDegree - 1
const bTreeMinKeys = bTreeDegree - 1

type bTreeNode[K, V any] struct {
	keys     [bTreeMaxKeys]K
	values   [bTreeMaxKeys]V
	children [bTreeMaxKeys + 1]*bTreeNode[K, V]
	count    int
	leaf     bool
}

// BTree is a generic ordered map with minimum degree four. Its nodes keep up
// to seven entries, and lookup, insertion, and deletion take O(log n) time.
type BTree[K, V any] struct {
	root *bTreeNode[K, V]
	size int
	less algorithms.Less[K]
}

// NewBTree creates an empty B-tree using less to order keys.
func NewBTree[K, V any](less algorithms.Less[K]) *BTree[K, V] {
	if less == nil {
		panic("trees: nil B-tree ordering")
	}
	return &BTree[K, V]{less: less}
}

// Len returns the number of keys in the tree.
func (tree *BTree[K, V]) Len() int { return tree.size }

// Set inserts key/value or replaces the value for an equivalent key. It
// reports true when an existing key was replaced.
func (tree *BTree[K, V]) Set(key K, value V) (replaced bool) {
	if tree.less == nil {
		panic("trees: use NewBTree to set an ordering")
	}
	if node, index, found := bTreeFind(tree.root, key, tree.less); found {
		node.values[index] = value
		return true
	}
	if tree.root == nil {
		tree.root = &bTreeNode[K, V]{leaf: true}
	}
	if tree.root.count == bTreeMaxKeys {
		root := &bTreeNode[K, V]{children: [bTreeMaxKeys + 1]*bTreeNode[K, V]{tree.root}}
		bTreeSplitChild(root, 0)
		tree.root = root
	}
	bTreeInsertNonFull(tree.root, key, value, tree.less)
	tree.size++
	return false
}

// Get returns the value for key and whether key is present.
func (tree *BTree[K, V]) Get(key K) (V, bool) {
	node, index, found := bTreeFind(tree.root, key, tree.less)
	if found {
		return node.values[index], true
	}
	var zero V
	return zero, false
}

// Delete removes key and reports whether it existed.
func (tree *BTree[K, V]) Delete(key K) bool {
	if tree.root == nil {
		return false
	}
	if _, _, found := bTreeFind(tree.root, key, tree.less); !found {
		return false
	}
	if !bTreeDelete(tree.root, key, tree.less) {
		return false
	}
	tree.size--
	if tree.root.count == 0 {
		if tree.root.leaf {
			tree.root = nil
		} else {
			tree.root = tree.root.children[0]
		}
	}
	return true
}

// InOrder returns all entries in ascending key order.
func (tree *BTree[K, V]) InOrder() []Entry[K, V] {
	entries := make([]Entry[K, V], 0, tree.size)
	bTreeAppendEntries(tree.root, &entries)
	return entries
}

func bTreeFind[K, V any](node *bTreeNode[K, V], key K, less algorithms.Less[K]) (*bTreeNode[K, V], int, bool) {
	for node != nil {
		lo, hi := 0, node.count
		for lo < hi {
			middle := lo + (hi-lo)/2
			if less(node.keys[middle], key) {
				lo = middle + 1
			} else {
				hi = middle
			}
		}
		if lo < node.count && !less(key, node.keys[lo]) {
			return node, lo, true
		}
		if node.leaf {
			return nil, 0, false
		}
		node = node.children[lo]
	}
	return nil, 0, false
}

func bTreeInsertNonFull[K, V any](node *bTreeNode[K, V], key K, value V, less algorithms.Less[K]) {
	index := node.count - 1
	if node.leaf {
		for index >= 0 && less(key, node.keys[index]) {
			node.keys[index+1] = node.keys[index]
			node.values[index+1] = node.values[index]
			index--
		}
		node.keys[index+1] = key
		node.values[index+1] = value
		node.count++
		return
	}
	for index >= 0 && less(key, node.keys[index]) {
		index--
	}
	index++
	if node.children[index].count == bTreeMaxKeys {
		bTreeSplitChild(node, index)
		if less(node.keys[index], key) {
			index++
		}
	}
	bTreeInsertNonFull(node.children[index], key, value, less)
}

func bTreeSplitChild[K, V any](parent *bTreeNode[K, V], index int) {
	child := parent.children[index]
	sibling := &bTreeNode[K, V]{leaf: child.leaf, count: bTreeMinKeys}
	for offset := 0; offset < bTreeMinKeys; offset++ {
		sibling.keys[offset] = child.keys[offset+bTreeDegree]
		sibling.values[offset] = child.values[offset+bTreeDegree]
	}
	if !child.leaf {
		for offset := 0; offset < bTreeDegree; offset++ {
			sibling.children[offset] = child.children[offset+bTreeDegree]
			child.children[offset+bTreeDegree] = nil
		}
	}
	for i := parent.count; i >= index+1; i-- {
		parent.children[i+1] = parent.children[i]
	}
	parent.children[index+1] = sibling
	for i := parent.count - 1; i >= index; i-- {
		parent.keys[i+1] = parent.keys[i]
		parent.values[i+1] = parent.values[i]
	}
	parent.keys[index] = child.keys[bTreeMinKeys]
	parent.values[index] = child.values[bTreeMinKeys]
	parent.count++
	var zeroKey K
	var zeroValue V
	for i := bTreeMinKeys; i < bTreeMaxKeys; i++ {
		child.keys[i] = zeroKey
		child.values[i] = zeroValue
	}
	child.count = bTreeMinKeys
}

func bTreeDelete[K, V any](node *bTreeNode[K, V], key K, less algorithms.Less[K]) bool {
	index := 0
	for index < node.count && less(node.keys[index], key) {
		index++
	}
	found := index < node.count && !less(key, node.keys[index])
	if found {
		if node.leaf {
			bTreeRemoveLeafKey(node, index)
			return true
		}
		left, right := node.children[index], node.children[index+1]
		if left.count >= bTreeDegree {
			predecessor := left
			for !predecessor.leaf {
				predecessor = predecessor.children[predecessor.count]
			}
			node.keys[index] = predecessor.keys[predecessor.count-1]
			node.values[index] = predecessor.values[predecessor.count-1]
			bTreeDelete(left, node.keys[index], less)
			return true
		}
		if right.count >= bTreeDegree {
			successor := right
			for !successor.leaf {
				successor = successor.children[0]
			}
			node.keys[index] = successor.keys[0]
			node.values[index] = successor.values[0]
			bTreeDelete(right, node.keys[index], less)
			return true
		}
		bTreeMergeChildren(node, index)
		return bTreeDelete(left, key, less)
	}
	if node.leaf {
		return false
	}
	child := node.children[index]
	if child.count == bTreeMinKeys {
		if index > 0 && node.children[index-1].count >= bTreeDegree {
			bTreeBorrowFromPrevious(node, index)
		} else if index < node.count && node.children[index+1].count >= bTreeDegree {
			bTreeBorrowFromNext(node, index)
		} else if index < node.count {
			bTreeMergeChildren(node, index)
		} else {
			bTreeMergeChildren(node, index-1)
			index--
		}
	}
	return bTreeDelete(node.children[index], key, less)
}

func bTreeRemoveLeafKey[K, V any](node *bTreeNode[K, V], index int) {
	for i := index; i < node.count-1; i++ {
		node.keys[i] = node.keys[i+1]
		node.values[i] = node.values[i+1]
	}
	var zeroKey K
	var zeroValue V
	node.keys[node.count-1] = zeroKey
	node.values[node.count-1] = zeroValue
	node.count--
}

func bTreeBorrowFromPrevious[K, V any](parent *bTreeNode[K, V], index int) {
	child, sibling := parent.children[index], parent.children[index-1]
	for i := child.count - 1; i >= 0; i-- {
		child.keys[i+1] = child.keys[i]
		child.values[i+1] = child.values[i]
	}
	if !child.leaf {
		for i := child.count; i >= 0; i-- {
			child.children[i+1] = child.children[i]
		}
		child.children[0] = sibling.children[sibling.count]
		sibling.children[sibling.count] = nil
	}
	child.keys[0] = parent.keys[index-1]
	child.values[0] = parent.values[index-1]
	parent.keys[index-1] = sibling.keys[sibling.count-1]
	parent.values[index-1] = sibling.values[sibling.count-1]
	var zeroKey K
	var zeroValue V
	sibling.keys[sibling.count-1] = zeroKey
	sibling.values[sibling.count-1] = zeroValue
	sibling.count--
	child.count++
}

func bTreeBorrowFromNext[K, V any](parent *bTreeNode[K, V], index int) {
	child, sibling := parent.children[index], parent.children[index+1]
	child.keys[child.count] = parent.keys[index]
	child.values[child.count] = parent.values[index]
	if !child.leaf {
		child.children[child.count+1] = sibling.children[0]
	}
	parent.keys[index] = sibling.keys[0]
	parent.values[index] = sibling.values[0]
	for i := 0; i < sibling.count-1; i++ {
		sibling.keys[i] = sibling.keys[i+1]
		sibling.values[i] = sibling.values[i+1]
	}
	if !sibling.leaf {
		for i := 0; i < sibling.count; i++ {
			sibling.children[i] = sibling.children[i+1]
		}
		sibling.children[sibling.count] = nil
	}
	var zeroKey K
	var zeroValue V
	sibling.keys[sibling.count-1] = zeroKey
	sibling.values[sibling.count-1] = zeroValue
	sibling.count--
	child.count++
}

func bTreeMergeChildren[K, V any](parent *bTreeNode[K, V], index int) {
	left, right := parent.children[index], parent.children[index+1]
	left.keys[bTreeMinKeys] = parent.keys[index]
	left.values[bTreeMinKeys] = parent.values[index]
	for i := 0; i < right.count; i++ {
		left.keys[bTreeDegree+i] = right.keys[i]
		left.values[bTreeDegree+i] = right.values[i]
	}
	if !left.leaf {
		for i := 0; i <= right.count; i++ {
			left.children[bTreeDegree+i] = right.children[i]
		}
	}
	left.count += right.count + 1
	for i := index; i < parent.count-1; i++ {
		parent.keys[i] = parent.keys[i+1]
		parent.values[i] = parent.values[i+1]
	}
	for i := index + 1; i < parent.count; i++ {
		parent.children[i] = parent.children[i+1]
	}
	var zeroKey K
	var zeroValue V
	parent.keys[parent.count-1] = zeroKey
	parent.values[parent.count-1] = zeroValue
	parent.children[parent.count] = nil
	parent.count--
}

func bTreeAppendEntries[K, V any](node *bTreeNode[K, V], entries *[]Entry[K, V]) {
	if node == nil {
		return
	}
	for index := 0; index < node.count; index++ {
		if !node.leaf {
			bTreeAppendEntries(node.children[index], entries)
		}
		*entries = append(*entries, Entry[K, V]{Key: node.keys[index], Value: node.values[index]})
	}
	if !node.leaf {
		bTreeAppendEntries(node.children[node.count], entries)
	}
}
