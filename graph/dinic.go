package graph

import (
	"errors"
	"math"
)

// ErrInvalidSink is returned when a sink vertex is outside the graph.
var ErrInvalidSink = errors.New("graph: sink vertex is out of range")

// ErrInvalidCapacity is returned when a flow edge has a negative capacity.
var ErrInvalidCapacity = errors.New("graph: capacity must be nonnegative")

// ErrFlowOverflow is returned when the maximum flow exceeds int64.
var ErrFlowOverflow = errors.New("graph: maximum flow exceeds int64")

// FlowEdge is a directed edge with a nonnegative capacity.
type FlowEdge struct {
	From     int
	To       int
	Capacity int64
}

type residualFlowEdge struct {
	to       int
	capacity int64
}

// Dinic computes the maximum flow from source to sink with Dinic's blocking
// flow algorithm. Parallel edges, antiparallel edges, and zero-capacity edges
// are supported. If source equals sink, the maximum flow is zero. The function
// returns errors for invalid vertices, negative capacities, or a flow value
// that cannot fit in int64. It runs in O(V²E) time and O(V+E) auxiliary space.
func Dinic(vertexCount int, edges []FlowEdge, source, sink int) (int64, error) {
	flow, _, err := dinicMaxFlow(vertexCount, edges, source, sink, false)
	return flow, err
}

// dinicWithCut returns the residual source side of a minimum cut along with
// the maximum flow. The public Dinic API intentionally exposes only the flow.
func dinicWithCut(vertexCount int, edges []FlowEdge, source, sink int) (int64, []bool, error) {
	return dinicMaxFlow(vertexCount, edges, source, sink, true)
}

func dinicMaxFlow(vertexCount int, edges []FlowEdge, source, sink int, includeSourceSide bool) (int64, []bool, error) {
	if source < 0 || source >= vertexCount {
		return 0, nil, ErrInvalidSource
	}
	if sink < 0 || sink >= vertexCount {
		return 0, nil, ErrInvalidSink
	}
	for _, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return 0, nil, ErrInvalidEdge
		}
		if edge.Capacity < 0 {
			return 0, nil, ErrInvalidCapacity
		}
	}
	if source == sink {
		if !includeSourceSide {
			return 0, nil, nil
		}
		sourceSide := make([]bool, vertexCount)
		sourceSide[source] = true
		return 0, sourceSide, nil
	}

	adjacency := make([][]int, vertexCount)
	residual := make([]residualFlowEdge, 0, 2*len(edges))
	for _, edge := range edges {
		forward := len(residual)
		residual = append(residual,
			residualFlowEdge{to: edge.To, capacity: edge.Capacity},
			residualFlowEdge{to: edge.From},
		)
		adjacency[edge.From] = append(adjacency[edge.From], forward)
		adjacency[edge.To] = append(adjacency[edge.To], forward+1)
	}

	level := make([]int, vertexCount)
	var maxFlow int64
	for {
		for vertex := range level {
			level[vertex] = -1
		}
		level[source] = 0
		queue := make([]int, 1, vertexCount)
		queue[0] = source
		for head := 0; head < len(queue); head++ {
			vertex := queue[head]
			for _, edgeID := range adjacency[vertex] {
				edge := residual[edgeID]
				if edge.capacity == 0 || level[edge.to] >= 0 {
					continue
				}
				level[edge.to] = level[vertex] + 1
				queue = append(queue, edge.to)
			}
		}
		if level[sink] < 0 {
			if !includeSourceSide {
				return maxFlow, nil, nil
			}
			sourceSide := make([]bool, vertexCount)
			for vertex, distance := range level {
				sourceSide[vertex] = distance >= 0
			}
			return maxFlow, sourceSide, nil
		}

		nextEdge := make([]int, vertexCount)
		var send func(int, int64) int64
		send = func(vertex int, limit int64) int64 {
			if vertex == sink {
				return limit
			}
			for nextEdge[vertex] < len(adjacency[vertex]) {
				edgeID := adjacency[vertex][nextEdge[vertex]]
				edge := residual[edgeID]
				if edge.capacity > 0 && level[edge.to] == level[vertex]+1 {
					available := limit
					if edge.capacity < available {
						available = edge.capacity
					}
					pushed := send(edge.to, available)
					if pushed > 0 {
						residual[edgeID].capacity -= pushed
						residual[edgeID^1].capacity += pushed
						return pushed
					}
				}
				nextEdge[vertex]++
			}
			return 0
		}
		for {
			pushed := send(source, math.MaxInt64)
			if pushed == 0 {
				break
			}
			if pushed > math.MaxInt64-maxFlow {
				return 0, nil, ErrFlowOverflow
			}
			maxFlow += pushed
		}
	}
}
