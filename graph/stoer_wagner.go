package graph

import (
	"errors"
	"math"
	"sort"
)

var (
	ErrMinCutVertexCount = errors.New("graph: global minimum cut needs at least two vertices")
	ErrMinCutNegative    = errors.New("graph: global minimum cut requires nonnegative edge weights")
	ErrMinCutOverflow    = errors.New("graph: minimum cut exceeds int64")
	ErrMinCutMatrixSize  = errors.New("graph: minimum cut matrix size overflows int")
)

type minCutWeight struct {
	high uint64
	low  uint64
}

func addMinCutWeight(first, second minCutWeight) minCutWeight {
	low := first.low + second.low
	carry := uint64(0)
	if low < first.low {
		carry = 1
	}
	return minCutWeight{high: first.high + second.high + carry, low: low}
}

func minCutWeightLess(first, second minCutWeight) bool {
	if first.high != second.high {
		return first.high < second.high
	}
	return first.low < second.low
}

func (weight minCutWeight) int64() (int64, bool) {
	if weight.high != 0 || weight.low > math.MaxInt64 {
		return 0, false
	}
	return int64(weight.low), true
}

// StoerWagnerMinCut finds a global minimum cut in a nonnegative undirected
// weighted graph. Parallel edges are summed and self-loops are ignored. It
// returns one side of the cut, with vertex IDs sorted in ascending order. The
// dense contraction algorithm takes O(V³ + E) time and O(V²) space. Edge and
// contraction totals use 128-bit intermediates; an error is returned only if
// the minimum cut itself does not fit in int64.
func StoerWagnerMinCut(vertexCount int, edges []WeightedEdge) (int64, []int, error) {
	if vertexCount < 2 {
		return 0, nil, ErrMinCutVertexCount
	}
	for _, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return 0, nil, ErrInvalidEdge
		}
		if edge.Weight < 0 {
			return 0, nil, ErrMinCutNegative
		}
	}
	maxInt := int(^uint(0) >> 1)
	if vertexCount > maxInt/vertexCount {
		return 0, nil, ErrMinCutMatrixSize
	}
	weights := make([]minCutWeight, vertexCount*vertexCount)
	for _, edge := range edges {
		if edge.From == edge.To {
			continue
		}
		weight := minCutWeight{low: uint64(edge.Weight)}
		forward := edge.From*vertexCount + edge.To
		backward := edge.To*vertexCount + edge.From
		weights[forward] = addMinCutWeight(weights[forward], weight)
		weights[backward] = addMinCutWeight(weights[backward], weight)
	}

	active := make([]int, vertexCount)
	groups := make([][]int, vertexCount)
	for vertex := 0; vertex < vertexCount; vertex++ {
		active[vertex] = vertex
		groups[vertex] = []int{vertex}
	}
	bestWeight := minCutWeight{}
	var bestSide []int
	hasBest := false

	for len(active) > 1 {
		added := make([]bool, vertexCount)
		connection := make([]minCutWeight, vertexCount)
		previous := -1
		for step := 0; step < len(active); step++ {
			selected := -1
			for _, vertex := range active {
				if added[vertex] {
					continue
				}
				if selected < 0 || minCutWeightLess(connection[selected], connection[vertex]) {
					selected = vertex
				}
			}

			if step == len(active)-1 {
				if !hasBest || minCutWeightLess(connection[selected], bestWeight) {
					bestWeight = connection[selected]
					bestSide = append(bestSide[:0], groups[selected]...)
					hasBest = true
				}
				for _, vertex := range active {
					if vertex == previous || vertex == selected {
						continue
					}
					merged := addMinCutWeight(weights[previous*vertexCount+vertex], weights[selected*vertexCount+vertex])
					weights[previous*vertexCount+vertex] = merged
					weights[vertex*vertexCount+previous] = merged
				}
				groups[previous] = append(groups[previous], groups[selected]...)
				activeIndex := 0
				for active[activeIndex] != selected {
					activeIndex++
				}
				active = append(active[:activeIndex], active[activeIndex+1:]...)
				break
			}

			added[selected] = true
			previous = selected
			for _, vertex := range active {
				if !added[vertex] {
					connection[vertex] = addMinCutWeight(connection[vertex], weights[selected*vertexCount+vertex])
				}
			}
		}
	}

	weight, ok := bestWeight.int64()
	if !ok {
		return 0, nil, ErrMinCutOverflow
	}
	sort.Ints(bestSide)
	return weight, bestSide, nil
}
