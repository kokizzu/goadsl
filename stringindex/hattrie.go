package stringindex

import (
	"errors"
	"slices"
	"sort"
	"strings"
)

const hatBucketSlots = 64

var ErrHATBucketLimit = errors.New("stringindex: HAT bucket limit must be between 1 and 32")

type hatSlot[V any] struct {
	hash   uint64
	suffix string
	value  V
	state  uint8
}

type hatBucket[V any] struct {
	slots []hatSlot[V]
	count int
}

type hatNode[V any] struct {
	bucket   *hatBucket[V]
	children map[byte]*hatNode[V]
	value    V
	hasValue bool
}

// HATTrie combines a byte trie with cache-conscious open-addressed buckets.
// Buckets burst into trie children when they reach bucketLimit entries. Keys
// are byte strings; bucketLimit must be between 1 and 32.
type HATTrie[V any] struct {
	root        *hatNode[V]
	size        int
	bucketLimit int
}

// NewHATTrie creates an empty HAT-trie with the requested bucket burst limit.
func NewHATTrie[V any](bucketLimit int) (*HATTrie[V], error) {
	if bucketLimit < 1 || bucketLimit > hatBucketSlots/2 {
		return nil, ErrHATBucketLimit
	}
	return &HATTrie[V]{
		root:        newHATNode[V](),
		bucketLimit: bucketLimit,
	}, nil
}

func newHATNode[V any]() *hatNode[V] {
	return &hatNode[V]{bucket: &hatBucket[V]{slots: make([]hatSlot[V], hatBucketSlots)}}
}

// Len returns the number of stored keys.
func (tree *HATTrie[V]) Len() int { return tree.size }

// Set inserts key/value or replaces the current value and reports replacement.
func (tree *HATTrie[V]) Set(key string, value V) (replaced bool) {
	node, remaining := tree.root, key
	for {
		if node.bucket != nil {
			index, found := node.bucket.find(remaining)
			if found {
				node.bucket.slots[index].value = value
				return true
			}
			if node.bucket.count < tree.bucketLimit {
				node.bucket.insertAt(index, remaining, value)
				tree.size++
				return false
			}
			tree.burst(node)
			continue
		}
		if remaining == "" {
			if node.hasValue {
				node.value = value
				return true
			}
			node.value, node.hasValue = value, true
			tree.size++
			return false
		}
		first := remaining[0]
		child := node.children[first]
		if child == nil {
			child = newHATNode[V]()
			if node.children == nil {
				node.children = make(map[byte]*hatNode[V])
			}
			node.children[first] = child
		}
		node, remaining = child, remaining[1:]
	}
}

// Get returns the value associated with key.
func (tree *HATTrie[V]) Get(key string) (V, bool) {
	node, remaining := tree.root, key
	for node != nil {
		if node.bucket != nil {
			index, found := node.bucket.find(remaining)
			if found {
				return node.bucket.slots[index].value, true
			}
			var zero V
			return zero, false
		}
		if remaining == "" {
			if node.hasValue {
				return node.value, true
			}
			var zero V
			return zero, false
		}
		node = node.children[remaining[0]]
		remaining = remaining[1:]
	}
	var zero V
	return zero, false
}

// Delete removes key if present. Buckets are not contracted after deletion.
func (tree *HATTrie[V]) Delete(key string) bool {
	if deleteHAT(tree.root, key) {
		tree.size--
		return true
	}
	return false
}

// Prefix returns matching entries in byte-lexicographic order.
func (tree *HATTrie[V]) Prefix(prefix string) []Entry[V] {
	entries := make([]Entry[V], 0)
	node, remaining, path := tree.root, prefix, ""
	for node != nil && node.bucket == nil && remaining != "" {
		first := remaining[0]
		node = node.children[first]
		if node == nil {
			return nil
		}
		path += string([]byte{first})
		remaining = remaining[1:]
	}
	if node == nil {
		return nil
	}
	collectHATPrefix(node, path, remaining, &entries)
	slices.SortFunc(entries, func(left, right Entry[V]) int { return strings.Compare(left.Key, right.Key) })
	return entries
}

// PrefixCount counts keys beginning with prefix without constructing entries.
func (tree *HATTrie[V]) PrefixCount(prefix string) int {
	node, remaining := tree.root, prefix
	for node != nil && node.bucket == nil && remaining != "" {
		node = node.children[remaining[0]]
		remaining = remaining[1:]
	}
	if node == nil {
		return 0
	}
	return countHATPrefix(node, remaining)
}

