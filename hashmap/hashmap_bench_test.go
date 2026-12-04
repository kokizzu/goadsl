package hashmap

import (
	"testing"
)

const (
	hashMapComparisonSize       = 1 << 16
	hashMapComparisonQueryCount = 4096
)

var hashMapComparisonSink uint64

type hashMapComparisonMap interface {
	Set(uint64, uint64) bool
	Get(uint64) (uint64, bool)
	Len() int
}

type hashMapComparisonImplementation struct {
	name string
	new  func() hashMapComparisonMap
}

type builtinUint64Map struct {
	values map[uint64]uint64
}

func (table *builtinUint64Map) Set(key, value uint64) bool {
	_, replaced := table.values[key]
	table.values[key] = value
	return replaced
}

func (table *builtinUint64Map) Get(key uint64) (uint64, bool) {
	value, found := table.values[key]
	return value, found
}

func (table *builtinUint64Map) Len() int { return len(table.values) }

// BenchmarkHashMapComparison compares build and lookup costs for the built-in
// map and the package's Robin Hood, Cuckoo, and Swiss-inspired maps.
func BenchmarkHashMapComparison(b *testing.B) {
	equal := func(left, right uint64) bool { return left == right }
	implementations := []hashMapComparisonImplementation{
		{
			name: "GoMap",
			new: func() hashMapComparisonMap {
				return &builtinUint64Map{values: make(map[uint64]uint64)}
			},
		},
		{
			name: "RobinHood",
			new: func() hashMapComparisonMap {
				return NewRobinHoodMap[uint64, uint64](hashmapComparisonHash, equal)
			},
		},
		{
			name: "Cuckoo",
			new: func() hashMapComparisonMap {
				return NewCuckooMap[uint64, uint64](hashmapComparisonHash, hashmapComparisonHash2, equal)
			},
		},
		{
			name: "Swiss",
			new: func() hashMapComparisonMap {
				return NewSwissMap[uint64, uint64](hashmapComparisonHash, equal)
			},
		},
	}
	keys := make([]uint64, hashMapComparisonSize)
	for index := range keys {
		keys[index] = uint64(index)*3 + 1
	}
	hits := make([]uint64, hashMapComparisonQueryCount)
	misses := make([]uint64, hashMapComparisonQueryCount)
	state := uint64(0x484153484d4150)
	for index := range hits {
		state += 0x9e3779b97f4a7c15
		mixed := state
		mixed = (mixed ^ (mixed >> 30)) * 0xbf58476d1ce4e5b9
		mixed = (mixed ^ (mixed >> 27)) * 0x94d049bb133111eb
		mixed ^= mixed >> 31
		key := keys[int(mixed%uint64(len(keys)))]
		hits[index] = key
		misses[index] = key + uint64(hashMapComparisonSize*3+1)
	}

	for _, implementation := range implementations {
		b.Run(implementation.name+"/Build", func(b *testing.B) {
			b.ReportAllocs()
			b.ResetTimer()
			for range b.N {
				table := implementation.new()
				for _, key := range keys {
					table.Set(key, key^0x9e3779b97f4a7c15)
				}
				hashMapComparisonSink = uint64(table.Len())
			}
		})

		for _, querySet := range []struct {
			name    string
			queries []uint64
			present bool
		}{
			{name: "GetHit", queries: hits, present: true},
			{name: "GetMiss", queries: misses},
		} {
			b.Run(implementation.name+"/"+querySet.name, func(b *testing.B) {
				table := implementation.new()
				for _, key := range keys {
					table.Set(key, key^0x9e3779b97f4a7c15)
				}
				for _, key := range querySet.queries {
					value, found := table.Get(key)
					if found != querySet.present {
						b.Fatalf("%s lookup of %d found=%t, want %t", implementation.name, key, found, querySet.present)
					}
					if found && value != key^0x9e3779b97f4a7c15 {
						b.Fatalf("%s lookup of %d returned %d", implementation.name, key, value)
					}
				}
				b.ReportAllocs()
				b.ResetTimer()
				var sum uint64
				for index := 0; index < b.N; index++ {
					value, _ := table.Get(querySet.queries[index%len(querySet.queries)])
					sum += value
				}
				hashMapComparisonSink = sum
			})
		}
	}
}

func hashmapComparisonHash(key uint64) uint64 {
	key += 0x9e3779b97f4a7c15
	key = (key ^ (key >> 30)) * 0xbf58476d1ce4e5b9
	key = (key ^ (key >> 27)) * 0x94d049bb133111eb
	return key ^ (key >> 31)
}

func hashmapComparisonHash2(key uint64) uint64 {
	return hashmapComparisonHash(key ^ 0xd1b54a32d192ed03)
}
