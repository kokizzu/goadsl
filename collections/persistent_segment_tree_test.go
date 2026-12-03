package collections

import (
	"errors"
	"math/rand"
	"testing"
)

func TestPersistentSegmentTreeBranchesAndPreservesOrder(t *testing.T) {
	values := []string{"a", "b", "c"}
	tree, err := NewPersistentSegmentTree(values, "", func(left, right string) string { return left + right })
	if err != nil {
		t.Fatal(err)
	}
	values[0] = "changed"
	initial, ok := tree.Prod(0, 0, 3)
	if !ok || initial != "abc" {
		t.Fatalf("initial Prod = %q, %v; want abc", initial, ok)
	}
	first, ok := tree.Set(0, 1, "X")
	if !ok || first != 1 {
		t.Fatalf("Set from version zero = %d, %v", first, ok)
	}
	second, ok := tree.Set(0, 2, "Y")
	if !ok || second != 2 {
		t.Fatalf("branching Set from version zero = %d, %v", second, ok)
	}
	for version, want := range []string{"abc", "aXc", "abY"} {
		if got, ok := tree.Prod(PersistentSegmentTreeVersion(version), 0, 3); !ok || got != want {
			t.Fatalf("version %d Prod = %q, %v; want %q", version, got, ok, want)
		}
	}
	if got, ok := tree.Prod(first, 1, 2); !ok || got != "X" {
		t.Fatalf("single element fold = %q, %v", got, ok)
	}
	if got, ok := tree.Prod(second, 1, 1); !ok || got != "" {
		t.Fatalf("empty fold = %q, %v; want identity", got, ok)
	}
	if got, ok := tree.Get(first, 1); !ok || got != "X" {
		t.Fatalf("Get from version one = %q, %v", got, ok)
	}
}

func TestPersistentSegmentTreeRandomVersions(t *testing.T) {
	rng := rand.New(rand.NewSource(19890201))
	values := make([]int64, 32)
	for i := range values {
		values[i] = int64(rng.Intn(100) - 50)
	}
	tree, err := NewPersistentSegmentTree(values, int64(0), func(left, right int64) int64 { return left + right })
	if err != nil {
		t.Fatal(err)
	}
	versions := [][]int64{append([]int64(nil), values...)}
	for update := 0; update < 200; update++ {
		parent := rng.Intn(len(versions))
		index := rng.Intn(len(values))
		value := int64(rng.Intn(200) - 100)
		newVersion, ok := tree.Set(PersistentSegmentTreeVersion(parent), index, value)
		if !ok || int(newVersion) != len(versions) {
			t.Fatalf("update %d returned version %d, %v; want %d", update, newVersion, ok, len(versions))
		}
		copyValues := append([]int64(nil), versions[parent]...)
		copyValues[index] = value
		versions = append(versions, copyValues)

		for check := 0; check < 8; check++ {
			version := rng.Intn(len(versions))
			start := rng.Intn(len(values) + 1)
			end := start + rng.Intn(len(values)-start+1)
			var want int64
			for _, item := range versions[version][start:end] {
				want += item
			}
			if got, ok := tree.Prod(PersistentSegmentTreeVersion(version), start, end); !ok || got != want {
				t.Fatalf("update %d version %d Prod(%d,%d) = %d, %v; want %d", update, version, start, end, got, ok, want)
			}
		}
	}
	if tree.VersionCount() != len(versions) {
		t.Fatalf("VersionCount() = %d; want %d", tree.VersionCount(), len(versions))
	}
}

func TestPersistentSegmentTreeValidationAndEmptyInput(t *testing.T) {
	if tree, err := NewPersistentSegmentTree([]int{}, 0, nil); !errors.Is(err, ErrPersistentSegmentTreeCombine) || tree != nil {
		t.Fatalf("nil combine = %v, %v", tree, err)
	}
	tree, err := NewPersistentSegmentTree([]int64(nil), int64(7), func(a, b int64) int64 { return a + b })
	if err != nil {
		t.Fatal(err)
	}
	if got, ok := tree.Prod(0, 0, 0); !ok || got != 7 {
		t.Fatalf("empty tree fold = %d, %v; want identity 7", got, ok)
	}
	if _, ok := tree.Set(0, 0, 9); ok || tree.VersionCount() != 1 {
		t.Fatal("Set on an empty tree changed the version history")
	}
	for _, query := range []struct {
		version PersistentSegmentTreeVersion
		start   int
		end     int
	}{{-1, 0, 0}, {1, 0, 0}, {0, -1, 0}, {0, 1, 0}, {0, 0, 1}} {
		if _, ok := tree.Prod(query.version, query.start, query.end); ok {
			t.Fatalf("Prod(%d,%d,%d) accepted invalid bounds/version", query.version, query.start, query.end)
		}
	}
}
