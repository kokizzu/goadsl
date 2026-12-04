package graph

import "slices"

type primArc struct {
	edgeIndex int
	next      int
}

type primVertexHeap struct {
	values    []int
	positions []int
}

// Prim returns a minimum spanning forest of an undirected graph and its total
// weight. It supports disconnected inputs, parallel edges, self-loops, and
// negative weights. The returned edges are ordered by weight, then endpoint.
// It runs in O((V + E) log V) time and O(V + E) auxiliary space.
func Prim(vertexCount int, edges []WeightedEdge) (int64, []WeightedEdge, error) {
	if vertexCount < 0 {
		return 0, nil, ErrInvalidVertexCount
	}
	for _, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return 0, nil, ErrInvalidEdge
		}
	}

	head := make([]int, vertexCount)
	for vertex := range head {
		head[vertex] = -1
	}
	arcs := make([]primArc, 0, len(edges)*2)
	for edgeIndex, edge := range edges {
		arcs = append(arcs, primArc{edgeIndex: edgeIndex, next: head[edge.From]})
		head[edge.From] = len(arcs) - 1
		arcs = append(arcs, primArc{edgeIndex: edgeIndex, next: head[edge.To]})
		head[edge.To] = len(arcs) - 1
	}

	visited := make([]bool, vertexCount)
	bestEdge := make([]int, vertexCount)
	for vertex := range bestEdge {
		bestEdge[vertex] = -1
	}
	heap := primVertexHeap{values: make([]int, 0, vertexCount), positions: make([]int, vertexCount)}
	for vertex := range heap.positions {
		heap.positions[vertex] = -1
	}
	forest := make([]WeightedEdge, 0, max(vertexCount-1, 0))
	var total signed128
	for start := 0; start < vertexCount; start++ {
		if visited[start] {
			continue
		}
		visited[start] = true
		primOfferNeighbors(start, head, arcs, edges, visited, bestEdge, &heap)
		for len(heap.values) > 0 {
			vertex := heap.pop(bestEdge, edges)
			if visited[vertex] {
				continue
			}
			visited[vertex] = true
			edgeIndex := bestEdge[vertex]
			bestEdge[vertex] = -1
			edge := edges[edgeIndex]
			forest = append(forest, edge)
			total.add(edge.Weight)
			primOfferNeighbors(vertex, head, arcs, edges, visited, bestEdge, &heap)
		}
	}

	slices.SortFunc(forest, compareWeightedEdge)
	weight, ok := total.toInt64()
	if !ok {
		return 0, nil, ErrWeightOverflow
	}
	return weight, forest, nil
}

func primOfferNeighbors(vertex int, head []int, arcs []primArc, edges []WeightedEdge, visited []bool, bestEdge []int, heap *primVertexHeap) {
	for arc := head[vertex]; arc >= 0; arc = arcs[arc].next {
		edgeIndex := arcs[arc].edgeIndex
		edge := edges[edgeIndex]
		neighbor := edge.From
		if neighbor == vertex {
			neighbor = edge.To
		} else {
			neighbor = edge.From
		}
		if visited[neighbor] {
			continue
		}
		if bestEdge[neighbor] >= 0 && compareWeightedEdge(edge, edges[bestEdge[neighbor]]) >= 0 {
			continue
		}
		bestEdge[neighbor] = edgeIndex
		heap.pushOrDecrease(neighbor, bestEdge, edges)
	}
}

func (heap *primVertexHeap) pushOrDecrease(vertex int, bestEdge []int, edges []WeightedEdge) {
	child := heap.positions[vertex]
	if child < 0 {
		heap.values = append(heap.values, vertex)
		child = len(heap.values) - 1
		heap.positions[vertex] = child
	}
	heap.siftUp(child, bestEdge, edges)
}

func (heap *primVertexHeap) siftUp(child int, bestEdge []int, edges []WeightedEdge) {
	for child > 0 {
		parent := (child - 1) / 2
		if !primVertexLess(heap.values[child], heap.values[parent], bestEdge, edges) {
			break
		}
		heap.values[child], heap.values[parent] = heap.values[parent], heap.values[child]
		heap.positions[heap.values[child]] = child
		heap.positions[heap.values[parent]] = parent
		child = parent
	}
}

func (heap *primVertexHeap) pop(bestEdge []int, edges []WeightedEdge) int {
	result := heap.values[0]
	last := heap.values[len(heap.values)-1]
	heap.values = heap.values[:len(heap.values)-1]
	heap.positions[result] = -1
	if len(heap.values) == 0 {
		return result
	}
	heap.values[0] = last
	heap.positions[last] = 0
	parent := 0
	for {
		left := parent*2 + 1
		if left >= len(heap.values) {
			break
		}
		best := left
		right := left + 1
		if right < len(heap.values) && primVertexLess(heap.values[right], heap.values[left], bestEdge, edges) {
			best = right
		}
		if !primVertexLess(heap.values[best], heap.values[parent], bestEdge, edges) {
			break
		}
		heap.values[parent], heap.values[best] = heap.values[best], heap.values[parent]
		heap.positions[heap.values[parent]] = parent
		heap.positions[heap.values[best]] = best
		parent = best
	}
	return result
}

func primVertexLess(left, right int, bestEdge []int, edges []WeightedEdge) bool {
	if order := compareWeightedEdge(edges[bestEdge[left]], edges[bestEdge[right]]); order != 0 {
		return order < 0
	}
	return left < right
}
