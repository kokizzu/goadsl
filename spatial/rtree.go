package spatial

import (
	"errors"
	"math"
)

const (
	rtreeMaxEntries = 8
	rtreeMinEntries = 4
	maxDimensions   = 8
)

// Rect is a closed, axis-aligned rectangle. Minimum and Maximum must have the
// tree's dimension, contain finite coordinates, and be ordered per axis.
type Rect struct {
	Minimum []float64
	Maximum []float64
}

// RTreeItem is a stored rectangle returned by Search.
type RTreeItem[T any] struct {
	ID     uint64
	Bounds Rect
	Value  T
}

type rtreeEntry[T any] struct {
	bounds Rect
	child  *rtreeNode[T]
	id     uint64
	value  T
}

type rtreeNode[T any] struct {
	leaf    bool
	parent  *rtreeNode[T]
	entries []rtreeEntry[T]
}

// RTree is a dynamic, quadratic-split R-tree for finite rectangles with one
// through eight dimensions. It uses a maximum node capacity of eight and a
// minimum non-root occupancy of four.
type RTree[T any] struct {
	dimensions int
	length     int
	nextID     uint64
	root       *rtreeNode[T]
	locations  map[uint64]*rtreeNode[T]
}

// NewRTree creates an empty R-tree.
func NewRTree[T any](dimensions int) (*RTree[T], error) {
	if dimensions <= 0 || dimensions > maxDimensions {
		return nil, ErrDimensions
	}
	return &RTree[T]{
		dimensions: dimensions,
		nextID:     1,
		root:       &rtreeNode[T]{leaf: true},
		locations:  make(map[uint64]*rtreeNode[T]),
	}, nil
}

// Len returns the number of indexed rectangles.
func (tree *RTree[T]) Len() int { return tree.length }

// Insert stores a rectangle and returns its stable identifier.
func (tree *RTree[T]) Insert(bounds Rect, value T) (uint64, error) {
	if tree == nil {
		return 0, ErrDimensions
	}
	if err := validateRect(bounds, tree.dimensions); err != nil {
		return 0, err
	}
	if tree.nextID == 0 {
		return 0, ErrIDExhausted
	}
	id := tree.nextID
	tree.nextID++
	entry := rtreeEntry[T]{bounds: cloneRect(bounds), id: id, value: value}
	tree.insertExisting(entry)
	tree.length++
	return id, nil
}

// Search returns every stored rectangle that intersects query, including edge
// and corner contact. Result order is unspecified.
func (tree *RTree[T]) Search(query Rect) ([]RTreeItem[T], error) {
	if tree == nil {
		return nil, ErrDimensions
	}
	if err := validateRect(query, tree.dimensions); err != nil {
		return nil, err
	}
	items := make([]RTreeItem[T], 0)
	searchRTree(tree.root, query, &items)
	return items, nil
}

// Delete removes the rectangle with id and condenses underfull nodes. It
// returns false when id is not present.
func (tree *RTree[T]) Delete(id uint64) bool {
	if tree == nil {
		return false
	}
	leaf, ok := tree.locations[id]
	if !ok {
		return false
	}
	position := -1
	for i, entry := range leaf.entries {
		if entry.id == id {
			position = i
			break
		}
	}
	if position < 0 {
		return false
	}
	removeRTreeEntry(leaf, position)
	delete(tree.locations, id)
	tree.length--

	orphans := make([]rtreeEntry[T], 0)
	for node := leaf; node != tree.root; {
		parent := node.parent
		if len(node.entries) < rtreeMinEntries {
			if position := childEntryIndex(parent, node); position < 0 {
				panic("spatial: broken R-tree parent link")
			} else {
				removeRTreeEntry(parent, position)
			}
			collectRTreeLeaves(node, &orphans)
			node.parent = nil
		} else {
			refreshRTreeChildBounds(node)
		}
		node = parent
	}
	tree.shrinkRoot()
	for _, entry := range orphans {
		tree.insertExisting(entry)
	}
	return true
}

var ErrIDExhausted = errors.New("spatial: R-tree identifier space exhausted")

func validateRect(rect Rect, dimensions int) error {
	if len(rect.Minimum) != dimensions || len(rect.Maximum) != dimensions {
		return ErrDimensions
	}
	for axis := 0; axis < dimensions; axis++ {
		minimum, maximum := rect.Minimum[axis], rect.Maximum[axis]
		if !finite(minimum) || !finite(maximum) {
			return ErrCoordinates
		}
		if minimum > maximum {
			return ErrBounds
		}
	}
	return nil
}

