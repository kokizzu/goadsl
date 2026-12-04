package stringindex

// Eertree is an online index of distinct palindromic byte substrings.
// Append adds one byte and reports whether it introduced a new palindrome.
type Eertree struct {
	text          []byte
	nodes         []eertreeNode
	last          int
	longestStart  int
	longestLength int
}

type eertreeNode struct {
	length            int
	link              int
	firstStart        int
	endingOccurrences int
	next              map[byte]int
}

// Palindrome describes one distinct palindrome discovered by an Eertree.
// Start and Length identify its first occurrence as a half-open byte range.
type Palindrome struct {
	Text        string
	Start       int
	Length      int
	Occurrences int
}

// NewEertree creates an empty online palindromic tree.
func NewEertree() *Eertree {
	tree := &Eertree{}
	tree.initialize()
	return tree
}

func (tree *Eertree) initialize() {
	if len(tree.nodes) != 0 {
		return
	}
	tree.nodes = []eertreeNode{
		{length: -1, link: 0},
		{length: 0, link: 0},
	}
	tree.last = 1
}

func (tree *Eertree) extendable(node, position int, value byte) int {
	for {
		left := position - 1 - tree.nodes[node].length
		if left >= 0 && tree.text[left] == value {
			return node
		}
		node = tree.nodes[node].link
	}
}

// Append adds one byte and returns true if it creates a new distinct
// palindrome. A single append can create at most one new distinct palindrome.
func (tree *Eertree) Append(value byte) bool {
	if tree == nil {
		return false
	}
	tree.initialize()
	tree.text = append(tree.text, value)
	position := len(tree.text) - 1
	parent := tree.extendable(tree.last, position, value)
	if next, ok := tree.nodes[parent].next[value]; ok {
		tree.last = next
		tree.nodes[next].endingOccurrences++
		return false
	}

	length := tree.nodes[parent].length + 2
	link := 1
	if length > 1 {
		suffix := tree.extendable(tree.nodes[parent].link, position, value)
		link = tree.nodes[suffix].next[value]
	}
	node := len(tree.nodes)
	tree.nodes = append(tree.nodes, eertreeNode{
		length:            length,
		link:              link,
		firstStart:        position - length + 1,
		endingOccurrences: 1,
		next:              make(map[byte]int),
	})
	if tree.nodes[parent].next == nil {
		tree.nodes[parent].next = make(map[byte]int)
	}
	tree.nodes[parent].next[value] = node
	tree.last = node
	if length > tree.longestLength || length == tree.longestLength && tree.nodes[node].firstStart < tree.longestStart {
		tree.longestStart = tree.nodes[node].firstStart
		tree.longestLength = length
	}
	return true
}

// DistinctCount returns the number of non-empty distinct palindromic
// substrings seen so far.
func (tree *Eertree) DistinctCount() int {
	if tree == nil || len(tree.nodes) < 2 {
		return 0
	}
	return len(tree.nodes) - 2
}

// LongestSuffix returns the longest palindromic suffix of the current text as
// a byte start offset and length. Empty text returns (0, 0).
func (tree *Eertree) LongestSuffix() (start, length int) {
	if tree == nil || len(tree.nodes) < 2 {
		return 0, 0
	}
	length = tree.nodes[tree.last].length
	if length == 0 {
		return len(tree.text), 0
	}
	return len(tree.text) - length, length
}

// Longest returns the earliest longest palindromic substring seen so far as a
// byte start offset and length. Empty text returns (0, 0).
func (tree *Eertree) Longest() (start, length int) {
	if tree == nil {
		return 0, 0
	}
	return tree.longestStart, tree.longestLength
}

// Palindromes returns distinct palindromes in first-discovery order and their
// total occurrence counts in the accumulated text. Counts are computed in
// O(n) time by propagating suffix-terminal counts along suffix links.
func (tree *Eertree) Palindromes() []Palindrome {
	if tree == nil || len(tree.nodes) < 2 {
		return nil
	}
	occurrences := make([]int, len(tree.nodes))
	for node := 2; node < len(tree.nodes); node++ {
		occurrences[node] = tree.nodes[node].endingOccurrences
	}
	for node := len(tree.nodes) - 1; node >= 2; node-- {
		occurrences[tree.nodes[node].link] += occurrences[node]
	}

	palindromes := make([]Palindrome, 0, len(tree.nodes)-2)
	for node := 2; node < len(tree.nodes); node++ {
		entry := tree.nodes[node]
		end := entry.firstStart + entry.length
		palindromes = append(palindromes, Palindrome{
			Text:        string(tree.text[entry.firstStart:end]),
			Start:       entry.firstStart,
			Length:      entry.length,
			Occurrences: occurrences[node],
		})
	}
	return palindromes
}
