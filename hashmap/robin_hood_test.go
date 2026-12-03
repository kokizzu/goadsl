package hashmap

import (
	"math/rand"
	"testing"
)

func TestRobinHoodMapRandomizedAgainstMap(t *testing.T) {
	table := NewRobinHoodMap[int, int](hashInt, func(a, b int) bool { return a == b })
	want := make(map[int]int)
	rng := rand.New(rand.NewSource(6509))
	for step := 0; step < 3000; step++ {
		key := rng.Intn(400) - 200
		if rng.Intn(3) == 0 {
			_, existed := want[key]
			if got := table.Delete(key); got != existed {
				t.Fatalf("Delete(%d) = %v, existed %v", key, got, existed)
			}
			delete(want, key)
		} else {
			_, existed := want[key]
			value := step*17 - key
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
		checkRobinHood(t, table)
	}
}

func TestRobinHoodMapCollisionWraparoundAndClear(t *testing.T) {
	table := NewRobinHoodMap[int, string](func(int) uint64 { return ^uint64(0) }, func(a, b int) bool { return a == b })
	for key := 0; key < 40; key++ {
		if table.Set(key, string(rune('a'+key))) {
			t.Fatalf("Set(%d) unexpectedly replaced an entry", key)
		}
	}
	if table.Capacity() < 64 {
		t.Fatalf("capacity = %d, want at least 64", table.Capacity())
	}
	for key := 0; key < 40; key += 2 {
		if !table.Delete(key) {
			t.Fatalf("Delete(%d) failed", key)
		}
	}
	for key := 1; key < 40; key += 2 {
		if got, ok := table.Get(key); !ok || got != string(rune('a'+key)) {
			t.Fatalf("Get(%d) = %q, %v", key, got, ok)
		}
	}
	checkRobinHood(t, table)
	table.Clear()
	if table.Len() != 0 || table.Capacity() < 64 {
		t.Fatalf("Clear left len=%d capacity=%d", table.Len(), table.Capacity())
	}
}

func TestRobinHoodMapRejectsMissingFunctions(t *testing.T) {
	defer func() {
		if recover() == nil {
			t.Fatal("constructor accepted missing hash/equality functions")
		}
	}()
	NewRobinHoodMap[int, int](nil, func(a, b int) bool { return a == b })
}

func checkRobinHood[K, V any](t *testing.T, table *RobinHoodMap[K, V]) {
	t.Helper()
	used := 0
	mask := len(table.slots) - 1
	for index, entry := range table.slots {
		if !entry.used {
			continue
		}
		used++
		home := int(entry.hash & uint64(mask))
		if distance := (index - home + len(table.slots)) & mask; distance != entry.distance {
			t.Fatalf("slot %d probe distance = %d, want %d", index, entry.distance, distance)
		}
		if _, found := table.find(entry.key, entry.hash); !found {
			t.Fatalf("stored key at slot %d is not searchable", index)
		}
	}
	if used != table.size {
		t.Fatalf("occupied slots = %d, recorded size = %d", used, table.size)
	}
}

func hashInt(value int) uint64 {
	x := uint64(value)
	x ^= x >> 33
	x *= 0xff51afd7ed558ccd
	x ^= x >> 33
	x *= 0xc4ceb9fe1a85ec53
	return x ^ (x >> 33)
}
