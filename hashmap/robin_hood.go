// Package hashmap provides generic hash maps with explicit hashing and key
// equality functions.
package hashmap

// HashFunc maps a key to a 64-bit hash. Equal keys must produce equal hashes.
type HashFunc[K any] func(K) uint64

// EqualFunc reports whether two keys represent the same map key.
type EqualFunc[K any] func(K, K) bool

type slot[K, V any] struct {
	key      K
	value    V
	hash     uint64
	distance int
	used     bool
}

// RobinHoodMap is a generic open-addressed hash map using Robin Hood probing
// and backward-shift deletion. Its zero value is not ready for use; construct
// it with NewRobinHoodMap.
type RobinHoodMap[K, V any] struct {
	slots []slot[K, V]
	size  int
	hash  HashFunc[K]
	equal EqualFunc[K]
}

// NewRobinHoodMap creates an empty map. Hash and equal must be non-nil, and
// equal keys must have identical hash values.
func NewRobinHoodMap[K, V any](hash HashFunc[K], equal EqualFunc[K]) *RobinHoodMap[K, V] {
	if hash == nil || equal == nil {
		panic("hashmap: nil hash or equality function")
	}
	return &RobinHoodMap[K, V]{
		slots: make([]slot[K, V], 8),
		hash:  hash,
		equal: equal,
	}
}

// Len returns the number of stored keys.
func (table *RobinHoodMap[K, V]) Len() int {
	if table == nil {
		return 0
	}
	return table.size
}

// Capacity returns the number of allocated slots.
func (table *RobinHoodMap[K, V]) Capacity() int {
	if table == nil {
		return 0
	}
	return len(table.slots)
}

// Get returns the value associated with key and whether it is present.
func (table *RobinHoodMap[K, V]) Get(key K) (V, bool) {
	index, found := table.find(key, table.hash(key))
	if !found {
		var zero V
		return zero, false
	}
	return table.slots[index].value, true
}

// Set inserts key/value or replaces an existing value. It reports true when
// the key already existed.
func (table *RobinHoodMap[K, V]) Set(key K, value V) (replaced bool) {
	hash := table.hash(key)
	if index, found := table.find(key, hash); found {
		table.slots[index].value = value
		return true
	}
	if (table.size+1)*8 > len(table.slots)*7 {
		table.resize(len(table.slots) * 2)
	}
	table.place(slot[K, V]{key: key, value: value, hash: hash, used: true})
	table.size++
	return false
}

// Delete removes key and reports whether it existed. Following slots are
// shifted backward so lookups do not need tombstones.
func (table *RobinHoodMap[K, V]) Delete(key K) bool {
	index, found := table.find(key, table.hash(key))
	if !found {
		return false
	}
	var zero slot[K, V]
	for next := (index + 1) & (len(table.slots) - 1); table.slots[next].used && table.slots[next].distance > 0; next = (next + 1) & (len(table.slots) - 1) {
		table.slots[index] = table.slots[next]
		table.slots[index].distance--
		index = next
	}
	table.slots[index] = zero
	table.size--
	return true
}

// Clear removes all entries while retaining the allocated slots.
func (table *RobinHoodMap[K, V]) Clear() {
	var zero slot[K, V]
	for index := range table.slots {
		table.slots[index] = zero
	}
	table.size = 0
}

func (table *RobinHoodMap[K, V]) find(key K, hash uint64) (int, bool) {
	mask := len(table.slots) - 1
	index := int(hash & uint64(mask))
	distance := 0
	for table.slots[index].used && table.slots[index].distance >= distance {
		entry := &table.slots[index]
		if entry.hash == hash && table.equal(entry.key, key) {
			return index, true
		}
		index = (index + 1) & mask
		distance++
	}
	return 0, false
}

func (table *RobinHoodMap[K, V]) place(candidate slot[K, V]) {
	mask := len(table.slots) - 1
	index := int(candidate.hash & uint64(mask))
	for {
		entry := &table.slots[index]
		if !entry.used {
			*entry = candidate
			return
		}
		if entry.distance < candidate.distance {
			candidate, *entry = *entry, candidate
		}
		index = (index + 1) & mask
		candidate.distance++
	}
}

func (table *RobinHoodMap[K, V]) resize(capacity int) {
	old := table.slots
	table.slots = make([]slot[K, V], capacity)
	for _, entry := range old {
		if entry.used {
			entry.distance = 0
			table.place(entry)
		}
	}
}
