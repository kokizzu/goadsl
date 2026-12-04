package spatial

import (
	"math"
	"math/rand"
	"slices"
	"testing"
)

func TestRTreeInsertionSearchAndCondensingDelete(t *testing.T) {
	tree, err := NewRTree[int](2)
	if err != nil {
		t.Fatal(err)
	}
	rng := rand.New(rand.NewSource(1984))
	items := make([]RTreeItem[int], 125)
	for i := range items {
		x, y := float64(rng.Intn(101)-50), float64(rng.Intn(101)-50)
		bounds := Rect{Minimum: []float64{x, y}, Maximum: []float64{x + float64(rng.Intn(4)), y + float64(rng.Intn(4))}}
		id, err := tree.Insert(bounds, i)
		if err != nil {
			t.Fatalf("Insert(%d): %v", i, err)
		}
		items[i] = RTreeItem[int]{ID: id, Bounds: bounds, Value: i}
	}
	if tree.Len() != len(items) {
		t.Fatalf("Len() = %d, want %d", tree.Len(), len(items))
	}
	checkRTree(t, tree)
	for trial := 0; trial < 50; trial++ {
		x, y := float64(rng.Intn(101)-50), float64(rng.Intn(101)-50)
		query := Rect{Minimum: []float64{x, y}, Maximum: []float64{x + float64(rng.Intn(20)), y + float64(rng.Intn(20))}}
		got, err := tree.Search(query)
		if err != nil {
			t.Fatal(err)
		}
		want := make(map[uint64]bool)
		for _, item := range items {
			if rectanglesIntersect(item.Bounds, query) {
				want[item.ID] = true
			}
		}
		if len(got) != len(want) {
			t.Fatalf("Search(%+v) returned %d items, want %d", query, len(got), len(want))
		}
		for _, item := range got {
			if !want[item.ID] || !rectanglesIntersect(item.Bounds, query) {
				t.Fatalf("unexpected Search result %+v for %+v", item, query)
			}
			if item.Value < 0 || item.Value >= len(items) || items[item.Value].ID != item.ID {
				t.Fatalf("Search returned wrong value/id pair %+v", item)
			}
			delete(want, item.ID)
		}
		if len(want) != 0 {
			t.Fatalf("Search missed IDs %v", want)
		}
	}
	for index, item := range items {
		if index%3 == 0 {
			if !tree.Delete(item.ID) {
				t.Fatalf("Delete(%d) = false", item.ID)
			}
			if tree.Delete(item.ID) {
				t.Fatalf("second Delete(%d) = true", item.ID)
			}
			items[index].ID = 0
			checkRTree(t, tree)
		}
	}
	all, err := tree.Search(Rect{Minimum: []float64{-1000, -1000}, Maximum: []float64{1000, 1000}})
	if err != nil {
		t.Fatal(err)
	}
	if len(all) != tree.Len() || len(all) != len(items)-42 {
		t.Fatalf("after delete: got %d items and Len %d, want %d", len(all), tree.Len(), len(items)-42)
	}
	var lastID uint64
	for _, item := range items {
		if item.ID == 0 {
			continue
		}
		lastID = item.ID
		if !tree.Delete(item.ID) {
			t.Fatalf("Delete(%d) while emptying tree = false", item.ID)
		}
	}
	if tree.Len() != 0 {
		t.Fatalf("Len after removing every item = %d", tree.Len())
	}
	checkRTree(t, tree)
	all, err = tree.Search(Rect{Minimum: []float64{-1000, -1000}, Maximum: []float64{1000, 1000}})
	if err != nil || len(all) != 0 {
		t.Fatalf("empty tree search = %d items, %v", len(all), err)
	}
	newID, err := tree.Insert(Rect{Minimum: []float64{0, 0}, Maximum: []float64{1, 1}}, 999)
	if err != nil || newID <= lastID || tree.Len() != 1 {
		t.Fatalf("insert after empty = id %d len %d err %v", newID, tree.Len(), err)
	}
	checkRTree(t, tree)
}

func TestRTreeCopiesRectanglesAndReturnsStableIDs(t *testing.T) {
	tree, err := NewRTree[string](2)
	if err != nil {
		t.Fatal(err)
	}
	minimum, maximum := []float64{1, 2}, []float64{3, 4}
	id, err := tree.Insert(Rect{Minimum: minimum, Maximum: maximum}, "box")
	if err != nil {
		t.Fatal(err)
	}
	minimum[0], maximum[1] = 100, 100
	query := Rect{Minimum: []float64{1, 2}, Maximum: []float64{3, 4}}
	got, err := tree.Search(query)
	if err != nil || len(got) != 1 || got[0].ID != id || got[0].Value != "box" {
		t.Fatalf("Search after input mutation = %+v, %v", got, err)
	}
	got[0].Bounds.Minimum[0] = 500
	again, err := tree.Search(query)
	if err != nil || len(again) != 1 || !slices.Equal(again[0].Bounds.Minimum, []float64{1, 2}) {
		t.Fatalf("Search after result mutation = %+v, %v", again, err)
	}
}

