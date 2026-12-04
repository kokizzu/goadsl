package collections

import "errors"

const yFastTrieMaxBits = 64

var ErrYFastTrieUniverse = errors.New("collections: y-fast trie universe width must be between 1 and 64 bits")

type yFastTreapNode struct {
	key      uint64
	priority uint64
	left     int
	right    int
	size     int
}

// YFastTrie stores distinct unsigned integers from a fixed-width universe.
// It indexes a permanent zero sentinel and a 1/log(U)-sample of keys in an
// X-fast trie. Each sample's bucket is a randomized treap containing that
// sample and the keys up to the next sample. Operations take expected
// O(log log U) time with O(n) expected space.
type YFastTrie struct {
	bits       uint8
	mask       uint64
	count      int
	width      int
	reps       *XFastTrie
	buckets    map[uint64]int
	nodes      []yFastTreapNode
	free       []int
	randomSeed uint64
}

// NewYFastTrie creates an empty trie for keys in [0, 2^bits), where bits is
// between 1 and 64. The seed selects reproducible treap priorities.
func NewYFastTrie(bits int, seed uint64) (*YFastTrie, error) {
	if bits < 1 || bits > yFastTrieMaxBits {
		return nil, ErrYFastTrieUniverse
	}
	reps, err := NewXFastTrie(bits)
	if err != nil {
		return nil, err
	}
	reps.Insert(0)
	mask := ^uint64(0)
	if bits < 64 {
		mask = (uint64(1) << bits) - 1
	}
	if seed == 0 {
		seed = 0x9e3779b97f4a7c15
	}
	return &YFastTrie{
		bits:       uint8(bits),
		mask:       mask,
		width:      bits,
		reps:       reps,
		buckets:    map[uint64]int{0: -1},
		randomSeed: seed,
	}, nil
}

// Bits returns the configured key width.
func (trie *YFastTrie) Bits() int {
	if trie == nil {
		return 0
	}
	return int(trie.bits)
}

// Len returns the number of keys stored in the trie.
func (trie *YFastTrie) Len() int {
	if trie == nil {
		return 0
	}
	return trie.count
}

// Contains reports whether key belongs to the configured universe and trie.
func (trie *YFastTrie) Contains(key uint64) bool {
	if trie == nil || trie.reps == nil || key > trie.mask {
		return false
	}
	_, root, ok := trie.bucketFor(key)
	return ok && trie.treapContains(root, key)
}

// Insert adds key once and returns false for an out-of-universe or duplicate key.
func (trie *YFastTrie) Insert(key uint64) bool {
	if trie == nil || trie.reps == nil || key > trie.mask {
		return false
	}
	representative, root, ok := trie.bucketFor(key)
	if !ok {
		return false
	}
	if trie.treapContains(root, key) {
		return false
	}
	if key > 0 && trie.nextRandom()%uint64(trie.width) == 0 {
		leftCount := trie.treapRank(root, key)
		left, right := trie.splitTreapByRank(root, leftCount)
		right = trie.insertTreap(right, trie.allocateNode(key))
		trie.buckets[representative] = left
		trie.reps.Insert(key)
		trie.buckets[key] = right
	} else {
		root = trie.insertTreap(root, trie.allocateNode(key))
		trie.buckets[representative] = root
	}
	trie.count++
	return true
}

// Delete removes key if present.
func (trie *YFastTrie) Delete(key uint64) bool {
	if trie == nil || trie.reps == nil || key > trie.mask || trie.count == 0 {
		return false
	}
	representative, root, ok := trie.bucketFor(key)
	if !ok || !trie.treapContains(root, key) {
		return false
	}
	root, removed := trie.deleteTreap(root, key)
	trie.releaseNode(removed)
	trie.count--
	if key > 0 && key == representative {
		previous, found := trie.reps.Predecessor(key)
		if !found {
			return false
		}
		previousRoot := trie.buckets[previous]
		delete(trie.buckets, key)
		trie.reps.Delete(key)
		trie.buckets[previous] = trie.mergeTreaps(previousRoot, root)
	} else {
		trie.buckets[representative] = root
	}
	return true
}

