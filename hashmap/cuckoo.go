package hashmap

type cuckooSlot[K, V any] struct {
	key   K
	value V
	hash1 uint64
	hash2 uint64
	used  bool
}

// CuckooMap is a generic two-choice hash map. Lookups inspect at most two
// table slots before checking an overflow stash. Insertions relocate entries
// between their two candidate slots and use the stash if relocation cycles.
// Its zero value is not ready for use; construct it with NewCuckooMap.
//
// Hash1 and hash2 should be independent, well-distributed 64-bit hashes.
// Equal keys must have identical results from both hash functions. A poor or
// colliding hash pair remains correct but can make the overflow stash linear.
type CuckooMap[K, V any] struct {
	tables   [2][]cuckooSlot[K, V]
	stash    []cuckooSlot[K, V]
	size     int
	occupied int
	hash1    HashFunc[K]
	hash2    HashFunc[K]
	equal    EqualFunc[K]
}

// NewCuckooMap creates an empty two-choice hash map. Hash functions and equal
// must be non-nil, and equal keys must have identical hashes from both funcs.
func NewCuckooMap[K, V any](hash1, hash2 HashFunc[K], equal EqualFunc[K]) *CuckooMap[K, V] {
	if hash1 == nil || hash2 == nil || equal == nil {
		panic("hashmap: nil hash or equality function")
	}
	return &CuckooMap[K, V]{
		tables: [2][]cuckooSlot[K, V]{make([]cuckooSlot[K, V], 8), make([]cuckooSlot[K, V], 8)},
		hash1:  hash1,
		hash2:  hash2,
		equal:  equal,
	}
}

// Len returns the number of stored keys.
func (table *CuckooMap[K, V]) Len() int {
	if table == nil {
		return 0
	}
	return table.size
}

// Capacity returns the combined number of slots in both candidate tables.
func (table *CuckooMap[K, V]) Capacity() int {
	if table == nil {
		return 0
	}
	return len(table.tables[0]) + len(table.tables[1])
}

// Get returns the value associated with key and whether it is present.
func (table *CuckooMap[K, V]) Get(key K) (V, bool) {
	hash1, hash2 := table.hash1(key), table.hash2(key)
	mask := len(table.tables[0]) - 1
	first := &table.tables[0][int(hash1&uint64(mask))]
	if first.used && first.hash1 == hash1 && first.hash2 == hash2 && table.equal(first.key, key) {
		return first.value, true
	}
	second := &table.tables[1][int(hash2&uint64(mask))]
	if second.used && second.hash1 == hash1 && second.hash2 == hash2 && table.equal(second.key, key) {
		return second.value, true
	}
	for index := range table.stash {
		entry := &table.stash[index]
		if entry.hash1 == hash1 && entry.hash2 == hash2 && table.equal(entry.key, key) {
			return entry.value, true
		}
	}
	var zero V
	return zero, false
}

// Set inserts key/value or replaces an existing value. It reports true when
// the key already existed.
func (table *CuckooMap[K, V]) Set(key K, value V) (replaced bool) {
	hash1, hash2 := table.hash1(key), table.hash2(key)
	mask := len(table.tables[0]) - 1
	first := &table.tables[0][int(hash1&uint64(mask))]
	if first.used && first.hash1 == hash1 && first.hash2 == hash2 && table.equal(first.key, key) {
		first.value = value
		return true
	}
	second := &table.tables[1][int(hash2&uint64(mask))]
	if second.used && second.hash1 == hash1 && second.hash2 == hash2 && table.equal(second.key, key) {
		second.value = value
		return true
	}
	for index := range table.stash {
		entry := &table.stash[index]
		if entry.hash1 == hash1 && entry.hash2 == hash2 && table.equal(entry.key, key) {
			entry.value = value
			return true
		}
	}

	if (table.occupied+1)*10 > table.Capacity()*4 {
		table.resize(len(table.tables[0]) * 2)
	}
	candidate := cuckooSlot[K, V]{key: key, value: value, hash1: hash1, hash2: hash2, used: true}
	spill, failed := table.place(candidate)
	if failed {
		table.stash = append(table.stash, spill)
	} else {
		table.occupied++
	}
	table.size++
	return false
}

// Delete removes key and reports whether it existed.
func (table *CuckooMap[K, V]) Delete(key K) bool {
	hash1, hash2 := table.hash1(key), table.hash2(key)
	mask := len(table.tables[0]) - 1
	indices := [2]int{int(hash1 & uint64(mask)), int(hash2 & uint64(mask))}
	for which, index := range indices {
		entry := &table.tables[which][index]
		if entry.used && entry.hash1 == hash1 && entry.hash2 == hash2 && table.equal(entry.key, key) {
			*entry = cuckooSlot[K, V]{}
			table.size--
			table.occupied--
			table.restoreStash()
			return true
		}
	}
	for index := range table.stash {
		entry := &table.stash[index]
		if entry.hash1 == hash1 && entry.hash2 == hash2 && table.equal(entry.key, key) {
			copy(table.stash[index:], table.stash[index+1:])
			last := len(table.stash) - 1
			table.stash[last] = cuckooSlot[K, V]{}
			table.stash = table.stash[:last]
			table.size--
			return true
		}
	}
	return false
}

// Clear removes all entries while retaining the two candidate tables.
func (table *CuckooMap[K, V]) Clear() {
	for which := range table.tables {
		clear(table.tables[which])
	}
	clear(table.stash)
	table.stash = table.stash[:0]
	table.size = 0
	table.occupied = 0
}

func (table *CuckooMap[K, V]) place(candidate cuckooSlot[K, V]) (cuckooSlot[K, V], bool) {
	mask := len(table.tables[0]) - 1
	which := 0
	index := int(candidate.hash1 & uint64(mask))
	for kicks := 0; kicks < table.Capacity(); kicks++ {
		entry := &table.tables[which][index]
		if !entry.used {
			*entry = candidate
			return cuckooSlot[K, V]{}, false
		}
		candidate, *entry = *entry, candidate
		which = 1 - which
		if which == 0 {
			index = int(candidate.hash1 & uint64(mask))
		} else {
			index = int(candidate.hash2 & uint64(mask))
		}
	}
	return candidate, true
}

func (table *CuckooMap[K, V]) resize(bucketCount int) {
	entries := make([]cuckooSlot[K, V], 0, table.size)
	for which := range table.tables {
		for _, entry := range table.tables[which] {
			if entry.used {
				entries = append(entries, entry)
			}
		}
	}
	entries = append(entries, table.stash...)
	table.tables = [2][]cuckooSlot[K, V]{make([]cuckooSlot[K, V], bucketCount), make([]cuckooSlot[K, V], bucketCount)}
	table.stash = nil
	table.occupied = 0
	for _, entry := range entries {
		spill, failed := table.place(entry)
		if failed {
			table.stash = append(table.stash, spill)
		} else {
			table.occupied++
		}
	}
}

func (table *CuckooMap[K, V]) restoreStash() {
	for index := 0; index < len(table.stash); {
		spill, failed := table.place(table.stash[index])
		if failed {
			table.stash[index] = spill
			index++
			continue
		}
		table.occupied++
		last := len(table.stash) - 1
		table.stash[index] = table.stash[last]
		table.stash[last] = cuckooSlot[K, V]{}
		table.stash = table.stash[:last]
	}
}
