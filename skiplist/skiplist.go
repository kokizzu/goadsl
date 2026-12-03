// Package skiplist provides a deterministic, generic ordered map.
package skiplist

import "github.com/kokizzu/goadsl/algorithms"

const MaxLevel = 32

type node[K, V any] struct {
	key   K
	value V
	next  []*node[K, V]
}

// List is a skip-list ordered map. A fixed seed makes its level sequence
// reproducible; level generation uses a local xorshift PRNG.
type List[K, V any] struct {
	head  *node[K, V]
	level int
	size  int
	less  algorithms.Less[K]
	rng   uint64
}

func New[K, V any](less algorithms.Less[K], seed uint64) *List[K, V] {
	if less == nil {
		panic("skiplist: nil key ordering")
	}
	if seed == 0 {
		seed = 0x9e3779b97f4a7c15
	}
	return &List[K, V]{head: &node[K, V]{next: make([]*node[K, V], MaxLevel)}, level: 1, less: less, rng: seed}
}

func (l *List[K, V]) Len() int { return l.size }

func (l *List[K, V]) Get(key K) (V, bool) {
	if l.less == nil {
		panic("skiplist: use New to set key ordering")
	}
	current := l.head
	for level := l.level - 1; level >= 0; level-- {
		for next := current.next[level]; next != nil && l.less(next.key, key); next = current.next[level] {
			current = next
		}
	}
	if next := current.next[0]; next != nil && !l.less(key, next.key) {
		return next.value, true
	}
	var zero V
	return zero, false
}

// Set inserts or replaces key and reports whether it replaced an entry.
func (l *List[K, V]) Set(key K, value V) (replaced bool) {
	if l.less == nil {
		panic("skiplist: use New to set key ordering")
	}
	var update [MaxLevel]*node[K, V]
	current := l.head
	for level := l.level - 1; level >= 0; level-- {
		for next := current.next[level]; next != nil && l.less(next.key, key); next = current.next[level] {
			current = next
		}
		update[level] = current
	}
	if next := update[0].next[0]; next != nil && !l.less(key, next.key) {
		next.value = value
		return true
	}
	height := l.randomLevel()
	if height > l.level {
		for level := l.level; level < height; level++ {
			update[level] = l.head
		}
		l.level = height
	}
	added := &node[K, V]{key: key, value: value, next: make([]*node[K, V], height)}
	for level := 0; level < height; level++ {
		added.next[level] = update[level].next[level]
		update[level].next[level] = added
	}
	l.size++
	return false
}

func (l *List[K, V]) Delete(key K) bool {
	if l.less == nil {
		panic("skiplist: use New to set key ordering")
	}
	var update [MaxLevel]*node[K, V]
	current := l.head
	for level := l.level - 1; level >= 0; level-- {
		for next := current.next[level]; next != nil && l.less(next.key, key); next = current.next[level] {
			current = next
		}
		update[level] = current
	}
	target := update[0].next[0]
	if target == nil || l.less(key, target.key) {
		return false
	}
	for level := 0; level < l.level; level++ {
		if update[level].next[level] != target {
			break
		}
		update[level].next[level] = target.next[level]
	}
	var zero K
	target.key = zero
	var zeroValue V
	target.value = zeroValue
	for level := l.level - 1; level > 0 && l.head.next[level] == nil; level-- {
		l.level--
	}
	l.size--
	return true
}

type Entry[K, V any] struct {
	Key   K
	Value V
}

func (l *List[K, V]) Entries() []Entry[K, V] {
	entries := make([]Entry[K, V], 0, l.size)
	for current := l.head.next[0]; current != nil; current = current.next[0] {
		entries = append(entries, Entry[K, V]{Key: current.key, Value: current.value})
	}
	return entries
}

func (l *List[K, V]) randomLevel() int {
	l.rng ^= l.rng << 13
	l.rng ^= l.rng >> 7
	l.rng ^= l.rng << 17
	height := 1
	for height < MaxLevel && l.rng&3 == 0 {
		height++
		l.rng ^= l.rng << 13
		l.rng ^= l.rng >> 7
		l.rng ^= l.rng << 17
	}
	return height
}
