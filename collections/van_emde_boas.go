package collections

import (
	"errors"
	"math/bits"
)

const (
	vanEmdeBoasBaseBits = 6
	vanEmdeBoasMaxBits  = 20
)

var ErrVanEmdeBoasUniverse = errors.New("collections: van Emde Boas universe width must be between 1 and 20 bits")

type vanEmdeBoasNode struct {
	bits     uint8
	count    uint64
	min      uint64
	max      uint64
	bitmap   uint64
	summary  *vanEmdeBoasNode
	clusters []*vanEmdeBoasNode
}

// VanEmdeBoasSet stores distinct unsigned integers from a fixed universe
// [0, 2^bits). Min and max take O(1) time; membership, insertion, deletion,
// predecessor, and successor take O(log log U) worst-case time. The classic
// dense cluster directories use O(U) worst-case space. Nodes are allocated on
// demand, and bits is capped at 20 to keep that tradeoff explicit and bounded.
type VanEmdeBoasSet struct {
	bits uint8
	mask uint64
	root *vanEmdeBoasNode
}

// NewVanEmdeBoasSet creates an empty set over [0, 2^bits), for bits in [1,20].
func NewVanEmdeBoasSet(bits int) (*VanEmdeBoasSet, error) {
	if bits < 1 || bits > vanEmdeBoasMaxBits {
		return nil, ErrVanEmdeBoasUniverse
	}
	return &VanEmdeBoasSet{
		bits: uint8(bits),
		mask: (uint64(1) << bits) - 1,
		root: newVanEmdeBoasNode(uint8(bits)),
	}, nil
}

func newVanEmdeBoasNode(width uint8) *vanEmdeBoasNode {
	node := &vanEmdeBoasNode{bits: width}
	if width <= vanEmdeBoasBaseBits {
		return node
	}
	lowBits := width / 2
	highBits := width - lowBits
	node.clusters = make([]*vanEmdeBoasNode, 1<<highBits)
	node.summary = newVanEmdeBoasNode(highBits)
	return node
}

// Bits returns the configured key width.
func (set *VanEmdeBoasSet) Bits() int {
	if set == nil {
		return 0
	}
	return int(set.bits)
}

// Len returns the number of distinct keys in the set.
func (set *VanEmdeBoasSet) Len() uint64 {
	if set == nil || set.root == nil {
		return 0
	}
	return set.root.count
}

// Contains reports whether key is in the configured universe and set.
func (set *VanEmdeBoasSet) Contains(key uint64) bool {
	return set != nil && set.root != nil && key <= set.mask && containsVanEmdeBoas(set.root, key)
}

// Insert adds key once. It returns false for an out-of-universe key or a key
// that is already present.
func (set *VanEmdeBoasSet) Insert(key uint64) bool {
	if set == nil || set.root == nil || key > set.mask || containsVanEmdeBoas(set.root, key) {
		return false
	}
	insertVanEmdeBoas(set.root, key)
	return true
}

// Delete removes key if present.
func (set *VanEmdeBoasSet) Delete(key uint64) bool {
	if set == nil || set.root == nil || key > set.mask || !containsVanEmdeBoas(set.root, key) {
		return false
	}
	deleteVanEmdeBoas(set.root, key)
	return true
}

// Min returns the smallest key.
func (set *VanEmdeBoasSet) Min() (uint64, bool) {
	if set == nil || set.root == nil || set.root.count == 0 {
		return 0, false
	}
	return set.root.min, true
}

// Max returns the largest key.
func (set *VanEmdeBoasSet) Max() (uint64, bool) {
	if set == nil || set.root == nil || set.root.count == 0 {
		return 0, false
	}
	return set.root.max, true
}

// Predecessor returns the greatest key strictly smaller than key. Queries
// above the configured universe return the set maximum when the set is not empty.
func (set *VanEmdeBoasSet) Predecessor(key uint64) (uint64, bool) {
	if set == nil || set.root == nil || set.root.count == 0 {
		return 0, false
	}
	if key > set.mask {
		return set.root.max, true
	}
	return predecessorVanEmdeBoas(set.root, key)
}

// Successor returns the smallest key strictly greater than key.
func (set *VanEmdeBoasSet) Successor(key uint64) (uint64, bool) {
	if set == nil || set.root == nil || set.root.count == 0 || key > set.mask {
		return 0, false
	}
	return successorVanEmdeBoas(set.root, key)
}

