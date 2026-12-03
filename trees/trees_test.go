package trees

import (
	"math/rand"
	"reflect"
	"sort"
	"testing"
)

func TestBSTAgainstMap(t *testing.T) {
	tree := NewBST[int, int](func(a, b int) bool { return a < b })
	want := make(map[int]int)
	rng := rand.New(rand.NewSource(771))
	for step := 0; step < 1500; step++ {
		key := rng.Intn(200) - 100
		if rng.Intn(3) == 0 {
			_, existed := want[key]
			if got := tree.Delete(key); got != existed {
				t.Fatalf("Delete(%d) = %v, existed %v", key, got, existed)
			}
			delete(want, key)
		} else {
			_, existed := want[key]
			if got := tree.Set(key, step); got != existed {
				t.Fatalf("Set(%d) replaced = %v, existed %v", key, got, existed)
			}
			want[key] = step
		}
		if tree.Len() != len(want) {
			t.Fatalf("len = %d, want %d", tree.Len(), len(want))
		}
		keys := make([]int, 0, len(want))
		for key := range want {
			keys = append(keys, key)
		}
		sort.Ints(keys)
		entries := tree.InOrder()
		if len(entries) != len(keys) {
			t.Fatalf("entry count = %d, want %d", len(entries), len(keys))
		}
		for i, key := range keys {
			if entries[i] != (Entry[int, int]{Key: key, Value: want[key]}) {
				t.Fatalf("entry[%d] = %+v, want key %d value %d", i, entries[i], key, want[key])
			}
			if got, ok := tree.Get(key); !ok || got != want[key] {
				t.Fatalf("Get(%d) = %d, %v; want %d", key, got, ok, want[key])
			}
		}
	}
}

func TestSplayTreeMutationsMaintainOrderAndParents(t *testing.T) {
	tree := NewSplayTree[int, string](func(a, b int) bool { return a < b })
	want := make(map[int]string)
	rng := rand.New(rand.NewSource(902))
	for step := 0; step < 1200; step++ {
		key := rng.Intn(160) - 80
		if rng.Intn(3) == 0 {
			_, existed := want[key]
			if got := tree.Delete(key); got != existed {
				t.Fatalf("Delete(%d) = %v, existed %v", key, got, existed)
			}
			delete(want, key)
		} else {
			_, existed := want[key]
			value := string(rune(step + 1))
			if got := tree.Set(key, value); got != existed {
				t.Fatalf("Set(%d) replaced = %v, existed %v", key, got, existed)
			}
			want[key] = value
		}
		if tree.Len() != len(want) {
			t.Fatalf("len = %d, want %d", tree.Len(), len(want))
		}
		keys := make([]int, 0, len(want))
		for key := range want {
			keys = append(keys, key)
		}
		sort.Ints(keys)
		entries := tree.InOrder()
		gotKeys := make([]int, len(entries))
		for i, entry := range entries {
			gotKeys[i] = entry.Key
			if entry.Value != want[entry.Key] {
				t.Fatalf("entry %d value = %q, want %q", entry.Key, entry.Value, want[entry.Key])
			}
		}
		if !reflect.DeepEqual(gotKeys, keys) {
			t.Fatalf("in-order keys = %v, want %v", gotKeys, keys)
		}
		if len(keys) != 0 {
			key := keys[rng.Intn(len(keys))]
			if got, ok := tree.Get(key); !ok || got != want[key] || tree.root.key != key {
				t.Fatalf("Get(%d) = %q, %v; root %v", key, got, ok, tree.root.key)
			}
		}
		checkSplayLinks(t, tree.root, nil)
	}
}

func checkSplayLinks(t *testing.T, node, parent *splayNode[int, string]) {
	t.Helper()
	if node == nil {
		return
	}
	if node.parent != parent {
		t.Fatalf("node %d parent link is inconsistent", node.key)
	}
	checkSplayLinks(t, node.left, node)
	checkSplayLinks(t, node.right, node)
}