func (bucket *hatBucket[V]) find(suffix string) (slot int, found bool) {
	hash := hatHash(suffix)
	index := int(hash & (hatBucketSlots - 1))
	firstDeleted := -1
	for probes := 0; probes < hatBucketSlots; probes++ {
		entry := &bucket.slots[index]
		switch entry.state {
		case 0:
			if firstDeleted >= 0 {
				return firstDeleted, false
			}
			return index, false
		case 1:
			if entry.hash == hash && entry.suffix == suffix {
				return index, true
			}
		case 2:
			if firstDeleted < 0 {
				firstDeleted = index
			}
		}
		index = (index + 1) & (hatBucketSlots - 1)
	}
	return firstDeleted, false
}

func (bucket *hatBucket[V]) insertAt(index int, suffix string, value V) {
	if index < 0 {
		panic("stringindex: full HAT bucket")
	}
	bucket.slots[index] = hatSlot[V]{hash: hatHash(suffix), suffix: suffix, value: value, state: 1}
	bucket.count++
}

func (bucket *hatBucket[V]) delete(suffix string) bool {
	index, found := bucket.find(suffix)
	if !found {
		return false
	}
	var zero V
	bucket.slots[index] = hatSlot[V]{state: 2, value: zero}
	bucket.count--
	return true
}

func (tree *HATTrie[V]) burst(node *hatNode[V]) {
	oldBucket := node.bucket
	node.bucket = nil
	for _, slot := range oldBucket.slots {
		if slot.state != 1 {
			continue
		}
		if slot.suffix == "" {
			node.value, node.hasValue = slot.value, true
			continue
		}
		first := slot.suffix[0]
		child := node.children[first]
		if child == nil {
			child = newHATNode[V]()
			if node.children == nil {
				node.children = make(map[byte]*hatNode[V])
			}
			node.children[first] = child
		}
		child.bucket.insertAtIndex(slot.suffix[1:], slot.value)
	}
}

func (bucket *hatBucket[V]) insertAtIndex(suffix string, value V) {
	index, found := bucket.find(suffix)
	if found {
		bucket.slots[index].value = value
		return
	}
	bucket.insertAt(index, suffix, value)
}

func deleteHAT[V any](node *hatNode[V], key string) bool {
	if node.bucket != nil {
		return node.bucket.delete(key)
	}
	if key == "" {
		if !node.hasValue {
			return false
		}
		var zero V
		node.value, node.hasValue = zero, false
		return true
	}
	first := key[0]
	child := node.children[first]
	if child == nil || !deleteHAT(child, key[1:]) {
		return false
	}
	if emptyHAT(child) {
		delete(node.children, first)
	}
	return true
}

func emptyHAT[V any](node *hatNode[V]) bool {
	if node.bucket != nil {
		return node.bucket.count == 0
	}
	return !node.hasValue && len(node.children) == 0
}

func collectHATPrefix[V any](node *hatNode[V], path, remaining string, output *[]Entry[V]) {
	if node.bucket != nil {
		for _, slot := range node.bucket.slots {
			if slot.state == 1 && strings.HasPrefix(slot.suffix, remaining) {
				*output = append(*output, Entry[V]{Key: path + slot.suffix, Value: slot.value})
			}
		}
		return
	}
	if remaining == "" {
		collectHATSubtree(node, path, output)
		return
	}
	first := remaining[0]
	if child := node.children[first]; child != nil {
		collectHATPrefix(child, path+string([]byte{first}), remaining[1:], output)
	}
}

func collectHATSubtree[V any](node *hatNode[V], path string, output *[]Entry[V]) {
	if node.hasValue {
		*output = append(*output, Entry[V]{Key: path, Value: node.value})
	}
	if node.bucket != nil {
		for _, slot := range node.bucket.slots {
			if slot.state == 1 {
				*output = append(*output, Entry[V]{Key: path + slot.suffix, Value: slot.value})
			}
		}
		return
	}
	keys := make([]int, 0, len(node.children))
	for key := range node.children {
		keys = append(keys, int(key))
	}
	sort.Ints(keys)
	for _, key := range keys {
		collectHATSubtree(node.children[byte(key)], path+string([]byte{byte(key)}), output)
	}
}

func countHATPrefix[V any](node *hatNode[V], remaining string) int {
	if node.bucket != nil {
		count := 0
		for _, slot := range node.bucket.slots {
			if slot.state == 1 && strings.HasPrefix(slot.suffix, remaining) {
				count++
			}
		}
		return count
	}
	if remaining == "" {
		return countHATSubtree(node)
	}
	if child := node.children[remaining[0]]; child != nil {
		return countHATPrefix(child, remaining[1:])
	}
	return 0
}

func countHATSubtree[V any](node *hatNode[V]) int {
	if node.bucket != nil {
		return node.bucket.count
	}
	count := 0
	if node.hasValue {
		count++
	}
	for _, child := range node.children {
		count += countHATSubtree(child)
	}
	return count
}

func hatHash(key string) uint64 {
	hash := uint64(14695981039346656037)
	for i := 0; i < len(key); i++ {
		hash ^= uint64(key[i])
		hash *= 1099511628211
	}
	return hash
}
