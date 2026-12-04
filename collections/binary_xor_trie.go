package collections

import (
	"errors"
	"math"
)

var errInvalidBinaryXORTrieWidth = errors.New("binary XOR trie width must be between 1 and 64 bits")

type binaryXORNode struct {
	children [2]int
	count    uint64
	nextFree int
}

// BinaryXORTrie stores a multiset of fixed-width unsigned integers. It supports
// duplicate counts, min/max XOR queries, and order statistics in O(bits) time.
type BinaryXORTrie struct {
	nodes    []binaryXORNode
	bits     uint8
	freeHead int
}

// NewBinaryXORTrie creates a trie for values represented by bits in [1,64].
func NewBinaryXORTrie(bits int) (*BinaryXORTrie, error) {
	if bits < 1 || bits > 64 {
		return nil, errInvalidBinaryXORTrieWidth
	}
	return &BinaryXORTrie{
		nodes:    []binaryXORNode{newBinaryXORNode()},
		bits:     uint8(bits),
		freeHead: -1,
	}, nil
}

// Insert adds one copy of value. It returns false for an invalid value,
// uninitialized trie, or multiset-count overflow.
func (trie *BinaryXORTrie) Insert(value uint64) bool {
	if trie == nil || trie.bits == 0 || len(trie.nodes) == 0 || !trie.valid(value) || trie.nodes[0].count == math.MaxUint64 {
		return false
	}
	trie.nodes[0].count++
	node := 0
	for shift := int(trie.bits) - 1; shift >= 0; shift-- {
		branch := int((value >> shift) & 1)
		child := trie.nodes[node].children[branch]
		if child < 0 {
			child = trie.allocateNode()
			trie.nodes[node].children[branch] = child
		}
		node = child
		trie.nodes[node].count++
	}
	return true
}

// Remove deletes one copy of value and prunes empty paths for node reuse.
func (trie *BinaryXORTrie) Remove(value uint64) bool {
	if trie == nil || trie.bits == 0 || len(trie.nodes) == 0 || !trie.valid(value) {
		return false
	}
	var path [65]int
	var branches [64]int
	node := 0
	path[0] = 0
	for depth, shift := 0, int(trie.bits)-1; shift >= 0; depth, shift = depth+1, shift-1 {
		branch := int((value >> shift) & 1)
		child := trie.nodes[node].children[branch]
		if child < 0 {
			return false
		}
		branches[depth] = branch
		path[depth+1] = child
		node = child
	}
	if trie.nodes[node].count == 0 {
		return false
	}
	for depth := 0; depth <= int(trie.bits); depth++ {
		trie.nodes[path[depth]].count--
	}
	for depth := int(trie.bits); depth > 0; depth-- {
		child := path[depth]
		if trie.nodes[child].count != 0 {
			break
		}
		parent := path[depth-1]
		trie.nodes[parent].children[branches[depth-1]] = -1
		trie.releaseNode(child)
	}
	return true
}

// Count returns the number of copies of value in the trie.
func (trie *BinaryXORTrie) Count(value uint64) uint64 {
	if trie == nil || trie.bits == 0 || len(trie.nodes) == 0 || !trie.valid(value) {
		return 0
	}
	node := 0
	for shift := int(trie.bits) - 1; shift >= 0; shift-- {
		node = trie.nodes[node].children[(value>>shift)&1]
		if node < 0 {
			return 0
		}
	}
	return trie.nodes[node].count
}

// MinXOR returns the stored value minimizing value XOR query and that XOR.
func (trie *BinaryXORTrie) MinXOR(query uint64) (value, xor uint64, ok bool) {
	return trie.bestXOR(query, false)
}

// MaxXOR returns the stored value maximizing value XOR query and that XOR.
func (trie *BinaryXORTrie) MaxXOR(query uint64) (value, xor uint64, ok bool) {
	return trie.bestXOR(query, true)
}

func (trie *BinaryXORTrie) bestXOR(query uint64, maximize bool) (value, xor uint64, ok bool) {
	if trie == nil || trie.bits == 0 || len(trie.nodes) == 0 || !trie.valid(query) || trie.nodes[0].count == 0 {
		return 0, 0, false
	}
	node := 0
	for shift := int(trie.bits) - 1; shift >= 0; shift-- {
		queryBit := int((query >> shift) & 1)
		branch := queryBit
		if maximize {
			branch ^= 1
		}
		child := trie.nodes[node].children[branch]
		if child < 0 || trie.nodes[child].count == 0 {
			branch ^= 1
			child = trie.nodes[node].children[branch]
		}
		if child < 0 || trie.nodes[child].count == 0 {
			return 0, 0, false
		}
		if branch == 1 {
			value |= uint64(1) << shift
		}
		node = child
	}
	return value, value ^ query, true
}

// Kth returns the value at the zero-based rank in ascending order, counting
// duplicates as separate values.
func (trie *BinaryXORTrie) Kth(rank uint64) (uint64, bool) {
	if trie == nil || trie.bits == 0 || len(trie.nodes) == 0 || rank >= trie.nodes[0].count {
		return 0, false
	}
	node := 0
	var value uint64
	for shift := int(trie.bits) - 1; shift >= 0; shift-- {
		zero := trie.nodes[node].children[0]
		zeroCount := uint64(0)
		if zero >= 0 {
			zeroCount = trie.nodes[zero].count
		}
		if rank < zeroCount {
			node = zero
		} else {
			rank -= zeroCount
			node = trie.nodes[node].children[1]
			if node < 0 {
				return 0, false
			}
			value |= uint64(1) << shift
		}
	}
	return value, true
}

// Len returns the total multiset size, including duplicates.
func (trie *BinaryXORTrie) Len() uint64 {
	if trie == nil || len(trie.nodes) == 0 {
		return 0
	}
	return trie.nodes[0].count
}

// BitWidth returns the configured integer width.
func (trie *BinaryXORTrie) BitWidth() int {
	if trie == nil {
		return 0
	}
	return int(trie.bits)
}

// Clear removes all values and returns the trie to a single root node.
func (trie *BinaryXORTrie) Clear() {
	if trie == nil || trie.bits == 0 {
		return
	}
	trie.nodes = trie.nodes[:1]
	trie.nodes[0] = newBinaryXORNode()
	trie.freeHead = -1
}

func (trie *BinaryXORTrie) valid(value uint64) bool {
	return trie.bits == 64 || value>>trie.bits == 0
}

func (trie *BinaryXORTrie) allocateNode() int {
	if trie.freeHead >= 0 {
		index := trie.freeHead
		trie.freeHead = trie.nodes[index].nextFree
		trie.nodes[index] = newBinaryXORNode()
		return index
	}
	trie.nodes = append(trie.nodes, newBinaryXORNode())
	return len(trie.nodes) - 1
}

func (trie *BinaryXORTrie) releaseNode(index int) {
	trie.nodes[index] = binaryXORNode{children: [2]int{-1, -1}, nextFree: trie.freeHead}
	trie.freeHead = index
}

func newBinaryXORNode() binaryXORNode {
	return binaryXORNode{children: [2]int{-1, -1}, nextFree: -1}
}