func cloneRect(rect Rect) Rect {
	return Rect{
		Minimum: append([]float64(nil), rect.Minimum...),
		Maximum: append([]float64(nil), rect.Maximum...),
	}
}

func rectArea(rect Rect) float64 {
	area := 1.0
	for axis, minimum := range rect.Minimum {
		extent := rect.Maximum[axis] - minimum
		if extent == 0 {
			return 0
		}
		if math.IsInf(extent, 1) || area > math.MaxFloat64/extent {
			return math.MaxFloat64
		}
		area *= extent
	}
	return area
}

func unionRect(left, right Rect) Rect {
	result := Rect{Minimum: make([]float64, len(left.Minimum)), Maximum: make([]float64, len(left.Maximum))}
	for axis := range result.Minimum {
		result.Minimum[axis] = math.Min(left.Minimum[axis], right.Minimum[axis])
		result.Maximum[axis] = math.Max(left.Maximum[axis], right.Maximum[axis])
	}
	return result
}

func rectEnlargement(current, added Rect) float64 {
	return rectArea(unionRect(current, added)) - rectArea(current)
}

func rectanglesIntersect(left, right Rect) bool {
	for axis, minimum := range left.Minimum {
		if left.Maximum[axis] < right.Minimum[axis] || right.Maximum[axis] < minimum {
			return false
		}
	}
	return true
}

func nodeBounds[T any](node *rtreeNode[T]) Rect {
	if len(node.entries) == 0 {
		return Rect{}
	}
	bounds := cloneRect(node.entries[0].bounds)
	for _, entry := range node.entries[1:] {
		bounds = unionRect(bounds, entry.bounds)
	}
	return bounds
}

func childEntryIndex[T any](parent, child *rtreeNode[T]) int {
	for i, entry := range parent.entries {
		if entry.child == child {
			return i
		}
	}
	return -1
}

func refreshRTreeChildBounds[T any](node *rtreeNode[T]) {
	if node.parent == nil {
		return
	}
	index := childEntryIndex(node.parent, node)
	if index < 0 {
		panic("spatial: broken R-tree parent link")
	}
	node.parent.entries[index].bounds = nodeBounds(node)
}

func (tree *RTree[T]) chooseLeaf(bounds Rect) *rtreeNode[T] {
	node := tree.root
	for !node.leaf {
		best := 0
		bestGrowth := math.Inf(1)
		bestArea := math.Inf(1)
		for i, entry := range node.entries {
			area := rectArea(entry.bounds)
			growth := rectEnlargement(entry.bounds, bounds)
			if growth < bestGrowth || growth == bestGrowth && area < bestArea || growth == bestGrowth && area == bestArea && len(entry.child.entries) < len(node.entries[best].child.entries) {
				best, bestGrowth, bestArea = i, growth, area
			}
		}
		node = node.entries[best].child
	}
	return node
}

func (tree *RTree[T]) insertExisting(entry rtreeEntry[T]) {
	leaf := tree.chooseLeaf(entry.bounds)
	leaf.entries = append(leaf.entries, entry)
	tree.locations[entry.id] = leaf
	tree.adjustAfterInsert(leaf)
}

func (tree *RTree[T]) adjustAfterInsert(node *rtreeNode[T]) {
	for node != nil {
		if len(node.entries) > rtreeMaxEntries {
			sibling := tree.splitNode(node)
			parent := node.parent
			if parent == nil {
				root := &rtreeNode[T]{leaf: false}
				node.parent = root
				sibling.parent = root
				root.entries = []rtreeEntry[T]{
					{bounds: nodeBounds(node), child: node},
					{bounds: nodeBounds(sibling), child: sibling},
				}
				tree.root = root
				return
			}
			refreshRTreeChildBounds(node)
			sibling.parent = parent
			parent.entries = append(parent.entries, rtreeEntry[T]{bounds: nodeBounds(sibling), child: sibling})
			node = parent
			continue
		}
		if node.parent == nil {
			return
		}
		refreshRTreeChildBounds(node)
		node = node.parent
	}
}

