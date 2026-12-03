package stringindex

import (
	"math/rand"
	"sort"
	"strings"
	"testing"
)

func TestHATTrieBurstsBucketsAndMaintainsPrefixOrder(t *testing.T) {
	tree, err := NewHATTrie[int](3)
	if err != nil {
		t.Fatal(err)
	}
	entries := []Entry[int]{
		{Key: "", Value: 0},
		{Key: "a", Value: 1},
		{Key: "aa", Value: 2},
		{Key: "aaa", Value: 3},
		{Key: "ab", Value: 4},
		{Key: "b", Value: 5},
		{Key: "car", Value: 6},
		{Key: "cart", Value: 7},
		{Key: "cat", Value: 8},
		{Key: "café", Value: 9},
	}
	for _, entry := range entries {
		if tree.Set(entry.Key, entry.Value) {
			t.Fatalf("Set(%q) unexpectedly replaced", entry.Key)
		}
	}
	if tree.Len() != len(entries) {
		t.Fatalf("Len() = %d, want %d", tree.Len(), len(entries))
	}
	if !tree.Set("cart", 70) {
		t.Fatal("Set(cart) did not report replacement")
	}
	if value, ok := tree.Get("cart"); !ok || value != 70 {
		t.Fatalf("Get(cart) = %d, %v", value, ok)
	}
	for _, prefix := range []string{"", "a", "aa", "car", "cart", "c", "missing", "café"} {
		got := tree.Prefix(prefix)
		want := make([]string, 0)
		for _, entry := range entries {
			if strings.HasPrefix(entry.Key, prefix) {
				want = append(want, entry.Key)
			}
		}
		sort.Strings(want)
		if tree.PrefixCount(prefix) != len(want) || len(got) != len(want) {
			t.Fatalf("prefix %q: PrefixCount=%d entries=%d want=%d", prefix, tree.PrefixCount(prefix), len(got), len(want))
		}
		for i, entry := range got {
			if entry.Key != want[i] {
				t.Fatalf("Prefix(%q)[%d] = %q, want %q", prefix, i, entry.Key, want[i])
			}
			if value, ok := tree.Get(entry.Key); !ok || value != entry.Value {
				t.Fatalf("Get(%q) = %d, %v; entry value %d", entry.Key, value, ok, entry.Value)
			}
		}
	}
	for _, key := range []string{"aa", "cart", "", "café", "unknown"} {
		want := key != "unknown"
		if got := tree.Delete(key); got != want {
			t.Fatalf("Delete(%q) = %v, want %v", key, got, want)
		}
		if tree.Delete(key) {
			t.Fatalf("second Delete(%q) = true", key)
		}
	}
	if tree.Len() != len(entries)-4 {
		t.Fatalf("Len after deletion = %d, want %d", tree.Len(), len(entries)-4)
	}
}

func TestHATTrieMatchesMapUnderRandomUpdates(t *testing.T) {
	tree, err := NewHATTrie[int](7)
	if err != nil {
		t.Fatal(err)
	}
	want := make(map[string]int)
	rng := rand.New(rand.NewSource(2007))
	for step := 0; step < 3000; step++ {
		length := rng.Intn(12)
		keyBytes := make([]byte, length)
		for i := range keyBytes {
			keyBytes[i] = []byte{0, 'a', 'b', 'c', 0xff}[rng.Intn(5)]
		}
		key := string(keyBytes)
		switch rng.Intn(3) {
		case 0:
			_, existed := want[key]
			if got := tree.Delete(key); got != existed {
				t.Fatalf("step %d Delete(%q) = %v, existed %v", step, key, got, existed)
			}
			delete(want, key)
		default:
			_, existed := want[key]
			value := step*17 - 3
			if got := tree.Set(key, value); got != existed {
				t.Fatalf("step %d Set(%q) replaced = %v, existed %v", step, key, got, existed)
			}
			want[key] = value
		}
		if tree.Len() != len(want) {
			t.Fatalf("step %d Len() = %d, want %d", step, tree.Len(), len(want))
		}
		for _, query := range []string{key, key[:len(key)/2], ""} {
			got := tree.Prefix(query)
			wantKeys := make([]string, 0)
			for candidate := range want {
				if strings.HasPrefix(candidate, query) {
					wantKeys = append(wantKeys, candidate)
				}
			}
			sort.Strings(wantKeys)
			if len(got) != len(wantKeys) || tree.PrefixCount(query) != len(wantKeys) {
				t.Fatalf("step %d Prefix(%q) count = %d/%d, want %d", step, query, len(got), tree.PrefixCount(query), len(wantKeys))
			}
			for i, entry := range got {
				wantValue := want[wantKeys[i]]
				if entry.Key != wantKeys[i] || entry.Value != wantValue {
					gotValue, _ := tree.Get(entry.Key)
					t.Fatalf("step %d Prefix(%q)[%d] = %+v, want key %q value %d; Get=%d", step, query, i, entry, wantKeys[i], wantValue, gotValue)
				}
			}
		}
	}
}

func TestHATTrieRejectsInvalidBucketLimits(t *testing.T) {
	for _, limit := range []int{-1, 0, 33, 64} {
		if _, err := NewHATTrie[int](limit); err == nil {
			t.Fatalf("NewHATTrie(%d) accepted", limit)
		}
	}
}
