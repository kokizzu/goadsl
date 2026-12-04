package trees

import "github.com/kokizzu/goadsl/algorithms"

type zipNode[K, V any] struct {
	key         K
	value       V
	rank        uint8
	left, right *zipNode[K, V]
}

// ZipTreeMap is a generic ordered map using geometric pseudorandom ranks. Ties are
// broken in favor of smaller keys according to less. Lookup, insertion, and
// deletion take expected O(log n) time and O(n) worst-case time. Stored ranks
// use one byte; their maximum is 64 for the 64-bit random source.
type ZipTreeMap[K, V any] struct {
	root *zipNode[K, V]
	size int
	less algorithms.Less[K]
	rng  uint64
}

// NewZipTreeMap creates an empty ordered map. seed controls the deterministic
// rank stream; choose it independently of keys when input may be adversarial.
func NewZipTreeMap[K, V any](less algorithms.Less[K], seed uint64) *ZipTreeMap[K, V] {
	if less == nil {
		panic("trees: nil zip-tree ordering")
	}
	return &ZipTreeMap[K, V]{less: less, rng: seed}
}

// Len returns the number of distinct keys in the map.
func (tree *ZipTreeMap[K, V]) Len() int { return tree.size }

// Set inserts key/value or replaces the value for an equivalent key. It
// reports true when an existing key was replaced.
func (tree *ZipTreeMap[K, V]) Set(key K, value V) (replaced bool) {
	if tree.less == nil {
		panic("trees: use NewZipTreeMap to set an ordering")
	}
	var inserted bool
	tree.root, _, inserted, _ = zipInsertNode(tree.root, key, value, &tree.rng, tree.less)
	if inserted {
		tree.size++
	}
	return !inserted
}

// Get returns the value for key and whether key is present.
func (tree *ZipTreeMap[K, V]) Get(key K) (V, bool) {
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
func (tree *ZipTreeMap[K, V]) Delete(key K) bool {
	var deleted bool
	tree.root, deleted = zipDeleteNode(tree.root, key, tree.less)
	if deleted {
		tree.size--
	}
	return deleted
}

// InOrder returns all entries in the configured key order.
func (tree *ZipTreeMap[K, V]) InOrder() []Entry[K, V] {
	entries := make([]Entry[K, V], 0, tree.size)
	stack := make([]*zipNode[K, V], 0)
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

func zipNextRank(state *uint64) uint8 {
	value := zipNextRandom(state)
	rank := uint8(0)
	for value&1 == 1 {
		rank++
		value >>= 1
	}
	return rank
}

func zipNextRandom(state *uint64) uint64 {
	*state += 0x9e3779b97f4a7c15
	value := *state
	value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
	value = (value ^ (value >> 27)) * 0x94d049bb133111eb
	return value ^ (value >> 31)
}

func zipAbove[K, V any](candidate, node *zipNode[K, V], less algorithms.Less[K]) bool {
	return candidate.rank > node.rank || candidate.rank == node.rank && less(candidate.key, node.key)
}

// zipInsertNode inserts a distinct-key candidate and bubbles it up only while
// its rank and key outrank the current root. Equal ranks place the smaller key
// above the larger key, matching the zip-tree heap rule.
func zipInsertNode[K, V any](node *zipNode[K, V], key K, value V, rng *uint64, less algorithms.Less[K]) (root, candidate *zipNode[K, V], inserted, bubbled bool) {
	if node == nil {
		candidate := &zipNode[K, V]{key: key, value: value, rank: zipNextRank(rng)}
		return candidate, candidate, true, true
	}
	if less(key, node.key) {
		var insertedNode *zipNode[K, V]
		node.left, insertedNode, inserted, bubbled = zipInsertNode(node.left, key, value, rng, less)
		if !inserted || !bubbled || !zipAbove(insertedNode, node, less) {
			return node, insertedNode, inserted, false
		}
		node.left = insertedNode.right
		insertedNode.right = node
		return insertedNode, insertedNode, true, true
	}
	if less(node.key, key) {
		var insertedNode *zipNode[K, V]
		node.right, insertedNode, inserted, bubbled = zipInsertNode(node.right, key, value, rng, less)
		if !inserted || !bubbled || !zipAbove(insertedNode, node, less) {
			return node, insertedNode, inserted, false
		}
		node.right = insertedNode.left
		insertedNode.left = node
		return insertedNode, insertedNode, true, true
	}
	node.value = value
	return node, nil, false, false
}

func zipDeleteNode[K, V any](node *zipNode[K, V], key K, less algorithms.Less[K]) (*zipNode[K, V], bool) {
	if node == nil {
		return nil, false
	}
	if less(key, node.key) {
		var deleted bool
		node.left, deleted = zipDeleteNode(node.left, key, less)
		return node, deleted
	}
	if less(node.key, key) {
		var deleted bool
		node.right, deleted = zipDeleteNode(node.right, key, less)
		return node, deleted
	}
	return zipMerge(node.left, node.right), true
}

func zipMerge[K, V any](left, right *zipNode[K, V]) *zipNode[K, V] {
	if left == nil {
		return right
	}
	if right == nil {
		return left
	}
	if left.rank >= right.rank {
		left.right = zipMerge(left.right, right)
		return left
	}
	right.left = zipMerge(left, right.left)
	return right
}