func (tree *RTree[T]) splitNode(node *rtreeNode[T]) *rtreeNode[T] {
	entries := append([]rtreeEntry[T](nil), node.entries...)
	seedLeft, seedRight := 0, 1
	worstWaste := math.Inf(-1)
	for i := 0; i < len(entries); i++ {
		for j := i + 1; j < len(entries); j++ {
			waste := rectArea(unionRect(entries[i].bounds, entries[j].bounds)) - rectArea(entries[i].bounds) - rectArea(entries[j].bounds)
			if waste > worstWaste {
				seedLeft, seedRight, worstWaste = i, j, waste
			}
		}
	}
	leftGroup := make([]rtreeEntry[T], 0, rtreeMaxEntries)
	rightGroup := make([]rtreeEntry[T], 0, rtreeMaxEntries)
	leftBounds, rightBounds := cloneRect(entries[seedLeft].bounds), cloneRect(entries[seedRight].bounds)
	leftGroup = append(leftGroup, entries[seedLeft])
	rightGroup = append(rightGroup, entries[seedRight])
	assigned := make([]bool, len(entries))
	assigned[seedLeft], assigned[seedRight] = true, true
	remaining := len(entries) - 2
	for remaining > 0 {
		if len(leftGroup)+remaining == rtreeMinEntries {
			for i, entry := range entries {
				if !assigned[i] {
					leftGroup = append(leftGroup, entry)
					leftBounds = unionRect(leftBounds, entry.bounds)
					assigned[i] = true
				}
			}
			break
		}
		if len(rightGroup)+remaining == rtreeMinEntries {
			for i, entry := range entries {
				if !assigned[i] {
					rightGroup = append(rightGroup, entry)
					rightBounds = unionRect(rightBounds, entry.bounds)
					assigned[i] = true
				}
			}
			break
		}
		choice := -1
		greatestDifference := math.Inf(-1)
		for i, entry := range entries {
			if assigned[i] {
				continue
			}
			difference := math.Abs(rectEnlargement(leftBounds, entry.bounds) - rectEnlargement(rightBounds, entry.bounds))
			if math.IsNaN(difference) {
				difference = 0
			}
			if difference > greatestDifference {
				choice, greatestDifference = i, difference
			}
		}
		entry := entries[choice]
		leftGrowth, rightGrowth := rectEnlargement(leftBounds, entry.bounds), rectEnlargement(rightBounds, entry.bounds)
		leftArea, rightArea := rectArea(leftBounds), rectArea(rightBounds)
		toLeft := leftGrowth < rightGrowth || leftGrowth == rightGrowth && leftArea < rightArea || leftGrowth == rightGrowth && leftArea == rightArea && len(leftGroup) <= len(rightGroup)
		if toLeft {
			leftGroup = append(leftGroup, entry)
			leftBounds = unionRect(leftBounds, entry.bounds)
		} else {
			rightGroup = append(rightGroup, entry)
			rightBounds = unionRect(rightBounds, entry.bounds)
		}
		assigned[choice] = true
		remaining--
	}
	node.entries = leftGroup
	sibling := &rtreeNode[T]{leaf: node.leaf, parent: node.parent, entries: rightGroup}
	for _, entry := range node.entries {
		tree.updateEntryLocation(node, entry)
	}
	for _, entry := range sibling.entries {
		tree.updateEntryLocation(sibling, entry)
	}
	return sibling
}

func (tree *RTree[T]) updateEntryLocation(node *rtreeNode[T], entry rtreeEntry[T]) {
	if node.leaf {
		tree.locations[entry.id] = node
		return
	}
	entry.child.parent = node
}

func searchRTree[T any](node *rtreeNode[T], query Rect, output *[]RTreeItem[T]) {
	for _, entry := range node.entries {
		if !rectanglesIntersect(entry.bounds, query) {
			continue
		}
		if node.leaf {
			*output = append(*output, RTreeItem[T]{ID: entry.id, Bounds: cloneRect(entry.bounds), Value: entry.value})
		} else {
			searchRTree(entry.child, query, output)
		}
	}
}

func removeRTreeEntry[T any](node *rtreeNode[T], index int) {
	copy(node.entries[index:], node.entries[index+1:])
	var zero rtreeEntry[T]
	node.entries[len(node.entries)-1] = zero
	node.entries = node.entries[:len(node.entries)-1]
}

func collectRTreeLeaves[T any](node *rtreeNode[T], output *[]rtreeEntry[T]) {
	if node.leaf {
		*output = append(*output, node.entries...)
		return
	}
	for _, entry := range node.entries {
		collectRTreeLeaves(entry.child, output)
	}
}

func (tree *RTree[T]) shrinkRoot() {
	for !tree.root.leaf && len(tree.root.entries) == 1 {
		oldRoot := tree.root
		tree.root = oldRoot.entries[0].child
		tree.root.parent = nil
		oldRoot.entries = nil
	}
	if !tree.root.leaf && len(tree.root.entries) == 0 {
		tree.root = &rtreeNode[T]{leaf: true}
	}
}
