package stringindex

import (
	"math/rand"
	"sort"
	"strings"
	"testing"
)

func TestRadixTreeSplitsCompressionAndPrefixes(t *testing.T) {
	var tree RadixTree[int]
	for key, value := range map[string]int{"": 1, "car": 2, "cart": 3, "cat": 4, "café": 5, "dog": 6} {
		tree.Set(key, value)
	}
	if got, ok := tree.Get("car"); !ok || got != 2 {
		t.Fatalf("Get(car) = %d, %v", got, ok)
	}
	want := []string{"café", "car", "cart", "cat"}
	entries := tree.Prefix("ca")
	keys := make([]string, len(entries))
	for i, entry := range entries {
		keys[i] = entry.Key
	}
	if !sort.StringsAreSorted(keys) || strings.Join(keys, "|") != strings.Join(want, "|") || tree.PrefixCount("ca") != 4 {
		t.Fatalf("Prefix(ca) = %v, count %d", keys, tree.PrefixCount("ca"))
	}
	if !tree.Delete("car") || !tree.Delete("cart") || tree.Delete("car") {
		t.Fatal("delete behavior mismatch")
	}
	if got, ok := tree.Get("cat"); !ok || got != 4 {
		t.Fatalf("compressed sibling lost after delete: %d, %v", got, ok)
	}
	if tree.Set("cab", 7) || tree.Set("cater", 8) || tree.PrefixCount("ca") != 4 {
		t.Fatal("insert after edge compression failed")
	}
}

func TestRadixTreeAgainstMap(t *testing.T) {
	var tree RadixTree[int]
	want := make(map[string]int)
	rng := rand.New(rand.NewSource(654))
	for step := 0; step < 1800; step++ {
		key := randomWord(rng)
		if rng.Intn(4) == 0 {
			_, existed := want[key]
			if got := tree.Delete(key); got != existed {
				t.Fatalf("Delete(%q) = %v, existed %v", key, got, existed)
			}
			delete(want, key)
		} else {
			_, existed := want[key]
			if got := tree.Set(key, step); got != existed {
				t.Fatalf("Set(%q) replaced = %v, existed %v", key, got, existed)
			}
			want[key] = step
		}
		if tree.Len() != len(want) {
			t.Fatalf("len = %d, want %d", tree.Len(), len(want))
		}
		prefix := key[:len(key)/2]
		var wantPrefix []string
		for candidate := range want {
			if strings.HasPrefix(candidate, prefix) {
				wantPrefix = append(wantPrefix, candidate)
			}
		}
		sort.Strings(wantPrefix)
		entries := tree.Prefix(prefix)
		if len(entries) != len(wantPrefix) || tree.PrefixCount(prefix) != len(wantPrefix) {
			t.Fatalf("prefix %q count = %d/%d, want %d", prefix, len(entries), tree.PrefixCount(prefix), len(wantPrefix))
		}
		for i, candidate := range wantPrefix {
			if entries[i].Key != candidate || entries[i].Value != want[candidate] {
				t.Fatalf("entry[%d] = %+v, want %q:%d", i, entries[i], candidate, want[candidate])
			}
		}
	}
}
