package graph

import (
	"math"

	"github.com/kokizzu/goadsl/collections"
)

// BidirectionalGraph stores forward and reverse adjacency lists for repeated
// point-to-point shortest-path queries. Its graph data is immutable after
// construction, so queries can run concurrently.
type BidirectionalGraph struct {
	forward [][]Edge
	reverse [][]Edge
}

// NewBidirectionalGraph validates the input and builds both adjacency lists.
// It returns an error for a negative vertex count, an invalid endpoint, or a
// negative weight.
func NewBidirectionalGraph(vertexCount int, edges []WeightedEdge) (*BidirectionalGraph, error) {
	if vertexCount < 0 {
		return nil, ErrInvalidVertexCount
	}
	graph := &BidirectionalGraph{
		forward: make([][]Edge, vertexCount),
		reverse: make([][]Edge, vertexCount),
	}
	for _, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return nil, ErrInvalidEdge
		}
		if edge.Weight < 0 {
			return nil, ErrNegativeWeight
		}
		graph.forward[edge.From] = append(graph.forward[edge.From], Edge{To: edge.To, Weight: edge.Weight})
		graph.reverse[edge.To] = append(graph.reverse[edge.To], Edge{To: edge.From, Weight: edge.Weight})
	}
	return graph, nil
}

// Distance returns the exact shortest-path distance from source to target.
// It returns false for invalid vertices, unreachable targets, or paths whose
// distance is not representable below math.MaxInt64. The query uses two
// Dijkstra searches and stops once their queue bounds prove the best route.
func (graph *BidirectionalGraph) Distance(source, target int) (int64, bool) {
	meeting, distance, _, _, _ := graph.querySearch(source, target, false)
	return distance, meeting >= 0
}

// Query returns one exact shortest route and its distance. It returns false
// for invalid vertices, unreachable targets, or an unrepresentable distance.
func (graph *BidirectionalGraph) Query(source, target int) ([]int, int64, bool) {
	meeting, distance, parent, next, ok := graph.querySearch(source, target, true)
	if !ok {
		return nil, distance, false
	}
	path := []int{source}
	reversePath := make([]int, 0)
	vertex := meeting
	for steps := 0; vertex != source && steps <= len(graph.forward); steps++ {
		if vertex < 0 || vertex >= len(graph.forward) || parent[vertex] < 0 {
			return nil, 0, false
		}
		reversePath = append(reversePath, vertex)
		vertex = parent[vertex]
	}
	if vertex != source {
		return nil, 0, false
	}
	for position := len(reversePath) - 1; position >= 0; position-- {
		path = append(path, reversePath[position])
	}
	vertex = meeting
	for steps := 0; vertex != target && steps <= len(graph.forward); steps++ {
		if vertex < 0 || vertex >= len(graph.forward) || next[vertex] < 0 {
			return nil, 0, false
		}
		vertex = next[vertex]
		path = append(path, vertex)
	}
	if path[len(path)-1] != target {
		return nil, 0, false
	}
	return path, distance, true
}

func (graph *BidirectionalGraph) querySearch(source, target int, trackPath bool) (int, int64, []int, []int, bool) {
	if graph == nil || source < 0 || source >= len(graph.forward) || target < 0 || target >= len(graph.forward) {
		return -1, math.MaxInt64, nil, nil, false
	}
	if source == target {
		if !trackPath {
			return source, 0, nil, nil, true
		}
		return source, 0, make([]int, len(graph.forward)), make([]int, len(graph.forward)), true
	}

	distanceForward := make([]int64, len(graph.forward))
	distanceBackward := make([]int64, len(graph.forward))
	var parent, next []int
	if trackPath {
		parent, next = make([]int, len(graph.forward)), make([]int, len(graph.forward))
	}
	for vertex := range graph.forward {
		distanceForward[vertex], distanceBackward[vertex] = math.MaxInt64, math.MaxInt64
		if trackPath {
			parent[vertex], next[vertex] = -1, -1
		}
	}
	distanceForward[source], distanceBackward[target] = 0, 0
	less := func(left, right candidate) bool {
		if left.distance != right.distance {
			return left.distance < right.distance
		}
		return left.vertex < right.vertex
	}
	forwardQueue, backwardQueue := collections.NewHeap(less), collections.NewHeap(less)
	forwardQueue.Push(candidate{vertex: source})
	backwardQueue.Push(candidate{vertex: target})
	meeting, best := -1, int64(math.MaxInt64)
	peekValid := func(queue *collections.Heap[candidate], distances []int64) (candidate, bool) {
		for {
			item, ok := queue.Peek()
			if !ok {
				return candidate{}, false
			}
			if item.distance == distances[item.vertex] {
				return item, true
			}
			queue.Pop()
		}
	}
	considerMeeting := func(vertex int) {
		if distanceForward[vertex] == math.MaxInt64 || distanceBackward[vertex] == math.MaxInt64 {
			return
		}
		distance, ok := bidirectionalAdd(distanceForward[vertex], distanceBackward[vertex])
		if ok && distance < best {
			meeting, best = vertex, distance
		}
	}

	for {
		forwardMin, hasForward := peekValid(forwardQueue, distanceForward)
		backwardMin, hasBackward := peekValid(backwardQueue, distanceBackward)
		if !hasForward || !hasBackward {
			break
		}
		if best < math.MaxInt64 {
			lowerBound, ok := bidirectionalAdd(forwardMin.distance, backwardMin.distance)
			if !ok || lowerBound >= best {
				break
			}
		}
		forward := less(forwardMin, backwardMin)
		queue, ownDistance := backwardQueue, distanceBackward
		adjacency := graph.reverse
		if forward {
			queue, ownDistance = forwardQueue, distanceForward
			adjacency = graph.forward
		}
		current, _ := queue.Pop()
		considerMeeting(current.vertex)
		for _, edge := range adjacency[current.vertex] {
			candidateDistance, ok := bidirectionalAdd(current.distance, edge.Weight)
			if !ok || candidateDistance >= ownDistance[edge.To] {
				continue
			}
			ownDistance[edge.To] = candidateDistance
			if trackPath {
				if forward {
					parent[edge.To] = current.vertex
				} else {
					next[edge.To] = current.vertex
				}
			}
			queue.Push(candidate{vertex: edge.To, distance: candidateDistance})
			considerMeeting(edge.To)
		}
	}
	if meeting < 0 {
		return -1, math.MaxInt64, parent, next, false
	}
	return meeting, best, parent, next, true
}

func bidirectionalAdd(left, right int64) (int64, bool) {
	if left < 0 || right < 0 || left > math.MaxInt64-right {
		return 0, false
	}
	sum := left + right
	return sum, sum < math.MaxInt64
}
