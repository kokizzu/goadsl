package hashmap

import "math/bits"

const swissGroupWidth = 16
const swissControlEmpty uint8 = 0x80
const swissControlDeleted uint8 = 0xfe

type swissSlot[K, V any] struct {
	key   K
	value V
	hash  uint64
}

// SwissMap is a generic open-addressed map that scans 16-slot control groups
// and compares 7-bit hash fingerprints before full keys. The amd64 build uses
// SSE2 masks; other architectures use the same portable mask semantics.
type SwissMap[K, V any] struct {
	controls   []uint8
	slots      []swissSlot[K, V]
	size       int
	tombstones int
	hash       HashFunc[K]
	equal      EqualFunc[K]
}

// NewSwissMap creates an empty Swiss-inspired map. Hash and equal must be
// non-nil, and equal keys must have identical hash values.
func NewSwissMap[K, V any](hash HashFunc[K], equal EqualFunc[K]) *SwissMap[K, V] {
	if hash == nil || equal == nil {
		panic("hashmap: nil hash or equality function")
	}
	table := &SwissMap[K, V]{
		controls: make([]uint8, swissGroupWidth),
		slots:    make([]swissSlot[K, V], swissGroupWidth),
		hash:     hash,
		equal:    equal,
	}
	for index := range table.controls {
		table.controls[index] = swissControlEmpty
	}
	return table
}

// Len returns the number of stored keys.
func (table *SwissMap[K, V]) Len() int {
	if table == nil {
		return 0
	}
	return table.size
}

// Capacity returns the number of allocated slots.
func (table *SwissMap[K, V]) Capacity() int {
	if table == nil {
		return 0
	}
	return len(table.slots)
}

// Get returns the value associated with key and whether it is present.
func (table *SwissMap[K, V]) Get(key K) (V, bool) {
	index, found := table.find(key, table.hash(key))
	if !found {
		var zero V
		return zero, false
	}
	return table.slots[index].value, true
}

// Set inserts key/value or replaces an existing value. It reports true when
// the key already existed.
func (table *SwissMap[K, V]) Set(key K, value V) bool {
	hash := table.hash(key)
	if index, found := table.find(key, hash); found {
		table.slots[index].value = value
		return true
	}
	if (table.size+table.tombstones+1)*8 > len(table.slots)*7 {
		capacity := len(table.slots)
		if (table.size+1)*8 > len(table.slots)*7 {
			capacity *= 2
		}
		table.resize(capacity)
	}
	index := table.insertionIndex(hash)
	if table.controls[index] == swissControlDeleted {
		table.tombstones--
	}
	table.slots[index] = swissSlot[K, V]{key: key, value: value, hash: hash}
	table.controls[index] = swissFingerprint(hash)
	table.size++
	return false
}

// Delete removes key and reports whether it existed. Deletions leave a
// tombstone so group probing can continue past the removed slot.
func (table *SwissMap[K, V]) Delete(key K) bool {
	index, found := table.find(key, table.hash(key))
	if !found {
		return false
	}
	var zeroKey K
	var zeroValue V
	table.slots[index].key = zeroKey
	table.slots[index].value = zeroValue
	table.slots[index].hash = 0
	table.controls[index] = swissControlDeleted
	table.size--
	table.tombstones++
	return true
}

func swissFingerprint(hash uint64) uint8 { return uint8(hash >> 57) }

func (table *SwissMap[K, V]) homeGroup(hash uint64) int {
	mask := len(table.slots) - 1
	home := int(hash & uint64(mask))
	return home &^ (swissGroupWidth - 1)
}

func (table *SwissMap[K, V]) find(key K, hash uint64) (int, bool) {
	mask := len(table.slots) - 1
	start := table.homeGroup(hash)
	offset := 0
	fingerprint := swissFingerprint(hash)
	groups := len(table.slots) / swissGroupWidth
	for probe := 0; probe < groups; probe++ {
		groupStart := (start + offset) & mask
		masks := swissControlMasks((*[swissGroupWidth]uint8)(table.controls[groupStart:groupStart+swissGroupWidth]), fingerprint)
		matches := uint16(masks)
		for matches != 0 {
			lane := bits.TrailingZeros16(matches)
			matches &= matches - 1
			index := groupStart + lane
			entry := &table.slots[index]
			if entry.hash == hash && table.equal(entry.key, key) {
				return index, true
			}
		}
		if uint16(masks>>16) != 0 {
			return 0, false
		}
		offset += (probe + 1) * swissGroupWidth
	}
	return 0, false
}

func (table *SwissMap[K, V]) insertionIndex(hash uint64) int {
	mask := len(table.slots) - 1
	start := table.homeGroup(hash)
	offset := 0
	firstDeleted := -1
	groups := len(table.slots) / swissGroupWidth
	for probe := 0; probe < groups; probe++ {
		groupStart := (start + offset) & mask
		masks := swissControlMasks((*[swissGroupWidth]uint8)(table.controls[groupStart:groupStart+swissGroupWidth]), swissControlDeleted)
		deleted := uint16(masks)
		if firstDeleted < 0 && deleted != 0 {
			firstDeleted = groupStart + bits.TrailingZeros16(deleted)
		}
		empty := uint16(masks >> 16)
		firstEmpty := -1
		if empty != 0 {
			firstEmpty = groupStart + bits.TrailingZeros16(empty)
		}
		if firstEmpty >= 0 {
			if firstDeleted >= 0 {
				return firstDeleted
			}
			return firstEmpty
		}
		offset += (probe + 1) * swissGroupWidth
	}
	if firstDeleted >= 0 {
		return firstDeleted
	}
	panic("hashmap: Swiss table has no insertion slot")
}

func (table *SwissMap[K, V]) resize(capacity int) {
	old := table.slots
	oldControls := table.controls
	table.slots = make([]swissSlot[K, V], capacity)
	table.controls = make([]uint8, capacity)
	for index := range table.controls {
		table.controls[index] = swissControlEmpty
	}
	table.size = 0
	table.tombstones = 0
	for oldIndex, entry := range old {
		if oldControls[oldIndex] < swissControlEmpty {
			index := table.insertionIndex(entry.hash)
			table.slots[index] = entry
			table.controls[index] = swissFingerprint(entry.hash)
			table.size++
		}
	}
}
