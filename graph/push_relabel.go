package graph

import (
	"errors"
	"math"
)

// ErrPushRelabelInvariant is returned if the residual graph violates a
// push-relabel invariant.
var ErrPushRelabelInvariant = errors.New("graph: push-relabel invariant violated")

type residualPushRelabelEdge struct {
	to       int
	capacity int64
}

// PushRelabel computes the maximum flow from source to sink with the
// highest-label push-relabel algorithm and the gap heuristic. Parallel,
// antiparallel, zero-capacity, and self-loop edges are supported. If source
// equals sink, the result is zero. Invalid input, a flow that does not fit in
// int64, or an internal excess overflow is reported as an error. The function
// does not modify edges. It runs in O(V²√E + VE) time and O(V+E) auxiliary
// space; for simple directed graphs the time bound simplifies to O(V²√E).
func PushRelabel(vertexCount int, edges []FlowEdge, source, sink int) (int64, error) {
	if source < 0 || source >= vertexCount {
		return 0, ErrInvalidSource
	}
	if sink < 0 || sink >= vertexCount {
		return 0, ErrInvalidSink
	}
	for _, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return 0, ErrInvalidEdge
		}
		if edge.Capacity < 0 {
			return 0, ErrInvalidCapacity
		}
	}
	if source == sink {
		return 0, nil
	}

	adjacency := make([][]int, vertexCount)
	residual := make([]residualPushRelabelEdge, 0, 2*len(edges))
	for _, edge := range edges {
		forward := len(residual)
		residual = append(residual,
			residualPushRelabelEdge{to: edge.To, capacity: edge.Capacity},
			residualPushRelabelEdge{to: edge.From},
		)
		adjacency[edge.From] = append(adjacency[edge.From], forward)
		adjacency[edge.To] = append(adjacency[edge.To], forward+1)
	}

	// Heights are bounded by 2V, including the source's initial height V.
	// Bucket heads and next links avoid allocating one slice per height.
	bucketHead := make([]int, 2*vertexCount+2)
	for height := range bucketHead {
		bucketHead[height] = -1
	}
	nextActive := make([]int, vertexCount)
	for vertex := range nextActive {
		nextActive[vertex] = -1
	}
	height := make([]int, vertexCount)
	height[source] = vertexCount
	heightCount := make([]int, len(bucketHead))
	heightCount[0] = vertexCount - 1
	heightCount[vertexCount] = 1
	currentEdge := make([]int, vertexCount)
	excess := make([]uint64, vertexCount)
	active := make([]bool, vertexCount)
	highest := -1

	enqueue := func(vertex int) {
		if vertex == source || vertex == sink || excess[vertex] == 0 || active[vertex] {
			return
		}
		active[vertex] = true
		h := height[vertex]
		nextActive[vertex] = bucketHead[h]
		bucketHead[h] = vertex
		if h > highest {
			highest = h
		}
	}
	rebuildBuckets := func() {
		for h := range bucketHead {
			bucketHead[h] = -1
		}
		highest = -1
		for vertex := range active {
			if !active[vertex] || excess[vertex] == 0 {
				continue
			}
			h := height[vertex]
			nextActive[vertex] = bucketHead[h]
			bucketHead[h] = vertex
			if h > highest {
				highest = h
			}
		}
	}

	// Saturate source arcs to establish an initial preflow. Unsigned excess
	// lets a vertex temporarily hold more than MaxInt64 and later return it.
	maxUint64 := ^uint64(0)
	for _, edgeID := range adjacency[source] {
		edge := residual[edgeID]
		if edge.to == source || edge.capacity == 0 {
			continue
		}
		amount := uint64(edge.capacity)
		if edge.to != source {
			if excess[edge.to] > maxUint64-amount {
				return 0, ErrFlowOverflow
			}
			if edge.to == sink && excess[sink] > uint64(math.MaxInt64)-amount {
				return 0, ErrFlowOverflow
			}
		}
		residual[edgeID].capacity = 0
		residual[edgeID^1].capacity = edge.capacity
		if edge.to != source {
			wasZero := excess[edge.to] == 0
			excess[edge.to] += amount
			if wasZero {
				enqueue(edge.to)
			}
		}
	}

	for highest >= 0 {
		for highest >= 0 && bucketHead[highest] < 0 {
			highest--
		}
		if highest < 0 {
			break
		}
		vertex := bucketHead[highest]
		bucketHead[highest] = nextActive[vertex]
		nextActive[vertex] = -1
		active[vertex] = false
		if height[vertex] != highest || excess[vertex] == 0 {
			enqueue(vertex)
			continue
		}

		for excess[vertex] > 0 {
			if currentEdge[vertex] < len(adjacency[vertex]) {
				edgeID := adjacency[vertex][currentEdge[vertex]]
				edge := residual[edgeID]
				if edge.capacity == 0 || height[vertex] != height[edge.to]+1 {
					currentEdge[vertex]++
					continue
				}

				amount := excess[vertex]
				if uint64(edge.capacity) < amount {
					amount = uint64(edge.capacity)
				}
				if edge.to != source {
					if excess[edge.to] > maxUint64-amount {
						return 0, ErrFlowOverflow
					}
					if edge.to == sink && excess[sink] > uint64(math.MaxInt64)-amount {
						return 0, ErrFlowOverflow
					}
				}
				delta := int64(amount)
				residual[edgeID].capacity -= delta
				residual[edgeID^1].capacity += delta
				excess[vertex] -= amount
				if edge.to != source {
					wasZero := excess[edge.to] == 0
					excess[edge.to] += amount
					if wasZero {
						enqueue(edge.to)
					}
				}
				continue
			}

			minimumHeight := len(bucketHead)
			for _, edgeID := range adjacency[vertex] {
				edge := residual[edgeID]
				if edge.capacity > 0 && height[edge.to] < minimumHeight {
					minimumHeight = height[edge.to]
				}
			}
			if minimumHeight == len(bucketHead) || minimumHeight+1 >= len(bucketHead) {
				return 0, ErrPushRelabelInvariant
			}
			oldHeight := height[vertex]
			heightCount[oldHeight]--
			height[vertex] = minimumHeight + 1
			heightCount[height[vertex]]++
			currentEdge[vertex] = 0

			// An empty layer below V proves that higher, finite labels cannot
			// reach the sink. Move those vertices above the source and rebuild
			// buckets because their active priorities changed.
			if oldHeight < vertexCount && heightCount[oldHeight] == 0 {
				for other := range height {
					if other == source || other == sink || height[other] <= oldHeight || height[other] >= vertexCount {
						continue
					}
					heightCount[height[other]]--
					height[other] = vertexCount + 1
					heightCount[height[other]]++
					currentEdge[other] = 0
				}
				rebuildBuckets()
			}
		}
	}

	return int64(excess[sink]), nil
}