// Min returns the smallest key in the trie.
func (trie *YFastTrie) Min() (uint64, bool) {
	if trie == nil || trie.count == 0 {
		return 0, false
	}
	representative, ok := trie.reps.Min()
	if !ok {
		return 0, false
	}
	root := trie.buckets[representative]
	if root >= 0 {
		return trie.minimumKey(root), true
	}
	representative, ok = trie.reps.Successor(representative)
	if !ok {
		return 0, false
	}
	return trie.minimumKey(trie.buckets[representative]), true
}

// Max returns the largest key in the trie.
func (trie *YFastTrie) Max() (uint64, bool) {
	if trie == nil || trie.count == 0 {
		return 0, false
	}
	representative, ok := trie.reps.Max()
	if !ok {
		return 0, false
	}
	root := trie.buckets[representative]
	if root < 0 {
		return 0, false
	}
	return trie.maximumKey(root), true
}

// Predecessor returns the greatest key strictly smaller than key.
func (trie *YFastTrie) Predecessor(key uint64) (uint64, bool) {
	if trie == nil || trie.count == 0 {
		return 0, false
	}
	if key > trie.mask {
		return trie.Max()
	}
	representative, root, ok := trie.bucketFor(key)
	if !ok {
		return 0, false
	}
	if candidate, found := trie.treapPredecessor(root, key); found {
		return candidate, true
	}
	previous, found := trie.reps.Predecessor(representative)
	if !found {
		return 0, false
	}
	previousRoot := trie.buckets[previous]
	if previousRoot < 0 {
		return 0, false
	}
	return trie.maximumKey(previousRoot), true
}

// Successor returns the smallest key strictly greater than key.
func (trie *YFastTrie) Successor(key uint64) (uint64, bool) {
	if trie == nil || trie.count == 0 || key > trie.mask {
		return 0, false
	}
	representative, root, ok := trie.bucketFor(key)
	if !ok {
		return 0, false
	}
	if candidate, found := trie.treapSuccessor(root, key); found {
		return candidate, true
	}
	return trie.reps.Successor(representative)
}

func (trie *YFastTrie) bucketFor(key uint64) (uint64, int, bool) {
	if root, ok := trie.buckets[key]; ok {
		return key, root, true
	}
	representative, ok := trie.reps.Predecessor(key)
	if !ok {
		representative, ok = trie.reps.Min()
	}
	if !ok {
		return 0, -1, false
	}
	root, ok := trie.buckets[representative]
	return representative, root, ok
}

func (trie *YFastTrie) treapRank(root int, key uint64) int {
	rank := 0
	for root >= 0 {
		if key <= trie.nodes[root].key {
			root = trie.nodes[root].left
			continue
		}
		rank += 1 + trie.nodeSize(trie.nodes[root].left)
		root = trie.nodes[root].right
	}
	return rank
}

func (trie *YFastTrie) allocateNode(key uint64) int {
	node := yFastTreapNode{key: key, priority: trie.nextPriority(), left: -1, right: -1, size: 1}
	if last := len(trie.free) - 1; last >= 0 {
		index := trie.free[last]
		trie.free = trie.free[:last]
		trie.nodes[index] = node
		return index
	}
	trie.nodes = append(trie.nodes, node)
	return len(trie.nodes) - 1
}

func (trie *YFastTrie) releaseNode(index int) {
	trie.nodes[index] = yFastTreapNode{left: -1, right: -1}
	trie.free = append(trie.free, index)
}

func (trie *YFastTrie) nextPriority() uint64 {
	return trie.nextRandom()
}

func (trie *YFastTrie) nextRandom() uint64 {
	trie.randomSeed += 0x9e3779b97f4a7c15
	value := trie.randomSeed
	value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
	value = (value ^ (value >> 27)) * 0x94d049bb133111eb
	return value ^ (value >> 31)
}

func (trie *YFastTrie) insertTreap(root, inserted int) int {
	if root < 0 {
		return inserted
	}
	if trie.nodes[inserted].key < trie.nodes[root].key {
		trie.nodes[root].left = trie.insertTreap(trie.nodes[root].left, inserted)
		if trie.priorityLess(trie.nodes[root].left, root) {
			root = trie.rotateRight(root)
		}
	} else {
		trie.nodes[root].right = trie.insertTreap(trie.nodes[root].right, inserted)
		if trie.priorityLess(trie.nodes[root].right, root) {
			root = trie.rotateLeft(root)
		}
	}
	trie.updateSize(root)
	return root
}

