package skiplist

import (
	"math/rand"
	"sort"
	"testing"
)

func TestSkipListAgainstMap(t *testing.T) {
	list := New[int, int](func(a, b int) bool { return a < b }, 29)
	want := make(map[int]int)
	rng := rand.New(rand.NewSource(291))
	for step := 0; step < 2000; step++ {
		key := rng.Intn(300) - 150
		if rng.Intn(4) == 0 {
			_, existed := want[key]
			if got := list.Delete(key); got != existed {
				t.Fatalf("Delete(%d) = %v, existed %v", key, got, existed)
			}
			delete(want, key)
		} else {
			_, existed := want[key]
			if got := list.Set(key, step); got != existed {
				t.Fatalf("Set(%d) replaced = %v, existed %v", key, got, existed)
			}
			want[key] = step
		}
		if list.Len() != len(want) {
			t.Fatalf("len = %d, want %d", list.Len(), len(want))
		}
		keys := make([]int, 0, len(want))
		for key := range want {
			keys = append(keys, key)
		}
		sort.Ints(keys)
		entries := list.Entries()
		if len(entries) != len(keys) {
			t.Fatalf("entry count = %d, want %d", len(entries), len(keys))
		}
		for i, key := range keys {
			if entries[i] != (Entry[int, int]{Key: key, Value: want[key]}) {
				t.Fatalf("entry[%d] = %+v, want %d:%d", i, entries[i], key, want[key])
			}
			if got, ok := list.Get(key); !ok || got != want[key] {
				t.Fatalf("Get(%d) = %d, %v; want %d", key, got, ok, want[key])
			}
		}
	}
}
