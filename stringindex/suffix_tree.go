package stringindex

const suffixTreeTerminator uint16 = 256

// SuffixTree is an immutable compressed byte-suffix trie. Construction uses
// Ukkonen's online algorithm with a unique sentinel outside the byte alphabet.
type SuffixTree struct {
	text          []byte
	symbols       []uint16
	nodes         []suffixTreeNode
	leafEnd       int
	remainder     int
	activeNode    int
	activeEdge    int
	activeLength  int
	longestStart  int
	longestLength int
}

type suffixTreeNode struct {
	start       int
	end         int
	link        int
	leaf        bool
	children    map[uint16]int
	suffixIndex int
	leafCount   int
	firstSuffix int
	depth       int
}

// NewSuffixTree copies text and builds a suffix tree in O(n) time for the
// fixed byte alphabet, using O(n) nodes and transitions. Empty patterns match
// all n+1 byte boundaries.
func NewSuffixTree(text []byte) *SuffixTree {
	index := &SuffixTree{
		text:          append([]byte(nil), text...),
		symbols:       make([]uint16, 0, len(text)+1),
		longestStart:  -1,
		longestLength: 0,
	}
	for _, symbol := range text {
		index.symbols = append(index.symbols, uint16(symbol))
	}
	index.symbols = append(index.symbols, suffixTreeTerminator)
	index.nodes = append(index.nodes, suffixTreeNode{
		start:       -1,
		end:         -1,
		link:        0,
		children:    make(map[uint16]int),
		suffixIndex: -1,
		firstSuffix: int(^uint(0) >> 1),
	})
	for position := range index.symbols {
		index.extend(position)
	}
	index.finalize()
	return index
}

// Len returns the number of indexed bytes.
func (index *SuffixTree) Len() int {
	if index == nil {
		return 0
	}
	return len(index.text)
}

// Contains reports whether pattern occurs as a contiguous byte substring. The
// empty pattern is contained in every non-nil suffix tree.
func (index *SuffixTree) Contains(pattern []byte) bool {
	return index.matchNode(pattern) >= 0
}

// Count returns the number of occurrences of pattern. An empty pattern occurs
// at each byte boundary, so Count(empty) is Len()+1.
func (index *SuffixTree) Count(pattern []byte) int {
	if index == nil {
		return 0
	}
	if len(pattern) == 0 {
		return len(index.text) + 1
	}
	node := index.matchNode(pattern)
	if node < 0 {
		return 0
	}
	return index.nodes[node].leafCount
}

// Occurrences returns the byte start offsets at which pattern occurs. Their
// order is unspecified. The empty pattern returns every byte boundary.
func (index *SuffixTree) Occurrences(pattern []byte) []int {
	if index == nil {
		return nil
	}
	if len(pattern) == 0 {
		positions := make([]int, len(index.text)+1)
		for position := range positions {
			positions[position] = position
		}
		return positions
	}
	matched := index.matchNode(pattern)
	if matched < 0 {
		return nil
	}
	positions := make([]int, 0, index.nodes[matched].leafCount)
	stack := []int{matched}
	for len(stack) > 0 {
		last := len(stack) - 1
		node := stack[last]
		stack = stack[:last]
		current := index.nodes[node]
		if current.leaf {
			if current.suffixIndex < len(index.text) {
				positions = append(positions, current.suffixIndex)
			}
			continue
		}
		for _, child := range current.children {
			stack = append(stack, child)
		}
	}
	return positions
}

// LongestRepeatedSubstring returns the earliest occurrence of the longest
// non-empty substring that appears at least twice. It reports false when no
// repeated substring exists.
func (index *SuffixTree) LongestRepeatedSubstring() (start, length int, ok bool) {
	if index == nil || index.longestLength == 0 {
		return -1, 0, false
	}
	return index.longestStart, index.longestLength, true
}

func (index *SuffixTree) edgeEnd(node int) int {
	if index.nodes[node].leaf {
		return index.leafEnd
	}
	return index.nodes[node].end
}

