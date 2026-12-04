package collections

import "errors"

const xFastTrieMaxBits = 64

var ErrXFastTrieUniverse = errors.New("collections: x-fast trie universe width must be between 1 and 64 bits")

type xFastNode struct {
	children [2]int
	parent   int
	depth    uint8
	prefix   uint64
	minLeaf  int
	maxLeaf  int
	previous int
	next     int
	key      uint64
}

// XFastTrie stores distinct unsigned integers from a fixed-width universe.
// Membership is expected O(1), predecessor and successor are expected
// O(log log U), and updates take expected O(log U) time. Prefix hash tables
// give the classic O(n log U) worst-case space bound.
type XFastTrie struct {
	bits   uint8
	mask   uint64
	count  int
	root   int
	nodes  []xFastNode
	free   []int
	levels []map[uint64]int
}

// NewXFastTrie creates an empty trie for keys in [0, 2^bits), where bits is
// between 1 and 64.
func NewXFastTrie(bits int) (*XFastTrie, error) {
	if bits < 1 || bits > xFastTrieMaxBits {
		return nil, ErrXFastTrieUniverse
	}
	mask := ^uint64(0)
	if bits < 64 {
		mask = (uint64(1) << bits) - 1
	}
	trie := &XFastTrie{
		bits:   uint8(bits),
		mask:   mask,
		root:   0,
		nodes:  []xFastNode{newXFastNode(0, 0, -1)},
		levels: make([]map[uint64]int, bits+1),
	}
	for depth := range trie.levels {
		trie.levels[depth] = make(map[uint64]int)
	}
	trie.levels[0][0] = trie.root
	return trie, nil
}

func newXFastNode(depth uint8, prefix uint64, parent int) xFastNode {
	return xFastNode{
		children: [2]int{-1, -1},
		parent:   parent,
		depth:    depth,
		prefix:   prefix,
		minLeaf:  -1,
		maxLeaf:  -1,
		previous: -1,
		next:     -1,
	}
}

// Bits returns the configured key width.
func (trie *XFastTrie) Bits() int {
	if trie == nil {
		return 0
	}
	return int(trie.bits)
}

// Len returns the number of keys stored in the trie.
func (trie *XFastTrie) Len() int {
	if trie == nil {
		return 0
	}
	return trie.count
}

// Contains reports whether key belongs to the configured universe and trie.
func (trie *XFastTrie) Contains(key uint64) bool {
	return trie != nil && len(trie.levels) > 0 && key <= trie.mask && trie.findPrefix(int(trie.bits), key) >= 0
}

// Insert adds key once and returns false for an out-of-universe or duplicate key.
func (trie *XFastTrie) Insert(key uint64) bool {
	if trie == nil || len(trie.levels) == 0 || key > trie.mask {
		return false
	}
	successor := -1
	if trie.count > 0 {
		var ok bool
		successor, ok = trie.lowerBound(key)
		if ok && trie.nodes[successor].key == key {
			return false
		}
	}

	predecessor := trie.nodes[trie.root].maxLeaf
	if successor >= 0 {
		predecessor = trie.nodes[successor].previous
	}

	var path [xFastTrieMaxBits + 1]int
	path[0] = trie.root
	parent := trie.root
	for depth := 1; depth <= int(trie.bits); depth++ {
		prefix := trie.prefix(key, depth)
		node := trie.findPrefix(depth, prefix)
		if node < 0 {
			node = trie.allocateNode(uint8(depth), prefix, parent)
			branch := trie.branch(key, depth)
			trie.nodes[parent].children[branch] = node
			trie.levels[depth][prefix] = node
		}
		path[depth] = node
		parent = node
	}

	leaf := path[trie.bits]
	trie.nodes[leaf].key = key
	trie.nodes[leaf].minLeaf = leaf
	trie.nodes[leaf].maxLeaf = leaf
	trie.nodes[leaf].previous = predecessor
	trie.nodes[leaf].next = successor
	if predecessor >= 0 {
		trie.nodes[predecessor].next = leaf
	} else {
		trie.nodes[trie.root].minLeaf = leaf
	}
	if successor >= 0 {
		trie.nodes[successor].previous = leaf
	} else {
		trie.nodes[trie.root].maxLeaf = leaf
	}
	for depth := int(trie.bits) - 1; depth >= 0; depth-- {
		trie.recalculate(path[depth])
	}
	trie.count++
	return true
}