func TestRTreeRejectsInvalidDimensionsAndRectangles(t *testing.T) {
	if _, err := NewRTree[int](0); err == nil {
		t.Fatal("zero dimensions accepted")
	}
	if _, err := NewRTree[int](9); err == nil {
		t.Fatal("more than eight dimensions accepted")
	}
	tree, _ := NewRTree[int](2)
	if _, err := tree.Insert(Rect{Minimum: []float64{0}, Maximum: []float64{1}}, 1); err == nil {
		t.Fatal("dimension mismatch accepted")
	}
	if _, err := tree.Insert(Rect{Minimum: []float64{2, 0}, Maximum: []float64{1, 1}}, 1); err == nil {
		t.Fatal("reversed rectangle accepted")
	}
	if _, err := tree.Insert(Rect{Minimum: []float64{math.NaN(), 0}, Maximum: []float64{1, 1}}, 1); err == nil {
		t.Fatal("NaN rectangle accepted")
	}
	if _, err := tree.Search(Rect{Minimum: []float64{0, 0}, Maximum: []float64{math.Inf(1), 1}}); err == nil {
		t.Fatal("infinite query accepted")
	}
}

func TestRTreeHandlesVeryLargeFiniteBounds(t *testing.T) {
	tree, err := NewRTree[string](2)
	if err != nil {
		t.Fatal(err)
	}
	extreme := Rect{Minimum: []float64{-math.MaxFloat64, -1}, Maximum: []float64{math.MaxFloat64, 1}}
	if _, err := tree.Insert(extreme, "world"); err != nil {
		t.Fatal(err)
	}
	got, err := tree.Search(extreme)
	if err != nil || len(got) != 1 || got[0].Value != "world" {
		t.Fatalf("Search(extreme) = %+v, %v", got, err)
	}
	checkRTree(t, tree)
}

func checkRTree[T any](t *testing.T, tree *RTree[T]) {
	t.Helper()
	leafDepth := -1
	seen := make(map[uint64]bool)
	checkRTreeNode(t, tree, tree.root, true, 0, &leafDepth, seen)
	if len(seen) != tree.length || len(tree.locations) != tree.length {
		t.Fatalf("reachable/location count = %d/%d, Len = %d", len(seen), len(tree.locations), tree.length)
	}
}

func checkRTreeNode[T any](t *testing.T, tree *RTree[T], node *rtreeNode[T], root bool, depth int, leafDepth *int, seen map[uint64]bool) Rect {
	t.Helper()
	if node == nil {
		t.Fatal("nil reachable node")
	}
	if len(node.entries) > rtreeMaxEntries {
		t.Fatalf("node has %d entries", len(node.entries))
	}
	if !root && len(node.entries) < rtreeMinEntries {
		t.Fatalf("non-root node has %d entries", len(node.entries))
	}
	if root && !node.leaf && len(node.entries) < 2 {
		t.Fatalf("internal root has %d entries", len(node.entries))
	}
	if node.leaf {
		if *leafDepth < 0 {
			*leafDepth = depth
		} else if *leafDepth != depth {
			t.Fatalf("leaf depth = %d, want %d", depth, *leafDepth)
		}
		for _, entry := range node.entries {
			if entry.child != nil || entry.id == 0 || seen[entry.id] || tree.locations[entry.id] != node {
				t.Fatalf("invalid leaf entry id=%d", entry.id)
			}
			seen[entry.id] = true
			if err := validateRect(entry.bounds, tree.dimensions); err != nil {
				t.Fatalf("invalid leaf bounds: %v", err)
			}
		}
		return nodeBounds(node)
	}
	if len(node.entries) == 0 {
		t.Fatal("empty internal node")
	}
	var cover Rect
	for i, entry := range node.entries {
		if entry.child == nil || entry.child.parent != node {
			t.Fatalf("invalid child parent link: parent=%p child=%p child.parent=%p slot=%d node.leaf=%v count=%d", node, entry.child, entry.child.parent, i, node.leaf, len(node.entries))
		}
		childBounds := checkRTreeNode(t, tree, entry.child, false, depth+1, leafDepth, seen)
		if !slices.Equal(childBounds.Minimum, entry.bounds.Minimum) || !slices.Equal(childBounds.Maximum, entry.bounds.Maximum) {
			t.Fatalf("child bounds = %+v, parent entry = %+v", childBounds, entry.bounds)
		}
		if i == 0 {
			cover = cloneRect(entry.bounds)
		} else {
			cover = unionRect(cover, entry.bounds)
		}
	}
	return cover
}