func containsVanEmdeBoas(node *vanEmdeBoasNode, key uint64) bool {
	if node.count == 0 {
		return false
	}
	if node.bits <= vanEmdeBoasBaseBits {
		return node.bitmap&(uint64(1)<<key) != 0
	}
	if key == node.min || key == node.max {
		return true
	}
	lowBits := node.bits / 2
	high := key >> lowBits
	child := node.clusters[high]
	if child == nil {
		return false
	}
	lowMask := (uint64(1) << lowBits) - 1
	return containsVanEmdeBoas(child, key&lowMask)
}

func insertVanEmdeBoas(node *vanEmdeBoasNode, key uint64) {
	if node.bits <= vanEmdeBoasBaseBits {
		node.bitmap |= uint64(1) << key
		node.count++
		if node.count == 1 || key < node.min {
			node.min = key
		}
		if node.count == 1 || key > node.max {
			node.max = key
		}
		return
	}
	if node.count == 0 {
		node.min, node.max, node.count = key, key, 1
		return
	}

	original := key
	if key < node.min {
		key, node.min = node.min, key
	}
	lowBits := node.bits / 2
	high := key >> lowBits
	lowMask := (uint64(1) << lowBits) - 1
	child := node.clusters[high]
	if child == nil {
		child = newVanEmdeBoasNode(lowBits)
		node.clusters[high] = child
	}
	if child.count == 0 {
		insertVanEmdeBoas(node.summary, high)
	}
	insertVanEmdeBoas(child, key&lowMask)
	node.count++
	if original > node.max {
		node.max = original
	}
}

func deleteVanEmdeBoas(node *vanEmdeBoasNode, key uint64) {
	if node.bits <= vanEmdeBoasBaseBits {
		node.bitmap ^= uint64(1) << key
		node.count--
		if node.count == 0 {
			node.min, node.max = 0, 0
			return
		}
		node.min = uint64(bits.TrailingZeros64(node.bitmap))
		node.max = uint64(63 - bits.LeadingZeros64(node.bitmap))
		return
	}
	if node.count == 1 {
		node.count = 0
		node.min, node.max = 0, 0
		return
	}

	oldMax := node.max
	lowBits := node.bits / 2
	lowMask := (uint64(1) << lowBits) - 1
	var high, low uint64
	if key == node.min {
		high = node.summary.min
		child := node.clusters[high]
		low = child.min
		node.min = high<<lowBits | low
	} else {
		high = key >> lowBits
		low = key & lowMask
	}
	child := node.clusters[high]
	deleteVanEmdeBoas(child, low)
	node.count--
	if child.count == 0 {
		deleteVanEmdeBoas(node.summary, high)
	}
	if key == oldMax {
		if node.summary.count == 0 {
			node.max = node.min
		} else {
			high = node.summary.max
			node.max = high<<lowBits | node.clusters[high].max
		}
	}
}

func predecessorVanEmdeBoas(node *vanEmdeBoasNode, key uint64) (uint64, bool) {
	if node.count == 0 || key <= node.min {
		return 0, false
	}
	if key > node.max {
		return node.max, true
	}
	if node.bits <= vanEmdeBoasBaseBits {
		candidates := node.bitmap & ((uint64(1) << key) - 1)
		if candidates == 0 {
			return 0, false
		}
		return uint64(bits.Len64(candidates) - 1), true
	}

	lowBits := node.bits / 2
	lowMask := (uint64(1) << lowBits) - 1
	high := key >> lowBits
	low := key & lowMask
	child := node.clusters[high]
	if child != nil && child.count > 0 && low > child.min {
		if value, ok := predecessorVanEmdeBoas(child, low); ok {
			return high<<lowBits | value, true
		}
	}
	previousHigh, ok := predecessorVanEmdeBoas(node.summary, high)
	if !ok {
		return node.min, true
	}
	return previousHigh<<lowBits | node.clusters[previousHigh].max, true
}

func successorVanEmdeBoas(node *vanEmdeBoasNode, key uint64) (uint64, bool) {
	if node.count == 0 || key >= node.max {
		return 0, false
	}
	if key < node.min {
		return node.min, true
	}
	if node.bits <= vanEmdeBoasBaseBits {
		candidates := node.bitmap & (^uint64(0) << (key + 1))
		if candidates == 0 {
			return 0, false
		}
		return uint64(bits.TrailingZeros64(candidates)), true
	}

	lowBits := node.bits / 2
	lowMask := (uint64(1) << lowBits) - 1
	high := key >> lowBits
	low := key & lowMask
	child := node.clusters[high]
	if child != nil && child.count > 0 && low < child.max {
		if value, ok := successorVanEmdeBoas(child, low); ok {
			return high<<lowBits | value, true
		}
	}
	nextHigh, ok := successorVanEmdeBoas(node.summary, high)
	if !ok {
		return node.max, true
	}
	return nextHigh<<lowBits | node.clusters[nextHigh].min, true
}
