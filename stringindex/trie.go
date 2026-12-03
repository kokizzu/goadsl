// Package stringindex contains byte-oriented string maps and prefix indexes.
package stringindex

import (
	"sort"
)

type trieNode[V any] struct {
	children map[byte]*trieNode[V]
	value    V
	hasValue bool
}

type Entry[V any] struct {
	Key   string
	Value V
}

// Trie is a byte-wise prefix tree. Keys are UTF-8 byte strings and values are
// stored only at terminal nodes; the zero value is ready for use.
type Trie[V any] struct {
	root trieNode[V]
	size int
}

func (t *Trie[V]) Len() int { return t.size }

func (t *Trie[V]) Set(key string, value V) (replaced bool) {
	node := &t.root
	for i := 0; i < len(key); i++ {
		if node.children == nil {
			node.children = make(map[byte]*trieNode[V])
		}
		child := node.children[key[i]]
		if child == nil {
			child = &trieNode[V]{}
			node.children[key[i]] = child
		}
		node = child
	}
	if node.hasValue {
		node.value = value
		return true
	}
	node.value = value
	node.hasValue = true
	t.size++
	return false
}

func (t *Trie[V]) Get(key string) (V, bool) {
	node := &t.root
	for i := 0; i < len(key); i++ {
		node = node.children[key[i]]
		if node == nil {
			var zero V
			return zero, false
		}
	}
	if !node.hasValue {
		var zero V
		return zero, false
	}
	return node.value, true
}

func (t *Trie[V]) Delete(key string) bool {
	if !deleteTrie(&t.root, key, 0) {
		return false
	}
	t.size--
	return true
}

func deleteTrie[V any](node *trieNode[V], key string, offset int) bool {
	if offset == len(key) {
		if !node.hasValue {
			return false
		}
		var zero V
		node.value = zero
		node.hasValue = false
		return true
	}
	child := node.children[key[offset]]
	if child == nil || !deleteTrie(child, key, offset+1) {
		return false
	}
	if !child.hasValue && len(child.children) == 0 {
		delete(node.children, key[offset])
	}
	return true
}

// Prefix returns all entries beginning with prefix in byte-lexicographic order.
func (t *Trie[V]) Prefix(prefix string) []Entry[V] {
	node := &t.root
	for i := 0; i < len(prefix); i++ {
		node = node.children[prefix[i]]
		if node == nil {
			return nil
		}
	}
	entries := make([]Entry[V], 0)
	path := []byte(prefix)
	collectTrie(node, path, &entries)
	return entries
}

func collectTrie[V any](node *trieNode[V], path []byte, entries *[]Entry[V]) {
	if node.hasValue {
		*entries = append(*entries, Entry[V]{Key: string(path), Value: node.value})
	}
	if len(node.children) == 0 {
		return
	}
	keys := make([]int, 0, len(node.children))
	for key := range node.children {
		keys = append(keys, int(key))
	}
	sort.Ints(keys)
	for _, key := range keys {
		collectTrie(node.children[byte(key)], append(path, byte(key)), entries)
	}
}

// PrefixCount counts entries under prefix without allocating result entries.
func (t *Trie[V]) PrefixCount(prefix string) int {
	node := &t.root
	for i := 0; i < len(prefix); i++ {
		node = node.children[prefix[i]]
		if node == nil {
			return 0
		}
	}
	return countTrie(node)
}

func countTrie[V any](node *trieNode[V]) int {
	count := 0
	if node.hasValue {
		count++
	}
	for _, child := range node.children {
		count += countTrie(child)
	}
	return count
}
