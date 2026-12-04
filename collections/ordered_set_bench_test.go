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

func orderedSetMisses(keys []uint64) []uint64 {
	sortedKeys := append([]uint64(nil), keys...)
	sort.Slice(sortedKeys, func(i, j int) bool { return sortedKeys[i] < sortedKeys[j] })
	misses := make([]uint64, 0, orderedSetN)
	for query := uint64(0); query < orderedSetUniverse && len(misses) < orderedSetN; query++ {
		index := sort.Search(len(sortedKeys), func(i int) bool { return sortedKeys[i] >= query })
		if index == len(sortedKeys) || sortedKeys[index] != query {
			misses = append(misses, query)
		}
	}
	return misses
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
	b.Run("X-fast", func(b *testing.B) {
		b.ReportAllocs()
		for i := 0; i < b.N; i++ {
			set, err := NewXFastTrie(orderedSetBits)
			if err != nil {
				b.Fatal(err)
			}
			for _, key := range keys {
				if !set.Insert(key) {
					b.Fatal("benchmark insert failed")
				}
			}
			orderedSetValueSink = uint64(set.Len())
		}
	})
	b.Run("Y-fast", func(b *testing.B) {
		b.ReportAllocs()
		for i := 0; i < b.N; i++ {
			set, err := NewYFastTrie(orderedSetBits, 0x12345678)
			if err != nil {
				b.Fatal(err)
			}
			for _, key := range keys {
				if !set.Insert(key) {
					b.Fatal("benchmark insert failed")
				}
			}
			orderedSetValueSink = uint64(set.Len())
		}
	})
	b.Run("van-Emde-Boas", func(b *testing.B) {
		b.ReportAllocs()
		for i := 0; i < b.N; i++ {
			set, err := NewVanEmdeBoasSet(orderedSetBits)
			if err != nil {
				b.Fatal(err)
			}
			for _, key := range keys {
				if !set.Insert(key) {
					b.Fatal("benchmark insert failed")
				}
			}
			orderedSetValueSink = uint64(set.Len())
		}
	})
}

func newBenchmarkXFast(b *testing.B, keys []uint64) *XFastTrie {
	b.Helper()
	set, err := NewXFastTrie(orderedSetBits)
	if err != nil {
		b.Fatal(err)
	}
	for _, key := range keys {
		if !set.Insert(key) {
			b.Fatal("benchmark insert failed")
		}
	}
	return set
}

func newBenchmarkYFast(b *testing.B, keys []uint64) *YFastTrie {
	b.Helper()
	set, err := NewYFastTrie(orderedSetBits, 0x12345678)
	if err != nil {
		b.Fatal(err)
	}
	for _, key := range keys {
		if !set.Insert(key) {
			b.Fatal("benchmark insert failed")
		}
	}
	return set
}

func newBenchmarkVanEmdeBoas(b *testing.B, keys []uint64) *VanEmdeBoasSet {
	b.Helper()
	set, err := NewVanEmdeBoasSet(orderedSetBits)
	if err != nil {
		b.Fatal(err)
	}
	for _, key := range keys {
		if !set.Insert(key) {
			b.Fatal("benchmark insert failed")
		}
	}
	return set
}

func BenchmarkOrderedSetContainsHit(b *testing.B) {
	keys := orderedSetKeys()
	b.Run("X-fast", func(b *testing.B) {
		set := newBenchmarkXFast(b, keys)
		b.ReportAllocs()
		b.ResetTimer()
		var result uint64
		for i := 0; i < b.N; i++ {
			if set.Contains(keys[i%len(keys)]) {
				result++
			}
		}
		orderedSetValueSink = result
	})
	b.Run("Y-fast", func(b *testing.B) {
		set := newBenchmarkYFast(b, keys)
		b.ReportAllocs()
		b.ResetTimer()
		var result uint64
		for i := 0; i < b.N; i++ {
			if set.Contains(keys[i%len(keys)]) {
				result++
			}
		}
		orderedSetValueSink = result
	})
	b.Run("van-Emde-Boas", func(b *testing.B) {
		set := newBenchmarkVanEmdeBoas(b, keys)
		b.ReportAllocs()
		b.ResetTimer()
		var result uint64
		for i := 0; i < b.N; i++ {
			if set.Contains(keys[i%len(keys)]) {
				result++
			}
		}
		orderedSetValueSink = result
	})
}