func (trie *YFastTrie) deleteTreap(root int, key uint64) (int, int) {
	if root < 0 {
		return -1, -1
	}
	if key < trie.nodes[root].key {
		left, removed := trie.deleteTreap(trie.nodes[root].left, key)
		trie.nodes[root].left = left
		trie.updateSize(root)
		return root, removed
	}
	if key > trie.nodes[root].key {
		right, removed := trie.deleteTreap(trie.nodes[root].right, key)
		trie.nodes[root].right = right
		trie.updateSize(root)
		return root, removed
	}
	return trie.mergeTreaps(trie.nodes[root].left, trie.nodes[root].right), root
}

func (trie *YFastTrie) mergeTreaps(left, right int) int {
	if left < 0 {
		return right
	}
	if right < 0 {
		return left
	}
	if trie.priorityLess(left, right) {
		trie.nodes[left].right = trie.mergeTreaps(trie.nodes[left].right, right)
		trie.updateSize(left)
		return left
	}
	trie.nodes[right].left = trie.mergeTreaps(left, trie.nodes[right].left)
	trie.updateSize(right)
	return right
}

func (trie *YFastTrie) splitTreapByRank(root, leftCount int) (int, int) {
	if root < 0 {
		return -1, -1
	}
	leftSize := trie.nodeSize(trie.nodes[root].left)
	if leftCount <= leftSize {
		left, middle := trie.splitTreapByRank(trie.nodes[root].left, leftCount)
		trie.nodes[root].left = middle
		trie.updateSize(root)
		return left, root
	}
	middle, right := trie.splitTreapByRank(trie.nodes[root].right, leftCount-leftSize-1)
	trie.nodes[root].right = middle
	trie.updateSize(root)
	return root, right
}

func (trie *YFastTrie) rotateRight(root int) int {
	left := trie.nodes[root].left
	trie.nodes[root].left = trie.nodes[left].right
	trie.nodes[left].right = root
	trie.updateSize(root)
	trie.updateSize(left)
	return left
}

func (trie *YFastTrie) rotateLeft(root int) int {
	right := trie.nodes[root].right
	trie.nodes[root].right = trie.nodes[right].left
	trie.nodes[right].left = root
	trie.updateSize(root)
	trie.updateSize(right)
	return right
}

func (trie *YFastTrie) priorityLess(left, right int) bool {
	if trie.nodes[left].priority != trie.nodes[right].priority {
		return trie.nodes[left].priority < trie.nodes[right].priority
	}
	return trie.nodes[left].key < trie.nodes[right].key
}

func (trie *YFastTrie) updateSize(index int) {
	trie.nodes[index].size = 1 + trie.nodeSize(trie.nodes[index].left) + trie.nodeSize(trie.nodes[index].right)
}

func (trie *YFastTrie) nodeSize(index int) int {
	if index < 0 {
		return 0
	}
	return trie.nodes[index].size
}

func (trie *YFastTrie) treapContains(root int, key uint64) bool {
	for root >= 0 {
		switch {
		case key < trie.nodes[root].key:
			root = trie.nodes[root].left
		case key > trie.nodes[root].key:
			root = trie.nodes[root].right
		default:
			return true
		}
	}
	return false
}

func (trie *YFastTrie) treapPredecessor(root int, key uint64) (uint64, bool) {
	var candidate uint64
	found := false
	for root >= 0 {
		if trie.nodes[root].key < key {
			candidate, found = trie.nodes[root].key, true
			root = trie.nodes[root].right
		} else {
			root = trie.nodes[root].left
		}
	}
	return candidate, found
}

func (trie *YFastTrie) treapSuccessor(root int, key uint64) (uint64, bool) {
	var candidate uint64
	found := false
	for root >= 0 {
		if trie.nodes[root].key > key {
			candidate, found = trie.nodes[root].key, true
			root = trie.nodes[root].left
		} else {
			root = trie.nodes[root].right
		}
	}
	return candidate, found
}

func (trie *YFastTrie) minimumKey(root int) uint64 {
	for trie.nodes[root].left >= 0 {
		root = trie.nodes[root].left
	}
	return trie.nodes[root].key
}

func (trie *YFastTrie) maximumKey(root int) uint64 {
	for trie.nodes[root].right >= 0 {
		root = trie.nodes[root].right
	}
	return trie.nodes[root].key
}
