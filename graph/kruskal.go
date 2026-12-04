package graph

import (
	"errors"
	"math"
	"slices"
)

// ErrWeightOverflow is returned when a minimum spanning forest's total weight
// cannot fit in int64.
var ErrWeightOverflow = errors.New("graph: forest weight exceeds int64")

// Kruskal returns the minimum spanning forest of an undirected graph and its
// total weight. Disconnected inputs produce one minimum tree per component;
// parallel edges, self-loops, and negative weights are supported. The returned
// edges are ordered by weight, then endpoint. It runs in O(E log E) time.
func Kruskal(vertexCount int, edges []WeightedEdge) (int64, []WeightedEdge, error) {
	if vertexCount < 0 {
		return 0, nil, ErrInvalidVertexCount
	}
	for _, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return 0, nil, ErrInvalidEdge
		}
	}
	sorted := append([]WeightedEdge(nil), edges...)
	slices.SortFunc(sorted, compareWeightedEdge)

	set := NewDisjointSet(vertexCount)
	forestCapacity := vertexCount - 1
	if forestCapacity < 0 {
		forestCapacity = 0
	}
	forest := make([]WeightedEdge, 0, forestCapacity)
	var total signed128
	for _, edge := range sorted {
		if !set.Union(edge.From, edge.To) {
			continue
		}
		total.add(edge.Weight)
		forest = append(forest, edge)
	}
	weight, ok := total.toInt64()
	if !ok {
		return 0, nil, ErrWeightOverflow
	}
	return weight, forest, nil
}

func compareWeightedEdge(left, right WeightedEdge) int {
	if left.Weight < right.Weight {
		return -1
	}
	if left.Weight > right.Weight {
		return 1
	}
	if left.From < right.From {
		return -1
	}
	if left.From > right.From {
		return 1
	}
	if left.To < right.To {
		return -1
	}
	if left.To > right.To {
		return 1
	}
	return 0
}

type signed128 struct {
	high int64
	low  uint64
}

func (sum *signed128) add(value int64) {
	previousLow := sum.low
	sum.low += uint64(value)
	carry := int64(0)
	if sum.low < previousLow {
		carry = 1
	}
	sum.high += value>>63 + carry
}

func (sum signed128) toInt64() (int64, bool) {
	if sum.high == 0 && sum.low <= math.MaxInt64 {
		return int64(sum.low), true
	}
	if sum.high == -1 && sum.low >= uint64(1)<<63 {
		return int64(sum.low), true
	}
	return 0, false
}
