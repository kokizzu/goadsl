package trees

import "testing"

const orderedMapWorkloadSize = 4096

type orderedMapInt64 interface {
	Set(int64, int64) bool
	Get(int64) (int64, bool)
	Delete(int64) bool
	Len() int
}

type orderedMapSpec struct {
	name string
	new  func() orderedMapInt64
}

var orderedMapSpecs = []orderedMapSpec{
	{name: "AVL", new: func() orderedMapInt64 { return NewAVLTree[int64, int64](orderedMapLess) }},
	{name: "Red-black", new: func() orderedMapInt64 { return NewRedBlackTree[int64, int64](orderedMapLess) }},
	{name: "B-tree", new: func() orderedMapInt64 { return NewBTree[int64, int64](orderedMapLess) }},
	{name: "B+ tree", new: func() orderedMapInt64 { return NewBPlusTree[int64, int64](orderedMapLess) }},
	{name: "Treap", new: func() orderedMapInt64 { return NewTreapMap[int64, int64](orderedMapLess, 0x20261204) }},
	{name: "Zip tree", new: func() orderedMapInt64 { return NewZipTreeMap[int64, int64](orderedMapLess, 0x20261204) }},
}

var orderedMapChecksumSink int64

func orderedMapLess(left, right int64) bool { return left < right }

func orderedMapWorkloadKeys() []int64 {
	keys := make([]int64, orderedMapWorkloadSize)
	for index := range keys {
		keys[index] = int64((index * 2654435761) % (orderedMapWorkloadSize * 2))
	}
	return keys
}

func runOrderedMapWorkload(tree orderedMapInt64, keys []int64) int64 {
	var checksum int64
	for index, key := range keys {
		if tree.Set(key, int64(index*7)) {
			checksum--
		} else {
			checksum++
		}
	}
	for index, key := range keys {
		if value, ok := tree.Get(key); ok {
			checksum += value + 1
		} else {
			checksum -= 11
		}
		if _, ok := tree.Get(key + orderedMapWorkloadSize*2); ok {
			checksum -= 3
		} else {
			checksum += 3
		}
		if index%2 == 0 {
			if tree.Set(key, int64(index*7+1)) {
				checksum += 5
			} else {
				checksum -= 5
			}
		}
	}
	for index, key := range keys {
		if index%2 == 0 {
			if tree.Delete(key) {
				checksum++
			} else {
				checksum--
			}
		}
	}
	return checksum + int64(tree.Len())
}

func TestOrderedMapImplementationsAgree(t *testing.T) {
	keys := orderedMapWorkloadKeys()
	var wantChecksum int64
	for index, spec := range orderedMapSpecs {
		t.Run(spec.name, func(t *testing.T) {
			tree := spec.new()
			gotChecksum := runOrderedMapWorkload(tree, keys)
			if gotChecksum != 58740736 {
				t.Fatalf("workload checksum = %d, want 58740736", gotChecksum)
			}
			if tree.Len() != orderedMapWorkloadSize/2 {
				t.Fatalf("Len() = %d, want %d", tree.Len(), orderedMapWorkloadSize/2)
			}
			for keyIndex, key := range keys {
				if keyIndex%2 == 0 {
					if _, ok := tree.Get(key); ok {
						t.Fatalf("deleted key %d remains", key)
					}
					continue
				}
				if got, ok := tree.Get(key); !ok || got != int64(keyIndex*7) {
					t.Fatalf("Get(%d) = %d, %v; want %d, true", key, got, ok, keyIndex*7)
				}
			}
			if index == 0 {
				wantChecksum = gotChecksum
			} else if gotChecksum != wantChecksum {
				t.Fatalf("workload checksum = %d, want %d", gotChecksum, wantChecksum)
			}
		})
	}
}

func BenchmarkOrderedMapComparison(b *testing.B) {
	keys := orderedMapWorkloadKeys()
	for _, spec := range orderedMapSpecs {
		b.Run(spec.name, func(b *testing.B) {
			b.ReportAllocs()
			var checksum int64
			for iteration := 0; iteration < b.N; iteration++ {
				checksum += runOrderedMapWorkload(spec.new(), keys)
			}
			orderedMapChecksumSink = checksum
		})
	}
}
