package graph

import (
	"container/heap"
	"errors"
	"math"
)

var (
	ErrInvalidFlowLimit  = errors.New("graph: flow limit must be nonnegative")
	ErrNegativeCostCycle = errors.New("graph: minimum-cost flow requires no negative-cost cycle")
	ErrCostFlowOverflow  = errors.New("graph: minimum-cost flow arithmetic exceeds int64")
	ErrCostFlowInvariant = errors.New("graph: minimum-cost flow residual invariant failed")
)

// CostFlowEdge is a directed edge with an integral capacity and signed unit cost.
type CostFlowEdge struct {
	From     int
	To       int
	Capacity int64
	Cost     int64
}

type residualCostFlowEdge struct {
	from, to, next int
	capacity, cost int64
}

type costFlowDistance struct {
	vertex   int
	distance int64
}

type costFlowDistanceHeap []costFlowDistance

func (queue costFlowDistanceHeap) Len() int { return len(queue) }
func (queue costFlowDistanceHeap) Less(i, j int) bool {
	if queue[i].distance != queue[j].distance {
		return queue[i].distance < queue[j].distance
	}
	return queue[i].vertex < queue[j].vertex
}
func (queue costFlowDistanceHeap) Swap(i, j int) { queue[i], queue[j] = queue[j], queue[i] }
func (queue *costFlowDistanceHeap) Push(value any) {
	*queue = append(*queue, value.(costFlowDistance))
}
func (queue *costFlowDistanceHeap) Pop() any {
	old := *queue
	last := len(old) - 1
	value := old[last]
	*queue = old[:last]
	return value
}

