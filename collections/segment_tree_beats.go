package collections

import "errors"

var ErrSegmentTreeBeatsLength = errors.New("collections: segment-tree-beats length overflows its backing array")

type segmentTreeBeatsNode struct {
	length           int
	maximum          int64
	secondMaximum    int64
	maximumCount     int
	hasSecondMaximum bool
	minimum          int64
	secondMinimum    int64
	minimumCount     int
	hasSecondMinimum bool
}

// SegmentTreeBeats supports range chmin/chmax updates and range minimum and
// maximum queries. It stores each node's strict second extrema and the counts
// of its extrema so a clamp can skip a whole node when it changes only one
// extreme value class. Clamp updates use the Segment Tree Beats amortized
// strategy; an individual update may visit more than O(log n) nodes.
type SegmentTreeBeats struct {
	length int
	size   int
	nodes  []segmentTreeBeatsNode
}

// NewSegmentTreeBeats copies values into a range-clamp tree.
func NewSegmentTreeBeats(values []int64) (*SegmentTreeBeats, error) {
	size, err := segmentTreeCapacity(len(values))
	if err != nil {
		return nil, ErrSegmentTreeBeatsLength
	}
	nodes := make([]segmentTreeBeatsNode, size*2)
	for index, value := range values {
		nodes[size+index] = segmentTreeBeatsNode{
			length: 1, maximum: value, maximumCount: 1, minimum: value, minimumCount: 1,
		}
	}
	for node := size - 1; node > 0; node-- {
		nodes[node] = mergeSegmentTreeBeatsNodes(nodes[node*2], nodes[node*2+1])
	}
	return &SegmentTreeBeats{length: len(values), size: size, nodes: nodes}, nil
}

// Len returns the number of stored values.
func (tree *SegmentTreeBeats) Len() int {
	if tree == nil {
		return 0
	}
	return tree.length
}

// Chmin applies x[i] = min(x[i], limit) over [start, end). Invalid bounds
// return false without changing the tree; an empty valid range succeeds.
func (tree *SegmentTreeBeats) Chmin(start, end int, limit int64) bool {
	if tree == nil || start < 0 || start > end || end > tree.length {
		return false
	}
	if start == end {
		return true
	}
	tree.chmin(1, 0, tree.size, start, end, limit)
	return true
}

func (tree *SegmentTreeBeats) chmin(node, left, right, start, end int, limit int64) {
	current := tree.nodes[node]
	if current.length == 0 || limit >= current.maximum || end <= left || right <= start {
		return
	}
	if start <= left && right <= end && (!current.hasSecondMaximum || limit > current.secondMaximum) {
		tree.applyChmin(node, limit)
		return
	}
	tree.push(node)
	middle := left + (right-left)/2
	tree.chmin(node*2, left, middle, start, end, limit)
	tree.chmin(node*2+1, middle, right, start, end, limit)
	tree.nodes[node] = mergeSegmentTreeBeatsNodes(tree.nodes[node*2], tree.nodes[node*2+1])
}

// Chmax applies x[i] = max(x[i], limit) over [start, end). Invalid bounds
// return false without changing the tree; an empty valid range succeeds.
func (tree *SegmentTreeBeats) Chmax(start, end int, limit int64) bool {
	if tree == nil || start < 0 || start > end || end > tree.length {
		return false
	}
	if start == end {
		return true
	}
	tree.chmax(1, 0, tree.size, start, end, limit)
	return true
}

func (tree *SegmentTreeBeats) chmax(node, left, right, start, end int, limit int64) {
	current := tree.nodes[node]
	if current.length == 0 || limit <= current.minimum || end <= left || right <= start {
		return
	}
	if start <= left && right <= end && (!current.hasSecondMinimum || limit < current.secondMinimum) {
		tree.applyChmax(node, limit)
		return
	}
	tree.push(node)
	middle := left + (right-left)/2
	tree.chmax(node*2, left, middle, start, end, limit)
	tree.chmax(node*2+1, middle, right, start, end, limit)
	tree.nodes[node] = mergeSegmentTreeBeatsNodes(tree.nodes[node*2], tree.nodes[node*2+1])
}

