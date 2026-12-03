package stringindex

import (
	"math/rand"
	"sort"
	"strings"
	"testing"
)

func TestARTPathCompressionPrefixAndBinaryKeys(t *testing.T) {
	var tree ART[int]
	for key, value := range map[string]int{
		"": 1,
		"car": 2,
		"cart": 3,
		"cat": 4,
		"café": 5,
		"\x00": 6,
		"\x00\xff": 7,
		"\x00\x00": 8,
	} {
		if tree.Set(key, value) {
			t.Fatalf("Set(%q) unexpectedly replaced a key", key)
		}
	}
	if got, ok := tree.Get("car"); !ok || got != 2 {
		t.Fatalf("Get(car) = %d, %v", got, ok)
	}
	if got, ok := tree.Get("\x00\xff"); !ok || got != 7 {
		t.Fatalf("Get(binary key) = %d, %v", got, ok)
	}
	if !tree.Set("car", 20) || tree.Len() != 8 {
		t.Fatal("replacement changed the key count")
	}
	if got, ok := tree.Get("car"); !ok || got != 20 {
		t.Fatalf("updated value = %d, %v", got, ok)
	}
	if got := artEntryKeys(tree.Prefix("ca")); !equalStrings(got, []string{"café", "car", "cart", "cat"}) {
		t.Fatalf("Prefix(ca) = %q", got)
	}
	if got := artEntryKeys(tree.Prefix("\x00")); !equalStrings(got, []string{"\x00", "\x00\x00", "\x00\xff"}) {
		t.Fatalf("Prefix(binary) = %q", got)
	}
	if tree.PrefixCount("ca") != 4 || tree.PrefixCount("missing") != 0 || tree.PrefixCount("") != 8 {
		t.Fatalf("prefix counts are wrong: %d %d %d", tree.PrefixCount("ca"), tree.PrefixCount("missing"), tree.PrefixCount(""))
	}
	if !tree.Delete("car") || !tree.Delete("cart") || tree.Delete("car") {
		t.Fatal("delete behavior mismatch")
	}
	if got, ok := tree.Get("cat"); !ok || got != 4 {
		t.Fatalf("compressed sibling lost after delete: %d, %v", got, ok)
	}
	assertARTEntries(t, &tree, map[string]int{"": 1, "cat": 4, "café": 5, "\x00": 6, "\x00\x00": 8, "\x00\xff": 7})
}

func TestARTAgainstMapAndRanges(t *testing.T) {
	var tree ART[int]
	want := make(map[string]int)
	rng := rand.New(rand.NewSource(3321))
	for step := 0; step < 2600; step++ {
		key := randomARTKey(rng)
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
			t.Fatalf("len = %d, want %d at step %d", tree.Len(), len(want), step)
		}
		keys := make([]string, 0, len(want))
		for candidate := range want {
			keys = append(keys, candidate)
		}
		sort.Strings(keys)
		entries := tree.Entries()
		if len(entries) != len(keys) {
			t.Fatalf("entry count = %d, want %d", len(entries), len(keys))
		}
		for i, candidate := range keys {
			if entries[i].Key != candidate || entries[i].Value != want[candidate] {
				t.Fatalf("entry[%d] = %+v, want %q:%d", i, entries[i], candidate, want[candidate])
			}
		}
		for _, bounds := range [][2]string{{"", "\x40"}, {"\x20", "\x80"}, {"a", "c"}, {"\xff", "\xff\xff"}} {
			got := tree.Range(bounds[0], bounds[1])
			var wantRange []string
			for _, candidate := range keys {
				if candidate >= bounds[0] && candidate < bounds[1] {
					wantRange = append(wantRange, candidate)
				}
			}
			if gotKeys := artEntryKeys(got); !equalStrings(gotKeys, wantRange) {
				t.Fatalf("Range(%q, %q) = %q, want %q", bounds[0], bounds[1], gotKeys, wantRange)
			}
		}
		prefix := key[:len(key)/2]
		var wantPrefix []string
		for _, candidate := range keys {
			if strings.HasPrefix(candidate, prefix) {
				wantPrefix = append(wantPrefix, candidate)
			}
		}
		if got := artEntryKeys(tree.Prefix(prefix)); !equalStrings(got, wantPrefix) || tree.PrefixCount(prefix) != len(wantPrefix) {
			t.Fatalf("Prefix(%q) = %q, count %d; want %q", prefix, got, tree.PrefixCount(prefix), wantPrefix)
		}
		checkART[int](t, tree.root)
	}
}