// Delete removes key if present.
func (trie *XFastTrie) Delete(key uint64) bool {
	if trie == nil || len(trie.levels) == 0 || key > trie.mask {
		return false
	}
	leaf := trie.findPrefix(int(trie.bits), key)
	if leaf < 0 {
		return false
	}
	previous, next := trie.nodes[leaf].previous, trie.nodes[leaf].next
	if previous >= 0 {
		trie.nodes[previous].next = next
	} else {
		trie.nodes[trie.root].minLeaf = next
	}
	if next >= 0 {
		trie.nodes[next].previous = previous
	} else {
		trie.nodes[trie.root].maxLeaf = previous
	}

	var path [xFastTrieMaxBits + 1]int
	path[trie.bits] = leaf
	for depth := int(trie.bits); depth > 0; depth-- {
		path[depth-1] = trie.nodes[path[depth]].parent
	}
	trie.count--
	delete(trie.levels[trie.bits], key)
	parent := path[trie.bits-1]
	trie.nodes[parent].children[trie.branch(key, int(trie.bits))] = -1
	trie.releaseNode(leaf)

	for depth := int(trie.bits) - 1; depth > 0; depth-- {
		node := path[depth]
		if trie.nodes[node].children[0] < 0 && trie.nodes[node].children[1] < 0 {
			parent = path[depth-1]
			delete(trie.levels[depth], trie.nodes[node].prefix)
			trie.nodes[parent].children[trie.branch(key, depth)] = -1
			trie.releaseNode(node)
		} else {
			trie.recalculate(node)
		}
	}
	trie.recalculate(trie.root)
	return true
}

// Min returns the smallest key in the trie.
func (trie *XFastTrie) Min() (uint64, bool) {
	if trie == nil || trie.count == 0 {
		return 0, false
	}
	return trie.nodes[trie.nodes[trie.root].minLeaf].key, true
}

// Max returns the largest key in the trie.
func (trie *XFastTrie) Max() (uint64, bool) {
	if trie == nil || trie.count == 0 {
		return 0, false
	}
	return trie.nodes[trie.nodes[trie.root].maxLeaf].key, true
}

// Predecessor returns the greatest key strictly smaller than key.
func (trie *XFastTrie) Predecessor(key uint64) (uint64, bool) {
	if trie == nil || trie.count == 0 {
		return 0, false
	}
	if key > trie.mask {
		return trie.nodes[trie.nodes[trie.root].maxLeaf].key, true
	}
	leaf, ok := trie.lowerBound(key)
	if !ok {
		leaf = trie.nodes[trie.root].maxLeaf
	} else {
		leaf = trie.nodes[leaf].previous
	}
	if leaf < 0 {
		return 0, false
	}
	return trie.nodes[leaf].key, true
}

// Successor returns the smallest key strictly greater than key.
func (trie *XFastTrie) Successor(key uint64) (uint64, bool) {
	if trie == nil || trie.count == 0 || key > trie.mask {
		return 0, false
	}
	leaf, ok := trie.lowerBound(key)
	if !ok {
		return 0, false
	}
	if trie.nodes[leaf].key == key {
		leaf = trie.nodes[leaf].next
	}
	if leaf < 0 {
		return 0, false
	}
	return trie.nodes[leaf].key, true
}

func (trie *XFastTrie) lowerBound(key uint64) (int, bool) {
	if trie.count == 0 {
		return -1, false
	}
	low, high := 0, int(trie.bits)
	for low < high {
		middle := low + (high-low+1)/2
		if trie.findPrefix(middle, trie.prefix(key, middle)) >= 0 {
			low = middle
		} else {
			high = middle - 1
		}
	}
	node := trie.findPrefix(low, trie.prefix(key, low))
	if low == int(trie.bits) {
		return node, node >= 0
	}
	if trie.branch(key, low+1) == 0 {
		leaf := trie.nodes[node].minLeaf
		return leaf, leaf >= 0
	}
	leaf := trie.nodes[node].maxLeaf
	if leaf < 0 {
		return -1, false
	}
	leaf = trie.nodes[leaf].next
	return leaf, leaf >= 0
}

func (trie *XFastTrie) prefix(key uint64, depth int) uint64 {
	if depth == 0 {
		return 0
	}
	return key >> (int(trie.bits) - depth)
}

func (trie *XFastTrie) branch(key uint64, depth int) int {
	return int((key >> (int(trie.bits) - depth)) & 1)
}

func (trie *XFastTrie) findPrefix(depth int, prefix uint64) int {
	if node, ok := trie.levels[depth][prefix]; ok {
		return node
	}
	return -1
}

func (trie *XFastTrie) allocateNode(depth uint8, prefix uint64, parent int) int {
	if last := len(trie.free) - 1; last >= 0 {
		index := trie.free[last]
		trie.free = trie.free[:last]
		trie.nodes[index] = newXFastNode(depth, prefix, parent)
		return index
	}
	trie.nodes = append(trie.nodes, newXFastNode(depth, prefix, parent))
	return len(trie.nodes) - 1
}

func (trie *XFastTrie) releaseNode(index int) {
	trie.nodes[index] = newXFastNode(0, 0, -1)
	trie.free = append(trie.free, index)
}

func (trie *XFastTrie) recalculate(index int) {
	node := &trie.nodes[index]
	minimum, maximum := -1, -1
	for _, child := range node.children {
		if child < 0 {
			continue
		}
		childMin, childMax := trie.nodes[child].minLeaf, trie.nodes[child].maxLeaf
		if childMin >= 0 && (minimum < 0 || trie.nodes[childMin].key < trie.nodes[minimum].key) {
			minimum = childMin
		}
		if childMax >= 0 && (maximum < 0 || trie.nodes[childMax].key > trie.nodes[maximum].key) {
			maximum = childMax
		}
	}
	node.minLeaf, node.maxLeaf = minimum, maximum
}