func BenchmarkOrderedSetContainsMiss(b *testing.B) {
	keys := orderedSetKeys()
	misses := orderedSetMisses(keys)
	b.Run("X-fast", func(b *testing.B) {
		set := newBenchmarkXFast(b, keys)
		b.ReportAllocs()
		b.ResetTimer()
		var result uint64
		for i := 0; i < b.N; i++ {
			if set.Contains(misses[i%len(misses)]) {
				result++
			}
		}
		orderedSetValueSink = result
	})
	b.Run("Y-fast", func(b *testing.B) {
		set := newBenchmarkYFast(b, keys)
		b.ReportAllocs()
		b.ResetTimer()
		var result uint64
		for i := 0; i < b.N; i++ {
			if set.Contains(misses[i%len(misses)]) {
				result++
			}
		}
		orderedSetValueSink = result
	})
	b.Run("van-Emde-Boas", func(b *testing.B) {
		set := newBenchmarkVanEmdeBoas(b, keys)
		b.ReportAllocs()
		b.ResetTimer()
		var result uint64
		for i := 0; i < b.N; i++ {
			if set.Contains(misses[i%len(misses)]) {
				result++
			}
		}
		orderedSetValueSink = result
	})
}

func BenchmarkOrderedSetPredecessor(b *testing.B) {
	keys := orderedSetKeys()
	queries := orderedSetQueries()
	b.Run("X-fast", func(b *testing.B) {
		set := newBenchmarkXFast(b, keys)
		b.ReportAllocs()
		b.ResetTimer()
		var result uint64
		for i := 0; i < b.N; i++ {
			if value, ok := set.Predecessor(queries[i%len(queries)]); ok {
				result += value + 1
			}
		}
		orderedSetValueSink = result
	})
	b.Run("Y-fast", func(b *testing.B) {
		set := newBenchmarkYFast(b, keys)
		b.ReportAllocs()
		b.ResetTimer()
		var result uint64
		for i := 0; i < b.N; i++ {
			if value, ok := set.Predecessor(queries[i%len(queries)]); ok {
				result += value + 1
			}
		}
		orderedSetValueSink = result
	})
	b.Run("van-Emde-Boas", func(b *testing.B) {
		set := newBenchmarkVanEmdeBoas(b, keys)
		b.ReportAllocs()
		b.ResetTimer()
		var result uint64
		for i := 0; i < b.N; i++ {
			if value, ok := set.Predecessor(queries[i%len(queries)]); ok {
				result += value + 1
			}
		}
		orderedSetValueSink = result
	})
}

func BenchmarkOrderedSetSuccessor(b *testing.B) {
	keys := orderedSetKeys()
	queries := orderedSetQueries()
	b.Run("X-fast", func(b *testing.B) {
		set := newBenchmarkXFast(b, keys)
		b.ReportAllocs()
		b.ResetTimer()
		var result uint64
		for i := 0; i < b.N; i++ {
			if value, ok := set.Successor(queries[i%len(queries)]); ok {
				result += value + 1
			}
		}
		orderedSetValueSink = result
	})
	b.Run("Y-fast", func(b *testing.B) {
		set := newBenchmarkYFast(b, keys)
		b.ReportAllocs()
		b.ResetTimer()
		var result uint64
		for i := 0; i < b.N; i++ {
			if value, ok := set.Successor(queries[i%len(queries)]); ok {
				result += value + 1
			}
		}
		orderedSetValueSink = result
	})
	b.Run("van-Emde-Boas", func(b *testing.B) {
		set := newBenchmarkVanEmdeBoas(b, keys)
		b.ReportAllocs()
		b.ResetTimer()
		var result uint64
		for i := 0; i < b.N; i++ {
			if value, ok := set.Successor(queries[i%len(queries)]); ok {
				result += value + 1
			}
		}
		orderedSetValueSink = result
	})
}
