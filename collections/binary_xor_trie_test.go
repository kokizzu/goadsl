package collections

import (
	"math/rand"
	"slices"
	"testing"
)

func TestBinaryXORTrieMultisetQueries(t *testing.T) {
	trie, err := NewBinaryXORTrie(8)
	if err != nil {
		t.Fatal(err)
	}
	values := []uint64{0, 3, 3, 7, 128, 255}
	for _, value := range values {
		if !trie.Insert(value) {
			t.Fatalf("Insert(%d) failed", value)
		}
	}
	if trie.Len() != uint64(len(values)) || trie.Count(3) != 2 {
		t.Fatalf("length/count=%d/%d", trie.Len(), trie.Count(3))
	}
	ordered := append([]uint64(nil), values...)
	slices.Sort(ordered)
	for index, want := range ordered {
		if got, ok := trie.Kth(uint64(index)); !ok || got != want {
			t.Fatalf("Kth(%d)=(%d,%t), want %d", index, got, ok, want)
		}
	}
	if _, ok := trie.Kth(trie.Len()); ok {
		t.Fatal("Kth accepted a rank equal to Len")
	}
	for _, query := range []uint64{0, 1, 42, 255} {
		wantMinValue, wantMinXOR := bruteXORMatch(values, query, false)
		gotValue, gotXOR, ok := trie.MinXOR(query)
		if !ok || gotValue != wantMinValue || gotXOR != wantMinXOR {
			t.Fatalf("MinXOR(%d)=(%d,%d,%t), want (%d,%d)", query, gotValue, gotXOR, ok, wantMinValue, wantMinXOR)
		}
		wantMaxValue, wantMaxXOR := bruteXORMatch(values, query, true)
		gotValue, gotXOR, ok = trie.MaxXOR(query)
		if !ok || gotValue != wantMaxValue || gotXOR != wantMaxXOR {
			t.Fatalf("MaxXOR(%d)=(%d,%d,%t), want (%d,%d)", query, gotValue, gotXOR, ok, wantMaxValue, wantMaxXOR)
		}
	}
	if trie.Insert(256) || trie.Count(256) != 0 {
		t.Fatal("8-bit trie accepted an out-of-range value")
	}
}

func TestBinaryXORTrieUpdatesMatchMultisetModel(t *testing.T) {
	trie, err := NewBinaryXORTrie(8)
	if err != nil {
		t.Fatal(err)
	}
	model := make(map[uint64]uint64)
	rng := rand.New(rand.NewSource(120424))
	for step := 0; step < 3000; step++ {
		value := uint64(rng.Intn(256))
		if rng.Intn(3) != 0 {
			if !trie.Insert(value) {
				t.Fatalf("step %d: Insert(%d) failed", step, value)
			}
			model[value]++
		} else {
			removed := trie.Remove(value)
			if model[value] == 0 {
				if removed {
					t.Fatalf("step %d: Remove(%d) succeeded for absent value", step, value)
				}
			} else {
				if !removed {
					t.Fatalf("step %d: Remove(%d) failed for present value", step, value)
				}
				model[value]--
				if model[value] == 0 {
					delete(model, value)
				}
			}
		}
		var total uint64
		ordered := make([]uint64, 0)
		for item, count := range model {
			total += count
			for range count {
				ordered = append(ordered, item)
			}
			if got := trie.Count(item); got != count {
				t.Fatalf("step %d: Count(%d)=%d, want %d", step, item, got, count)
			}
		}
		if trie.Len() != total {
			t.Fatalf("step %d: Len()=%d, want %d", step, trie.Len(), total)
		}
		if step%25 == 0 && len(ordered) > 0 {
			slices.Sort(ordered)
			for _, query := range []uint64{uint64(rng.Intn(256)), uint64(rng.Intn(256))} {
				wantMinValue, wantMinXOR := bruteXORMatch(ordered, query, false)
				gotValue, gotXOR, ok := trie.MinXOR(query)
				if !ok || gotValue != wantMinValue || gotXOR != wantMinXOR {
					t.Fatalf("step %d: MinXOR(%d)=(%d,%d,%t), want (%d,%d)", step, query, gotValue, gotXOR, ok, wantMinValue, wantMinXOR)
				}
				wantMaxValue, wantMaxXOR := bruteXORMatch(ordered, query, true)
				gotValue, gotXOR, ok = trie.MaxXOR(query)
				if !ok || gotValue != wantMaxValue || gotXOR != wantMaxXOR {
					t.Fatalf("step %d: MaxXOR(%d)=(%d,%d,%t), want (%d,%d)", step, query, gotValue, gotXOR, ok, wantMaxValue, wantMaxXOR)
				}
			}
		}
	}
}

func TestBinaryXORTriePrunesAndReusesNodes(t *testing.T) {
	trie, err := NewBinaryXORTrie(16)
	if err != nil {
		t.Fatal(err)
	}
	for value := uint64(0); value < 1000; value++ {
		if !trie.Insert(value) || !trie.Remove(value) {
			t.Fatalf("Insert/Remove(%d) failed", value)
		}
		if trie.Len() != 0 || len(trie.nodes) > 17 {
			t.Fatalf("after value %d: len=%d allocated nodes=%d", value, trie.Len(), len(trie.nodes))
		}
	}
	if _, _, ok := trie.MinXOR(0); ok {
		t.Fatal("empty trie returned a minimum XOR")
	}
	trie.Clear()
	if trie.Len() != 0 || len(trie.nodes) != 1 {
		t.Fatal("Clear did not reset the root")
	}
}

func TestBinaryXORTrieRejectsInvalidWidthAndQueries(t *testing.T) {
	for _, bits := range []int{0, 65, -1} {
		if _, err := NewBinaryXORTrie(bits); err == nil {
			t.Fatalf("accepted bit width %d", bits)
		}
	}
	var zero BinaryXORTrie
	if zero.Insert(1) || zero.Remove(1) || zero.Count(1) != 0 || zero.Len() != 0 {
		t.Fatal("zero-value trie reported initialized state")
	}
	trie, err := NewBinaryXORTrie(64)
	if err != nil {
		t.Fatal(err)
	}
	for _, value := range []uint64{0, 1, 1 << 63, ^uint64(0)} {
		if !trie.Insert(value) {
			t.Fatalf("Insert(%d) failed", value)
		}
	}
	for _, query := range []uint64{0, 1, 1 << 63, ^uint64(0)} {
		wantValue, wantXOR := bruteXORMatch([]uint64{0, 1, 1 << 63, ^uint64(0)}, query, true)
		gotValue, gotXOR, ok := trie.MaxXOR(query)
		if !ok || gotValue != wantValue || gotXOR != wantXOR {
			t.Fatalf("64-bit MaxXOR(%d)=(%d,%d,%t), want (%d,%d)", query, gotValue, gotXOR, ok, wantValue, wantXOR)
		}
	}
}

func bruteXORMatch(values []uint64, query uint64, maximum bool) (uint64, uint64) {
	bestValue, bestXOR := values[0], values[0]^query
	for _, value := range values[1:] {
		xor := value ^ query
		if (maximum && xor > bestXOR) || (!maximum && xor < bestXOR) || (xor == bestXOR && value < bestValue) {
			bestValue, bestXOR = value, xor
		}
	}
	return bestValue, bestXOR
}