// RangeMinMax returns the minimum and maximum over [start, end). Empty ranges
// and invalid bounds return false.
func (tree *SegmentTreeBeats) RangeMinMax(start, end int) (minimum, maximum int64, ok bool) {
	if tree == nil || start < 0 || start >= end || end > tree.length {
		return 0, 0, false
	}
	result := tree.rangeMinMax(1, 0, tree.size, start, end)
	return result.minimum, result.maximum, result.length > 0
}

func (tree *SegmentTreeBeats) rangeMinMax(node, left, right, start, end int) segmentTreeBeatsNode {
	current := tree.nodes[node]
	if current.length == 0 || end <= left || right <= start {
		return segmentTreeBeatsNode{}
	}
	if start <= left && right <= end {
		return current
	}
	tree.push(node)
	middle := left + (right-left)/2
	return mergeSegmentTreeBeatsNodes(
		tree.rangeMinMax(node*2, left, middle, start, end),
		tree.rangeMinMax(node*2+1, middle, right, start, end),
	)
}

func (tree *SegmentTreeBeats) applyChmin(node int, limit int64) {
	current := &tree.nodes[node]
	oldMaximum := current.maximum
	current.maximum = limit
	if current.minimum == oldMaximum {
		current.minimum = limit
	} else if current.hasSecondMinimum && current.secondMinimum == oldMaximum {
		current.secondMinimum = limit
	}
}

func (tree *SegmentTreeBeats) applyChmax(node int, limit int64) {
	current := &tree.nodes[node]
	oldMinimum := current.minimum
	current.minimum = limit
	if current.maximum == oldMinimum {
		current.maximum = limit
	} else if current.hasSecondMaximum && current.secondMaximum == oldMinimum {
		current.secondMaximum = limit
	}
}

func (tree *SegmentTreeBeats) push(node int) {
	if node >= tree.size {
		return
	}
	parent := tree.nodes[node]
	for _, child := range [...]int{node * 2, node*2 + 1} {
		if tree.nodes[child].length == 0 {
			continue
		}
		if tree.nodes[child].maximum > parent.maximum {
			tree.applyChmin(child, parent.maximum)
		}
		if tree.nodes[child].minimum < parent.minimum {
			tree.applyChmax(child, parent.minimum)
		}
	}
}

func mergeSegmentTreeBeatsNodes(first, second segmentTreeBeatsNode) segmentTreeBeatsNode {
	if first.length == 0 {
		return second
	}
	if second.length == 0 {
		return first
	}
	merged := segmentTreeBeatsNode{length: first.length + second.length}
	if first.maximum > second.maximum {
		merged.maximum = first.maximum
		merged.maximumCount = first.maximumCount
	} else if second.maximum > first.maximum {
		merged.maximum = second.maximum
		merged.maximumCount = second.maximumCount
	} else {
		merged.maximum = first.maximum
		merged.maximumCount = first.maximumCount + second.maximumCount
	}
	for _, child := range [...]segmentTreeBeatsNode{first, second} {
		if child.maximum < merged.maximum {
			merged.offerSecondMaximum(child.maximum)
		} else if child.hasSecondMaximum {
			merged.offerSecondMaximum(child.secondMaximum)
		}
	}

	if first.minimum < second.minimum {
		merged.minimum = first.minimum
		merged.minimumCount = first.minimumCount
	} else if second.minimum < first.minimum {
		merged.minimum = second.minimum
		merged.minimumCount = second.minimumCount
	} else {
		merged.minimum = first.minimum
		merged.minimumCount = first.minimumCount + second.minimumCount
	}
	for _, child := range [...]segmentTreeBeatsNode{first, second} {
		if child.minimum > merged.minimum {
			merged.offerSecondMinimum(child.minimum)
		} else if child.hasSecondMinimum {
			merged.offerSecondMinimum(child.secondMinimum)
		}
	}
	return merged
}

func (node *segmentTreeBeatsNode) offerSecondMaximum(value int64) {
	if !node.hasSecondMaximum || value > node.secondMaximum {
		node.secondMaximum = value
		node.hasSecondMaximum = true
	}
}

func (node *segmentTreeBeatsNode) offerSecondMinimum(value int64) {
	if !node.hasSecondMinimum || value < node.secondMinimum {
		node.secondMinimum = value
		node.hasSecondMinimum = true
	}
}
