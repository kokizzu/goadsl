package graph

import (
	"math/rand"
	"testing"
)

func TestDisjointSetOperationsAndInvalidIndices(t *testing.T) {
	set := NewDisjointSet(7)
	if set.Len() != 7 || set.Components() != 7 {
		t.Fatalf("initial state: len=%d components=%d", set.Len(), set.Components())
	}
	for _, pair := range [][2]int{{0, 1}, {1, 2}, {4, 5}, {2, 5}} {
		if !set.Union(pair[0], pair[1]) {
			t.Fatalf("Union(%d, %d) did not merge distinct components", pair[0], pair[1])
		}
	}
	if set.Union(0, 4) || set.Components() != 3 {
		t.Fatalf("repeated union changed component count to %d", set.Components())
	}
	if !set.Connected(0, 5) || set.Connected(0, 3) {
		t.Fatal("connectivity query returned an incorrect result")
	}
	if size, ok := set.ComponentSize(4); !ok || size != 5 {
		t.Fatalf("ComponentSize(4) = %d, %v; want 5, true", size, ok)
	}
	if _, ok := set.Find(-1); ok {
		t.Fatal("Find accepted a negative index")
	}
	if _, ok := set.Find(7); ok {
		t.Fatal("Find accepted an out-of-range index")
	}
	if set.Union(0, 7) || set.Connected(0, 7) {
		t.Fatal("operation accepted an out-of-range index")
	}
	if _, ok := set.ComponentSize(7); ok {
		t.Fatal("ComponentSize accepted an out-of-range index")
	}
	if NewDisjointSet(0).Components() != 0 {
		t.Fatal("empty set has components")
	}
}

func TestDisjointSetRandomizedAgainstLabels(t *testing.T) {
	const count = 48
	set := NewDisjointSet(count)
	labels := make([]int, count)
	for i := range labels {
		labels[i] = i
	}
	components := count
	rng := rand.New(rand.NewSource(8137))
	for step := 0; step < 1500; step++ {
		a, b := rng.Intn(count), rng.Intn(count)
		wantMerged := labels[a] != labels[b]
		if got := set.Union(a, b); got != wantMerged {
			t.Fatalf("step %d Union(%d, %d) = %v, want %v", step, a, b, got, wantMerged)
		}
		if wantMerged {
			oldLabel, newLabel := labels[b], labels[a]
			for i := range labels {
				if labels[i] == oldLabel {
					labels[i] = newLabel
				}
			}
			components--
		}
		if set.Components() != components {
			t.Fatalf("step %d components = %d, want %d", step, set.Components(), components)
		}
		for i := range labels {
			wantSize := 0
			for j := range labels {
				if labels[j] == labels[i] {
					wantSize++
				}
				if got, want := set.Connected(i, j), labels[i] == labels[j]; got != want {
					t.Fatalf("step %d Connected(%d, %d) = %v, want %v", step, i, j, got, want)
				}
			}
			if got, ok := set.ComponentSize(i); !ok || got != wantSize {
				t.Fatalf("step %d ComponentSize(%d) = %d, %v; want %d, true", step, i, got, ok, wantSize)
			}
		}
	}
}