func TestARTAdaptiveNodesGrowAndShrink(t *testing.T) {
	var tree ART[int]
	for i := 0; i < 256; i++ {
		if tree.Set(string([]byte{byte(i), 1}), i) {
			t.Fatalf("insert %d unexpectedly replaced", i)
		}
	}
	if _, ok := tree.root.(*artNode256[int]); !ok {
		t.Fatalf("root type = %T after 256 branches, want Node256", tree.root)
	}
	for i := 0; i < 208; i++ {
		if !tree.Delete(string([]byte{byte(i), 1})) {
			t.Fatalf("delete %d failed", i)
		}
	}
	if _, ok := tree.root.(*artNode48[int]); !ok {
		t.Fatalf("root type = %T at 48 branches, want Node48", tree.root)
	}
	for i := 208; i < 240; i++ {
		tree.Delete(string([]byte{byte(i), 1}))
	}
	if _, ok := tree.root.(*artNode16[int]); !ok {
		t.Fatalf("root type = %T at 16 branches, want Node16", tree.root)
	}
	for i := 240; i < 252; i++ {
		tree.Delete(string([]byte{byte(i), 1}))
	}
	if _, ok := tree.root.(*artNode4[int]); !ok {
		t.Fatalf("root type = %T at 4 branches, want Node4", tree.root)
	}
	if tree.Len() != 4 {
		t.Fatalf("len = %d, want 4", tree.Len())
	}
	checkART[int](t, tree.root)
}

func assertARTEntries(t *testing.T, tree *ART[int], want map[string]int) {
	t.Helper()
	entries := tree.Entries()
	if len(entries) != len(want) {
		t.Fatalf("entries = %d, want %d", len(entries), len(want))
	}
	for _, entry := range entries {
		if want[entry.Key] != entry.Value {
			t.Fatalf("entry = %+v, want value %d", entry, want[entry.Key])
		}
	}
}

func artEntryKeys[V any](entries []Entry[V]) []string {
	keys := make([]string, len(entries))
	for i := range entries {
		keys[i] = entries[i].Key
	}
	return keys
}

func equalStrings(a, b []string) bool {
	if len(a) != len(b) {
		return false
	}
	for i := range a {
		if a[i] != b[i] {
			return false
		}
	}
	return true
}

func randomARTKey(rng *rand.Rand) string {
	key := make([]byte, rng.Intn(14))
	for i := range key {
		key[i] = byte(rng.Intn(256))
	}
	return string(key)
}

func checkART[V any](t *testing.T, node artNode[V]) int {
	t.Helper()
	if node == nil {
		return 0
	}
	inner, ok := node.(artInner[V])
	if !ok {
		return 1
	}
	children, leaves := 0, 0
	var previous byte
	first := true
	inner.eachChild(func(edge byte, child artNode[V]) {
		if !first && edge <= previous {
			t.Fatalf("ART children are not byte ordered: %d after %d", edge, previous)
		}
		first, previous = false, edge
		children++
		leaves += checkART[V](t, child)
	})
	if children != inner.headerPtr().count {
		t.Fatalf("ART child count = %d, header has %d", children, inner.headerPtr().count)
	}
	if inner.headerPtr().terminal != nil {
		leaves++
	}
	return leaves
}
