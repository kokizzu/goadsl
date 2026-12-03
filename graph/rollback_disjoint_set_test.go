package graph

import (
	"math/rand"
	"testing"
)

func TestRollbackDisjointSetSnapshots(t *testing.T) {
	set := NewRollbackDisjointSet(7)
	if set.Len() != 7 || set.Components() != 7 {
		t.Fatalf("initial state = len %d, components %d; want 7, 7", set.Len(), set.Components())
	}

	rootSnapshot := set.Snapshot()
	if !set.Union(0, 1) || !set.Union(1, 2) || !set.Union(4, 5) {
		t.Fatal("expected successful unions")
	}
	branchSnapshot := set.Snapshot()
	if !set.Union(2, 5) || set.Union(0, 4) {
		t.Fatal("union or redundant-union result was incorrect")
	}
	if !set.Connected(0, 5) || set.Components() != 3 {
		t.Fatal("merged components were not visible")
	}
	if got, ok := set.ComponentSize(4); !ok || got != 5 {
		t.Fatalf("ComponentSize(4) = %d, %v; want 5, true", got, ok)
	}
	if !set.Rollback(branchSnapshot) || set.Connected(0, 5) || set.Components() != 4 {
		t.Fatal("rollback to branch snapshot did not restore the partition")
	}
	if !set.Rollback(rootSnapshot) || set.Components() != 7 || set.Connected(0, 1) {
		t.Fatal("rollback to initial snapshot did not restore singleton components")
	}
	if set.Rollback(-1) || set.Rollback(1) {
		t.Fatal("rollback accepted a snapshot outside the current history")
	}
	if set.Union(-1, 0) || set.Union(0, 7) || set.Connected(0, 7) {
		t.Fatal("invalid element was accepted")
	}
	if _, ok := set.Find(7); ok {
		t.Fatal("Find accepted an out-of-range element")
	}
	if _, ok := set.ComponentSize(-1); ok {
		t.Fatal("ComponentSize accepted an out-of-range element")
	}
	if NewRollbackDisjointSet(0).Rollback(0) != true {
		t.Fatal("empty set rejected its initial snapshot")
	}
}

func TestRollbackDisjointSetAgainstNaivePartitions(t *testing.T) {
	type checkpoint struct {
		snapshot int
		labels   []int
	}

	const elementCount = 23
	rng := rand.New(rand.NewSource(19861219))
	set := NewRollbackDisjointSet(elementCount)
	labels := make([]int, elementCount)
	for element := range labels {
		labels[element] = element
	}
	checkpoints := []checkpoint{{snapshot: set.Snapshot(), labels: append([]int(nil), labels...)}}

	for step := 0; step < 4000; step++ {
		a, b := rng.Intn(elementCount), rng.Intn(elementCount)
		switch rng.Intn(6) {
		case 0, 1, 2:
			want := labels[a] != labels[b]
			if got := set.Union(a, b); got != want {
				t.Fatalf("step %d Union(%d,%d) = %v; want %v", step, a, b, got, want)
			}
			if want {
				oldLabel, newLabel := labels[b], labels[a]
				for element := range labels {
					if labels[element] == oldLabel {
						labels[element] = newLabel
					}
				}
			}
		case 3:
			checkpoints = append(checkpoints, checkpoint{
				snapshot: set.Snapshot(),
				labels:   append([]int(nil), labels...),
			})
		case 4:
			if len(checkpoints) > 0 {
				index := rng.Intn(len(checkpoints))
				checkpoint := checkpoints[index]
				if !set.Rollback(checkpoint.snapshot) {
					t.Fatalf("step %d Rollback(%d) failed", step, checkpoint.snapshot)
				}
				labels = append(labels[:0], checkpoint.labels...)
				checkpoints = checkpoints[:index+1]
			}
		case 5:
			if got, want := set.Connected(a, b), labels[a] == labels[b]; got != want {
				t.Fatalf("step %d Connected(%d,%d) = %v; want %v", step, a, b, got, want)
			}
		}

		wantComponents := 0
		for element, label := range labels {
			first := true
			for earlier := 0; earlier < element; earlier++ {
				if labels[earlier] == label {
					first = false
					break
				}
			}
			if first {
				wantComponents++
			}
		}
		if got := set.Components(); got != wantComponents {
			t.Fatalf("step %d Components() = %d; want %d", step, got, wantComponents)
		}
		for first := range labels {
			wantSize := 0
			for _, label := range labels {
				if label == labels[first] {
					wantSize++
				}
			}
			if got, ok := set.ComponentSize(first); !ok || got != wantSize {
				t.Fatalf("step %d ComponentSize(%d) = %d, %v; want %d, true", step, first, got, ok, wantSize)
			}
			for second := range labels {
				if got, want := set.Connected(first, second), labels[first] == labels[second]; got != want {
					t.Fatalf("step %d Connected(%d,%d) = %v; want %v", step, first, second, got, want)
				}
			}
		}
	}
}

func TestRollbackDisjointSetNilReceiver(t *testing.T) {
	var set *RollbackDisjointSet
	if set.Len() != 0 || set.Components() != 0 || set.Snapshot() != 0 || set.Rollback(0) {
		t.Fatal("nil receiver returned an unexpected result")
	}
	if _, ok := set.Find(0); ok || set.Union(0, 0) || set.Connected(0, 0) {
		t.Fatal("nil receiver accepted a set operation")
	}
	if _, ok := set.ComponentSize(0); ok {
		t.Fatal("nil receiver returned a component size")
	}
}