// MinCostMaxFlow sends up to limit units from source to sink and returns the
// maximum flow not exceeding that limit together with its minimum total cost.
// Signed edge costs are supported when the initial residual graph has no
// negative-cost cycle. Any error returns zero flow and zero cost. Source equal
// to sink produces zero flow. The successive-shortest-path algorithm uses
// Bellman-Ford potentials once, then Dijkstra on nonnegative reduced costs;
// with A augmentations and a duplicate-entry heap it takes O(VE + A E log E)
// time and O(V+E) space.
func MinCostMaxFlow(vertexCount int, input []CostFlowEdge, source, sink int, limit int64) (flow, cost int64, err error) {
	if vertexCount < 0 {
		return 0, 0, ErrInvalidVertexCount
	}
	if source < 0 || source >= vertexCount {
		return 0, 0, ErrInvalidSource
	}
	if sink < 0 || sink >= vertexCount {
		return 0, 0, ErrInvalidSink
	}
	if limit < 0 {
		return 0, 0, ErrInvalidFlowLimit
	}
	for _, edge := range input {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return 0, 0, ErrInvalidEdge
		}
		if edge.Capacity < 0 {
			return 0, 0, ErrInvalidCapacity
		}
		if edge.Cost == math.MinInt64 {
			return 0, 0, ErrCostFlowOverflow
		}
	}
	if source == sink || limit == 0 {
		return 0, 0, nil
	}

	head := make([]int, vertexCount)
	for vertex := range head {
		head[vertex] = -1
	}
	residual := make([]residualCostFlowEdge, 0, 2*len(input))
	for _, edge := range input {
		forward := len(residual)
		fromHead, toHead := head[edge.From], head[edge.To]
		residual = append(residual,
			residualCostFlowEdge{from: edge.From, to: edge.To, next: fromHead, capacity: edge.Capacity, cost: edge.Cost},
			residualCostFlowEdge{from: edge.To, to: edge.From, next: toHead, cost: -edge.Cost},
		)
		if edge.From == edge.To {
			residual[forward+1].next = forward
			head[edge.From] = forward + 1
		} else {
			head[edge.From] = forward
			head[edge.To] = forward + 1
		}
	}

	// A virtual zero-cost source to every vertex gives feasible initial
	// potentials and detects negative cycles, including disconnected ones.
	potential := make([]int64, vertexCount)
	for pass := 0; pass < vertexCount; pass++ {
		changed := false
		for _, edge := range residual {
			if edge.capacity == 0 {
				continue
			}
			candidate, ok := checkedCostFlowAdd(potential[edge.from], edge.cost)
			if !ok {
				return 0, 0, ErrCostFlowOverflow
			}
			if candidate < potential[edge.to] {
				potential[edge.to] = candidate
				changed = true
			}
		}
		if !changed {
			break
		}
		if pass == vertexCount-1 {
			return 0, 0, ErrNegativeCostCycle
		}
	}

	for flow < limit {
		distance := make([]int64, vertexCount)
		reached := make([]bool, vertexCount)
		previousEdge := make([]int, vertexCount)
		for vertex := range previousEdge {
			previousEdge[vertex] = -1
		}
		distance[source], reached[source] = 0, true
		queue := &costFlowDistanceHeap{{vertex: source}}
		heap.Init(queue)
		for queue.Len() > 0 {
			current := heap.Pop(queue).(costFlowDistance)
			if !reached[current.vertex] || current.distance != distance[current.vertex] {
				continue
			}
			for edgeID := head[current.vertex]; edgeID >= 0; edgeID = residual[edgeID].next {
				edge := residual[edgeID]
				if edge.capacity == 0 {
					continue
				}
				reduced, ok := checkedCostFlowAdd(edge.cost, potential[edge.from])
				if !ok {
					return 0, 0, ErrCostFlowOverflow
				}
				reduced, ok = checkedCostFlowSubtract(reduced, potential[edge.to])
				if !ok {
					return 0, 0, ErrCostFlowOverflow
				}
				if reduced < 0 {
					return 0, 0, ErrCostFlowInvariant
				}
				candidate, ok := checkedCostFlowAdd(current.distance, reduced)
				if !ok {
					return 0, 0, ErrCostFlowOverflow
				}
				if !reached[edge.to] || candidate < distance[edge.to] {
					distance[edge.to] = candidate
					reached[edge.to] = true
					previousEdge[edge.to] = edgeID
					heap.Push(queue, costFlowDistance{vertex: edge.to, distance: candidate})
				}
			}
		}
		if !reached[sink] {
			break
		}
		for vertex, isReached := range reached {
			if isReached {
				updated, ok := checkedCostFlowAdd(potential[vertex], distance[vertex])
				if !ok {
					return 0, 0, ErrCostFlowOverflow
				}
				potential[vertex] = updated
			}
		}

		amount := limit - flow
		pathCost := int64(0)
		for vertex := sink; vertex != source; {
			edgeID := previousEdge[vertex]
			if edgeID < 0 {
				return 0, 0, ErrCostFlowInvariant
			}
			edge := residual[edgeID]
			if edge.capacity < amount {
				amount = edge.capacity
			}
			var ok bool
			pathCost, ok = checkedCostFlowAdd(pathCost, edge.cost)
			if !ok {
				return 0, 0, ErrCostFlowOverflow
			}
			vertex = edge.from
		}
		if amount <= 0 {
			return 0, 0, ErrCostFlowInvariant
		}
		costChange, ok := checkedCostFlowMultiplyByPositive(pathCost, amount)
		if !ok {
			return 0, 0, ErrCostFlowOverflow
		}
		newCost, ok := checkedCostFlowAdd(cost, costChange)
		if !ok {
			return 0, 0, ErrCostFlowOverflow
		}
		for vertex := sink; vertex != source; {
			edgeID := previousEdge[vertex]
			residual[edgeID].capacity -= amount
			residual[edgeID^1].capacity += amount
			vertex = residual[edgeID].from
		}
		flow += amount
		cost = newCost
	}
	return flow, cost, nil
}

func checkedCostFlowAdd(left, right int64) (int64, bool) {
	if right > 0 && left > math.MaxInt64-right || right < 0 && left < math.MinInt64-right {
		return 0, false
	}
	return left + right, true
}

func checkedCostFlowSubtract(left, right int64) (int64, bool) {
	if right > 0 && left < math.MinInt64+right || right < 0 && left > math.MaxInt64+right {
		return 0, false
	}
	return left - right, true
}

func checkedCostFlowMultiplyByPositive(value, multiplier int64) (int64, bool) {
	if multiplier <= 0 {
		return 0, false
	}
	if value > 0 && value > math.MaxInt64/multiplier || value < 0 && value < math.MinInt64/multiplier {
		return 0, false
	}
	return value * multiplier, true
}
