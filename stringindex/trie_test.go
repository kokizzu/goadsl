package stringindex

import (
	"math/rand"
	"sort"
	"strings"
	"testing"
)

func TestTriePrefixesAndEmptyKey(t *testing.T) {
	var trie Trie[int]
	for key, value := range map[string]int{"": 1, "car": 2, "cart": 3, "cat": 4, "dog": 5, "café": 6} {
		trie.Set(key, value)
	}
	if got, ok := trie.Get(""); !ok || got != 1 {
		t.Fatalf("empty key = %d, %v", got, ok)
	}
	want := []string{"café", "car", "cart", "cat"}
	got := trie.Prefix("ca")
	keys := make([]string, len(got))
	for i := range got {
		keys[i] = got[i].Key
	}
	if !sort.StringsAreSorted(keys) || strings.Join(keys, "|") != strings.Join(want, "|") {
		t.Fatalf("Prefix(ca) = %v", keys)
	}
	if trie.PrefixCount("ca") != 4 || trie.PrefixCount("missing") != 0 {
		t.Fatalf("prefix counts = %d, %d", trie.PrefixCount("ca"), trie.PrefixCount("missing"))
	}
	if !trie.Delete("car") || trie.Delete("car") || trie.Len() != 5 {
		t.Fatal("delete or length mismatch")
	}
	if got, ok := trie.Get("cart"); !ok || got != 3 {
		t.Fatalf("deleting prefix removed child: %d, %v", got, ok)
	}
	if !trie.Delete("cart") || trie.Set("cab", 7) || trie.PrefixCount("ca") != 3 {
		t.Fatal("pruned trie nodes were not safely reused")
	}
	if got, ok := trie.Get("cab"); !ok || got != 7 {
		t.Fatalf("reused node value = %d, %v", got, ok)
	}
}

func TestTrieAgainstMap(t *testing.T) {
	var trie Trie[int]
	want := make(map[string]int)
	rng := rand.New(rand.NewSource(541))
	for step := 0; step < 1500; step++ {
		key := randomWord(rng)
		if rng.Intn(4) == 0 {
			_, existed := want[key]
			if got := trie.Delete(key); got != existed {
				t.Fatalf("Delete(%q) = %v, existed %v", key, got, existed)
			}
			delete(want, key)
		} else {
			_, existed := want[key]
			if got := trie.Set(key, step); got != existed {
				t.Fatalf("Set(%q) replaced = %v, existed %v", key, got, existed)
			}
			want[key] = step
		}
		if trie.Len() != len(want) {
			t.Fatalf("len = %d, want %d", trie.Len(), len(want))
		}
		prefix := key[:len(key)/2]
		var wantPrefix []string
		for candidate := range want {
			if strings.HasPrefix(candidate, prefix) {
				wantPrefix = append(wantPrefix, candidate)
			}
		}
		sort.Strings(wantPrefix)
		gotEntries := trie.Prefix(prefix)
		if len(gotEntries) != len(wantPrefix) || trie.PrefixCount(prefix) != len(wantPrefix) {
			t.Fatalf("prefix %q count = %d/%d, want %d", prefix, len(gotEntries), trie.PrefixCount(prefix), len(wantPrefix))
		}
		for i, candidate := range wantPrefix {
			if gotEntries[i].Key != candidate || gotEntries[i].Value != want[candidate] {
				t.Fatalf("prefix entry %d = %+v, want %q:%d", i, gotEntries[i], candidate, want[candidate])
			}
		}
	}
}

func randomWord(rng *rand.Rand) string {
	n := rng.Intn(9)
	word := make([]byte, n)
	for i := range word {
		word[i] = byte('a' + rng.Intn(5))
	}
	return string(word)
}