func (index *SuffixTree) extend(position int) {
	index.leafEnd = position + 1
	index.remainder++
	lastNew := -1
	symbol := index.symbols[position]
	for index.remainder > 0 {
		if index.activeLength == 0 {
			index.activeEdge = position
		}
		edgeSymbol := index.symbols[index.activeEdge]
		next, exists := index.nodes[index.activeNode].children[edgeSymbol]
		if !exists {
			leaf := index.addNode(position, 0, true)
			index.setChild(index.activeNode, edgeSymbol, leaf)
			if lastNew >= 0 {
				index.nodes[lastNew].link = index.activeNode
				lastNew = -1
			}
		} else {
			edgeLength := index.edgeEnd(next) - index.nodes[next].start
			if index.activeLength >= edgeLength {
				index.activeEdge += edgeLength
				index.activeLength -= edgeLength
				index.activeNode = next
				continue
			}
			if index.symbols[index.nodes[next].start+index.activeLength] == symbol {
				if lastNew >= 0 {
					index.nodes[lastNew].link = index.activeNode
				}
				index.activeLength++
				break
			}

			oldStart := index.nodes[next].start
			split := index.addNode(oldStart, oldStart+index.activeLength, false)
			index.setChild(index.activeNode, edgeSymbol, split)
			leaf := index.addNode(position, 0, true)
			index.setChild(split, symbol, leaf)
			index.nodes[next].start += index.activeLength
			index.setChild(split, index.symbols[index.nodes[next].start], next)
			if lastNew >= 0 {
				index.nodes[lastNew].link = split
			}
			lastNew = split
		}

		index.remainder--
		if index.activeNode == 0 && index.activeLength > 0 {
			index.activeLength--
			index.activeEdge = position - index.remainder + 1
		} else if index.activeNode != 0 {
			index.activeNode = index.nodes[index.activeNode].link
		}
	}
}

func (index *SuffixTree) addNode(start, end int, leaf bool) int {
	node := len(index.nodes)
	entry := suffixTreeNode{
		start:       start,
		end:         end,
		link:        0,
		leaf:        leaf,
		suffixIndex: -1,
		firstSuffix: int(^uint(0) >> 1),
	}
	if !leaf {
		entry.children = make(map[uint16]int)
	}
	index.nodes = append(index.nodes, entry)
	return node
}

func (index *SuffixTree) setChild(node int, symbol uint16, child int) {
	if index.nodes[node].children == nil {
		index.nodes[node].children = make(map[uint16]int)
	}
	index.nodes[node].children[symbol] = child
}

func (index *SuffixTree) finalize() {
	type frame struct {
		node  int
		depth int
	}
	order := make([]int, 0, len(index.nodes))
	stack := []frame{{node: 0, depth: 0}}
	for len(stack) > 0 {
		last := len(stack) - 1
		current := stack[last]
		stack = stack[:last]
		node := current.node
		index.nodes[node].depth = current.depth
		order = append(order, node)
		if index.nodes[node].leaf {
			index.nodes[node].suffixIndex = len(index.symbols) - current.depth
			continue
		}
		for _, child := range index.nodes[node].children {
			depth := current.depth + index.edgeEnd(child) - index.nodes[child].start
			stack = append(stack, frame{node: child, depth: depth})
		}
	}

	for position := len(order) - 1; position >= 0; position-- {
		node := order[position]
		if index.nodes[node].leaf {
			if index.nodes[node].suffixIndex < len(index.text) {
				index.nodes[node].leafCount = 1
				index.nodes[node].firstSuffix = index.nodes[node].suffixIndex
			}
			continue
		}
		for _, child := range index.nodes[node].children {
			index.nodes[node].leafCount += index.nodes[child].leafCount
			if index.nodes[child].firstSuffix < index.nodes[node].firstSuffix {
				index.nodes[node].firstSuffix = index.nodes[child].firstSuffix
			}
		}
		if node > 0 && index.nodes[node].leafCount >= 2 {
			depth := index.nodes[node].depth
			if depth > index.longestLength || depth == index.longestLength && index.nodes[node].firstSuffix < index.longestStart {
				index.longestStart = index.nodes[node].firstSuffix
				index.longestLength = depth
			}
		}
	}
}

func (index *SuffixTree) matchNode(pattern []byte) int {
	if index == nil {
		return -1
	}
	if len(pattern) == 0 {
		return 0
	}
	if len(index.nodes) == 0 {
		return -1
	}
	node := 0
	offset := 0
	for offset < len(pattern) {
		child, exists := index.nodes[node].children[uint16(pattern[offset])]
		if !exists {
			return -1
		}
		end := index.edgeEnd(child)
		position := index.nodes[child].start
		for position < end && offset < len(pattern) {
			if index.symbols[position] != uint16(pattern[offset]) {
				return -1
			}
			position++
			offset++
		}
		if offset == len(pattern) {
			return child
		}
		node = child
	}
	return node
}
