package collections

import (
	"sort"
	"testing"
)

const orderedSetBits = 12
const orderedSetN = 2048
const orderedSetUniverse = 1 << orderedSetBits

type orderedUintSet interface {
	Insert(uint64) bool
	Delete(uint64) bool
	Contains(uint64) bool
	Min() (uint64, bool)
	Max() (uint64, bool)
	Predecessor(uint64) (uint64, bool)
	Successor(uint64) (uint64, bool)
}

type orderedSetSpec struct {
	name string
	new  func() orderedUintSet
}

var orderedSetSpecs = []orderedSetSpec{
	{name: "X-fast", new: func() orderedUintSet { set, _ := NewXFastTrie(orderedSetBits); return set }},
	{name: "Y-fast", new: func() orderedUintSet { set, _ := NewYFastTrie(orderedSetBits, 0x12345678); return set }},
	{name: "van-Emde-Boas", new: func() orderedUintSet { set, _ := NewVanEmdeBoasSet(orderedSetBits); return set }},
}

var orderedSetValueSink uint64

func orderedSetKeys() []uint64 {
	keys := make([]uint64, orderedSetN)
	for i := range keys {
		keys[i] = uint64((i * 4051) % orderedSetUniverse)
	}
	return keys
}

func orderedSetQueries() []uint64 {
	queries := make([]uint64, orderedSetUniverse)
	for i := range queries {
		queries[i] = uint64((i*2099 + 37) % orderedSetUniverse)
	}
	return queries
}

func newPopulatedOrderedSet(spec orderedSetSpec, keys []uint64) orderedUintSet {
	set := spec.new()
	for _, key := range keys {
		if !set.Insert(key) {
			panic("ordered-set benchmark fixture contains a duplicate")
		}
	}
	return set
}

func TestOrderedSetImplementationsAgree(t *testing.T) {
	insertKeys := orderedSetKeys()
	keys := append([]uint64(nil), insertKeys...)
	sort.Slice(keys, func(i, j int) bool { return keys[i] < keys[j] })
	for _, spec := range orderedSetSpecs {
		t.Run(spec.name, func(t *testing.T) {
			set := newPopulatedOrderedSet(spec, insertKeys)
			if got, ok := set.Min(); !ok || got != keys[0] {
				t.Fatalf("Min() = %d, %v; want %d", got, ok, keys[0])
			}
			if got, ok := set.Max(); !ok || got != keys[len(keys)-1] {
				t.Fatalf("Max() = %d, %v; want %d", got, ok, keys[len(keys)-1])
			}
			for query := uint64(0); query <= orderedSetUniverse; query++ {
				index := sort.Search(len(keys), func(i int) bool { return keys[i] >= query })
				wantContains := index < len(keys) && keys[index] == query
				if got := set.Contains(query); got != wantContains {
					t.Fatalf("Contains(%d) = %v; want %v", query, got, wantContains)
				}
				wantPred, hasPred := uint64(0), index > 0
				if hasPred {
					wantPred = keys[index-1]
				}
				if got, ok := set.Predecessor(query); ok != hasPred || ok && got != wantPred {
					t.Fatalf("Predecessor(%d) = %d, %v; want %d, %v", query, got, ok, wantPred, hasPred)
				}
				next := index
				if wantContains {
					next++
				}
				wantSucc, hasSucc := uint64(0), next < len(keys)
				if hasSucc {
					wantSucc = keys[next]
				}
				if got, ok := set.Successor(query); ok != hasSucc || ok && got != wantSucc {
					t.Fatalf("Successor(%d) = %d, %v; want %d, %v", query, got, ok, wantSucc, hasSucc)
				}
			}
			for i := 0; i < len(keys); i += 2 {
				if !set.Delete(keys[i]) || set.Delete(keys[i]) {
					t.Fatalf("Delete(%d) duplicate semantics failed", keys[i])
				}
			}
			for i := 0; i < len(keys); i += 2 {
				if set.Contains(keys[i]) {
					t.Fatalf("key %d remained after deletion", keys[i])
				}
			}
		})
	}
}

func BenchmarkOrderedSetBuild(b *testing.B) {
	keys := orderedSetKeys()
	for _, spec := range orderedSetSpecs {
		b.Run(spec.name, func(b *testing.B) {
			b.ReportAllocs()
			b.ResetTimer()
			for i := 0; i < b.N; i++ {
				set := spec.new()
				for _, key := range keys {
					if !set.Insert(key) {
						b.Fatal("benchmark insert failed")
					}
				}
			}
		})
	}
}

func BenchmarkOrderedSetContainsHit(b *testing.B) {
	benchmarkOrderedSetLookup(b, func(set orderedUintSet, query uint64) uint64 {
		if set.Contains(query) {
			return 1
		}
		return 0
	}, func(keys []uint64) []uint64 { return keys })
}

func BenchmarkOrderedSetContainsMiss(b *testing.B) {
	keys := orderedSetKeys()
	sortedKeys := append([]uint64(nil), keys...)
	sort.Slice(sortedKeys, func(i, j int) bool { return sortedKeys[i] < sortedKeys[j] })
	misses := make([]uint64, 0, orderedSetN)
	for query := uint64(0); query < orderedSetUniverse && len(misses) < orderedSetN; query++ {
		index := sort.Search(len(sortedKeys), func(i int) bool { return sortedKeys[i] >= query })
		if index == len(sortedKeys) || sortedKeys[index] != query {
			misses = append(misses, query)
		}
	}
	benchmarkOrderedSetLookup(b, func(set orderedUintSet, query uint64) uint64 {
		if set.Contains(query) {
			return 1
		}
		return 0
	}, func([]uint64) []uint64 { return misses })
}

func BenchmarkOrderedSetPredecessor(b *testing.B) {
	benchmarkOrderedSetLookup(b, func(set orderedUintSet, query uint64) uint64 {
		value, ok := set.Predecessor(query)
		if !ok {
			return 0
		}
		return value + 1
	}, func([]uint64) []uint64 { return orderedSetQueries() })
}

func BenchmarkOrderedSetSuccessor(b *testing.B) {
	benchmarkOrderedSetLookup(b, func(set orderedUintSet, query uint64) uint64 {
		value, ok := set.Successor(query)
		if !ok {
			return 0
		}
		return value + 1
	}, func([]uint64) []uint64 { return orderedSetQueries() })
}

func benchmarkOrderedSetLookup(b *testing.B, operation func(orderedUintSet, uint64) uint64, makeQueries func([]uint64) []uint64) {
	keys := orderedSetKeys()
	queries := makeQueries(keys)
	for _, spec := range orderedSetSpecs {
		b.Run(spec.name, func(b *testing.B) {
			set := newPopulatedOrderedSet(spec, keys)
			b.ReportAllocs()
			b.ResetTimer()
			var result uint64
			for i := 0; i < b.N; i++ {
				result += operation(set, queries[i%len(queries)])
			}
			orderedSetValueSink = result
		})
	}
}
