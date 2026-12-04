package hashmap

import (
	"math/rand"
	"testing"
)

func TestCuckooMapRandomizedAgainstMap(t *testing.T) {
	table := NewCuckooMap[int, int](cuckooHash1, cuckooHash2, func(a, b int) bool { return a == b })
	want := make(map[int]int)
	rng := rand.New(rand.NewSource(43117))
	for step := 0; step < 3000; step++ {
		key := rng.Intn(500) - 250
		if rng.Intn(3) == 0 {
			_, existed := want[key]
			if got := table.Delete(key); got != existed {
				t.Fatalf("Delete(%d) = %v, existed %v", key, got, existed)
			}
			delete(want, key)
		} else {
			_, existed := want[key]
			value := step*23 - key
			if got := table.Set(key, value); got != existed {
				t.Fatalf("Set(%d) replaced = %v, existed %v", key, got, existed)
			}
			want[key] = value
		}
		if table.Len() != len(want) {
			t.Fatalf("len = %d, want %d", table.Len(), len(want))
		}
		for key, value := range want {
			if got, ok := table.Get(key); !ok || got != value {
				t.Fatalf("Get(%d) = %d, %v; want %d, true", key, got, ok, value)
			}
		}
		if _, found := table.Get(key + 10000); found {
			t.Fatalf("Get(%d) unexpectedly found an absent key", key+10000)
		}
		checkCuckooMap(t, table)
	}
}

func TestCuckooMapExactCollisionStashAndClear(t *testing.T) {
	constant := func(int) uint64 { return 5 }
	table := NewCuckooMap[int, int](constant, constant, func(a, b int) bool { return a == b })
	for key := 0; key < 40; key++ {
		if table.Set(key, key*11) {
			t.Fatalf("Set(%d) unexpectedly replaced an entry", key)
		}
	}
	if table.Capacity() != 16 {
		t.Fatalf("capacity = %d, want 16 when only two candidates are occupied", table.Capacity())
	}
	if len(table.stash) != 38 {
		t.Fatalf("stash size = %d, want 38", len(table.stash))
	}
	if !table.Set(17, -17) {
		t.Fatal("Set(17) did not report replacement from the stash")
	}
	if got, ok := table.Get(17); !ok || got != -17 {
		t.Fatalf("Get(17) = %d, %v; want -17, true", got, ok)
	}
	if !table.Delete(17) || table.Delete(17) {
		t.Fatal("Delete(17) did not remove exactly one stashed entry")
	}
	if !table.Delete(0) || table.occupied != 2 || len(table.stash) != 36 {
		t.Fatalf("Delete(0) did not refill its freed slot: occupied=%d stash=%d", table.occupied, len(table.stash))
	}
	for key := 0; key < 40; key++ {
		if key == 0 || key == 17 {
			continue
		}
		if got, ok := table.Get(key); !ok || got != key*11 {
			t.Fatalf("Get(%d) = %d, %v", key, got, ok)
		}
	}
	checkCuckooMap(t, table)
	table.Clear()
	if table.Len() != 0 || table.Capacity() != 16 || len(table.stash) != 0 {
		t.Fatalf("Clear left len=%d capacity=%d stash=%d", table.Len(), table.Capacity(), len(table.stash))
	}
}

func TestCuckooMapRejectsMissingFunctions(t *testing.T) {
	defer func() {
		if recover() == nil {
			t.Fatal("constructor accepted a missing hash function")
		}
	}()
	NewCuckooMap[int, int](nil, cuckooHash2, func(a, b int) bool { return a == b })
}

func checkCuckooMap[K, V any](t *testing.T, table *CuckooMap[K, V]) {
	t.Helper()
	occupied := 0
	for index, entry := range table.tables[0] {
		if !entry.used {
			continue
		}
		occupied++
		if int(entry.hash1&uint64(len(table.tables[0])-1)) != index {
			t.Fatalf("table 1 slot %d is not a candidate slot", index)
		}
		if _, found := table.Get(entry.key); !found {
			t.Fatalf("stored table 1 key at slot %d is not searchable", index)
		}
	}
	for index, entry := range table.tables[1] {
		if !entry.used {
			continue
		}
		occupied++
		if int(entry.hash2&uint64(len(table.tables[1])-1)) != index {
			t.Fatalf("table 2 slot %d is not a candidate slot", index)
		}
		if _, found := table.Get(entry.key); !found {
			t.Fatalf("stored table 2 key at slot %d is not searchable", index)
		}
	}
	for _, entry := range table.stash {
		if _, found := table.Get(entry.key); !found {
			t.Fatal("stored stash key is not searchable")
		}
	}
	if occupied != table.occupied {
		t.Fatalf("occupied slots = %d, recorded %d", occupied, table.occupied)
	}
	if occupied+len(table.stash) != table.size {
		t.Fatalf("occupied plus stash = %d, recorded size %d", occupied+len(table.stash), table.size)
	}
}

func cuckooHash1(value int) uint64 { return hashInt(value) }

func cuckooHash2(value int) uint64 { return hashInt(value ^ 0x5bd1e995) }
