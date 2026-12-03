package stringindex

import "sort"

type radixNode[V any] struct {
	label    string
	children []*radixNode[V]
	value    V
	hasValue bool
}

// RadixTree is a path-compressed byte trie. Child edges have distinct first
// bytes and are kept in byte-lexicographic order.
type RadixTree[V any] struct {
	root radixNode[V]
	size int
}

func (t *RadixTree[V]) Len() int { return t.size }

// Set inserts or replaces a key and reports whether an existing value changed.
func (t *RadixTree[V]) Set(key string, value V) (replaced bool) {
	if key == "" {
		if t.root.hasValue {
			t.root.value = value
			return true
		}
		t.root.value, t.root.hasValue = value, true
		t.size++
		return false
	}
	node, remaining := &t.root, key
	for {
		index := radixChildIndex(node.children, remaining[0])
		if index == len(node.children) || node.children[index].label[0] != remaining[0] {
			child := &radixNode[V]{label: remaining, value: value, hasValue: true}
		node.children = insertRadixChild(node.children, index, child)
			t.size++
			return false
		}
		child := node.children[index]
		shared := commonPrefix(child.label, remaining)
		if shared < len(child.label) {
			middle := &radixNode[V]{label: child.label[:shared], children: []*radixNode[V]{child}}
			child.label = child.label[shared:]
			node.children[index] = middle
			remaining = remaining[shared:]
			if remaining == "" {
				middle.value, middle.hasValue = value, true
			} else {
				leaf := &radixNode[V]{label: remaining, value: value, hasValue: true}
				middle.children = insertRadixChild(middle.children, radixChildIndex(middle.children, remaining[0]), leaf)
			}
			t.size++
			return false
		}
		remaining = remaining[shared:]
		node = child
		if remaining == "" {
			if node.hasValue {
				node.value = value
				return true
			}
			node.value, node.hasValue = value, true
			t.size++
			return false
		}
	}
}

func (t *RadixTree[V]) Get(key string) (V, bool) {
	node, ok := t.find(key)
	if !ok || !node.hasValue {
		var zero V
		return zero, false
	}
	return node.value, true
}

func (t *RadixTree[V]) find(key string) (*radixNode[V], bool) {
	node, remaining := &t.root, key
	for remaining != "" {
		index := radixChildIndex(node.children, remaining[0])
		if index == len(node.children) || node.children[index].label[0] != remaining[0] {
			return nil, false
		}
		child := node.children[index]
		if len(remaining) < len(child.label) || remaining[:len(child.label)] != child.label {
			return nil, false
		}
		remaining = remaining[len(child.label):]
		node = child
	}
	return node, true
}

func (t *RadixTree[V]) Delete(key string) bool {
	if !deleteRadix(&t.root, key, 0) {
		return false
	}
	t.size--
	return true
}

func deleteRadix[V any](node *radixNode[V], key string, offset int) bool {
	if offset == len(key) {
		if !node.hasValue {
			return false
		}
		var zero V
		node.value = zero
		node.hasValue = false
		return true
	}
	index := radixChildIndex(node.children, key[offset])
	if index == len(node.children) || node.children[index].label[0] != key[offset] {
		return false
	}
	child := node.children[index]
	if len(key)-offset < len(child.label) || key[offset:offset+len(child.label)] != child.label {
		return false
	}
	if !deleteRadix(child, key, offset+len(child.label)) {
		return false
	}
	if !child.hasValue && len(child.children) == 0 {
		node.children = append(node.children[:index], node.children[index+1:]...)
		return true
	}
	for !child.hasValue && len(child.children) == 1 {
		only := child.children[0]
		child.label += only.label
		child.value, child.hasValue = only.value, only.hasValue
		child.children = only.children
	}
	return true
}

func (t *RadixTree[V]) Prefix(prefix string) []Entry[V] {
	node, path, ok := t.prefixNode(prefix)
	if !ok {
		return nil
	}
	entries := make([]Entry[V], 0)
	collectRadix(node, path, &entries)
	return entries
}

func (t *RadixTree[V]) PrefixCount(prefix string) int {
	node, _, ok := t.prefixNode(prefix)
	if !ok {
		return 0
	}
	return countRadix(node)
}

func (t *RadixTree[V]) prefixNode(prefix string) (*radixNode[V], string, bool) {
	node, remaining, path := &t.root, prefix, ""
	for remaining != "" {
		index := radixChildIndex(node.children, remaining[0])
		if index == len(node.children) || node.children[index].label[0] != remaining[0] {
			return nil, "", false
		}
		child := node.children[index]
		shared := commonPrefix(child.label, remaining)
		if shared == len(remaining) {
			return child, path + child.label, true
		}
		if shared < len(child.label) {
			return nil, "", false
		}
		path += child.label
		remaining = remaining[shared:]
		node = child
	}
	return node, path, true
}

func collectRadix[V any](node *radixNode[V], path string, entries *[]Entry[V]) {
	if node.hasValue {
		*entries = append(*entries, Entry[V]{Key: path, Value: node.value})
	}
	for _, child := range node.children {
		collectRadix(child, path+child.label, entries)
	}
}

func countRadix[V any](node *radixNode[V]) int {
	count := 0
	if node.hasValue {
		count++
	}
	for _, child := range node.children {
		count += countRadix(child)
	}
	return count
}

func radixChildIndex[V any](children []*radixNode[V], first byte) int {
	return sort.Search(len(children), func(i int) bool { return children[i].label[0] >= first })
}

func insertRadixChild[V any](children []*radixNode[V], index int, child *radixNode[V]) []*radixNode[V] {
	children = append(children, nil)
	copy(children[index+1:], children[index:])
	children[index] = child
	return children
}

func commonPrefix(a, b string) int {
	limit := len(a)
	if len(b) < limit {
		limit = len(b)
	}
	i := 0
	for i < limit && a[i] == b[i] {
		i++
	}
	return i
}
