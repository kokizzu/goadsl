package graph

import "math"

type landmarkCandidate struct {
	vertex   int
	distance int64
	estimate int64
}

// LandmarkIndex stores exact distances from and to selected vertices for
// ALT (A*, landmarks, and triangle inequality) queries on a directed graph.
// The index is immutable after construction and safe for concurrent queries.
type LandmarkIndex struct {
	graph        *BidirectionalGraph
	landmarks    []int
	fromLandmark [][]int64
	toLandmark   [][]int64
}

// NewLandmarkIndex validates the graph and builds forward and reverse
// shortest-path tables for each landmark. Duplicate landmarks are ignored in
// their first-seen order. An empty landmark list is valid and falls back to
// ordinary A* with a zero heuristic.
func NewLandmarkIndex(vertexCount int, edges []WeightedEdge, landmarks []int) (*LandmarkIndex, error) {
	graph, err := NewBidirectionalGraph(vertexCount, edges)
	if err != nil {
		return nil, err
	}
	index := &LandmarkIndex{graph: graph}
	seen := make([]bool, vertexCount)
	for _, landmark := range landmarks {
		if landmark < 0 || landmark >= vertexCount {
			return nil, ErrInvalidSource
		}
		if seen[landmark] {
			continue
		}
		seen[landmark] = true
		from, _, err := Dijkstra(graph.forward, landmark)
		if err != nil {
			return nil, err
		}
		to, _, err := Dijkstra(graph.reverse, landmark)
		if err != nil {
			return nil, err
		}
		index.landmarks = append(index.landmarks, landmark)
		index.fromLandmark = append(index.fromLandmark, from)
		index.toLandmark = append(index.toLandmark, to)
	}
	return index, nil
}

// LandmarkCount returns the number of distinct landmarks stored in the index.
func (index *LandmarkIndex) LandmarkCount() int {
	if index == nil {
		return 0
	}
	return len(index.landmarks)
}

// Distance returns the exact shortest-path distance from source to target.
// It returns false for invalid vertices, unreachable targets, or paths whose
// distance is not representable below math.MaxInt64.
func (index *LandmarkIndex) Distance(source, target int) (int64, bool) {
	distance, _, ok := index.querySearch(source, target, false)
	return distance, ok
}

// Query returns one exact shortest route and its distance. The ALT heuristic
// is the maximum directed triangle-inequality lower bound from any landmark.
func (index *LandmarkIndex) Query(source, target int) ([]int, int64, bool) {
	distance, path, ok := index.querySearch(source, target, true)
	return path, distance, ok
}

func (index *LandmarkIndex) querySearch(source, target int, trackPath bool) (int64, []int, bool) {
	if index == nil || index.graph == nil || source < 0 || source >= len(index.graph.forward) || target < 0 || target >= len(index.graph.forward) {
		return math.MaxInt64, nil, false
	}
	if source == target {
		if trackPath {
			return 0, []int{source}, true
		}
		return 0, nil, true
	}
	distance := make([]int64, len(index.graph.forward))
	var parent []int
	if trackPath {
		parent = make([]int, len(index.graph.forward))
	}
	for vertex := range distance {
		distance[vertex] = math.MaxInt64
		if trackPath {
			parent[vertex] = -1
		}
	}
	distance[source] = 0
	queue := newLandmarkHeap()
	initialEstimate, ok := landmarkAdd(0, index.heuristic(source, target))
	if !ok {
		return math.MaxInt64, nil, false
	}
	queue.push(landmarkCandidate{vertex: source, estimate: initialEstimate})
	for queue.len() > 0 {
		current := queue.pop()
		if current.distance != distance[current.vertex] {
			continue
		}
		if current.vertex == target {
			if !trackPath {
				return current.distance, nil, true
			}
			path := make([]int, 0)
			for vertex, steps := target, 0; vertex != -1 && steps <= len(distance); vertex, steps = parent[vertex], steps+1 {
				if vertex < 0 || vertex >= len(distance) {
					return 0, nil, false
				}
				path = append(path, vertex)
				if vertex == source {
					break
				}
			}
			if path[len(path)-1] != source {
				return 0, nil, false
			}
			for left, right := 0, len(path)-1; left < right; left, right = left+1, right-1 {
				path[left], path[right] = path[right], path[left]
			}
			return current.distance, path, true
		}
		for _, edge := range index.graph.forward[current.vertex] {
			candidateDistance, ok := landmarkAdd(current.distance, edge.Weight)
			if !ok || candidateDistance >= distance[edge.To] {
				continue
			}
			estimate, ok := landmarkAdd(candidateDistance, index.heuristic(edge.To, target))
			if !ok {
				continue
			}
			distance[edge.To] = candidateDistance
			if trackPath {
				parent[edge.To] = current.vertex
			}
			queue.push(landmarkCandidate{vertex: edge.To, distance: candidateDistance, estimate: estimate})
		}
	}
	return math.MaxInt64, nil, false
}

func (index *LandmarkIndex) heuristic(vertex, target int) int64 {
	var best int64
	for landmark := range index.landmarks {
		landmarkToTarget := index.fromLandmark[landmark][target]
		landmarkToVertex := index.fromLandmark[landmark][vertex]
		if landmarkToTarget != math.MaxInt64 && landmarkToVertex != math.MaxInt64 && landmarkToTarget > landmarkToVertex {
			best = max(best, landmarkToTarget-landmarkToVertex)
		}
		vertexToLandmark := index.toLandmark[landmark][vertex]
		targetToLandmark := index.toLandmark[landmark][target]
		if vertexToLandmark != math.MaxInt64 && targetToLandmark != math.MaxInt64 && vertexToLandmark > targetToLandmark {
			best = max(best, vertexToLandmark-targetToLandmark)
		}
	}
	return best
}

func landmarkAdd(left, right int64) (int64, bool) {
	if left < 0 || right < 0 || left > math.MaxInt64-right {
		return 0, false
	}
	sum := left + right
	return sum, sum < math.MaxInt64
}

type landmarkHeap struct{ values []landmarkCandidate }

func newLandmarkHeap() *landmarkHeap { return &landmarkHeap{} }

func (heap *landmarkHeap) len() int { return len(heap.values) }

func (heap *landmarkHeap) push(value landmarkCandidate) {
	heap.values = append(heap.values, value)
	for child := len(heap.values) - 1; child > 0; {
		parent := (child - 1) / 2
		if !landmarkCandidateLess(heap.values[child], heap.values[parent]) {
			break
		}
		heap.values[parent], heap.values[child] = heap.values[child], heap.values[parent]
		child = parent
	}
}

func (heap *landmarkHeap) pop() landmarkCandidate {
	value := heap.values[0]
	last := len(heap.values) - 1
	heap.values[0] = heap.values[last]
	heap.values = heap.values[:last]
	for parent := 0; ; {
		left := parent*2 + 1
		if left >= len(heap.values) {
			break
		}
		best := left
		if right := left + 1; right < len(heap.values) && landmarkCandidateLess(heap.values[right], heap.values[left]) {
			best = right
		}
		if !landmarkCandidateLess(heap.values[best], heap.values[parent]) {
			break
		}
		heap.values[parent], heap.values[best] = heap.values[best], heap.values[parent]
		parent = best
	}
	return value
}

func landmarkCandidateLess(left, right landmarkCandidate) bool {
	if left.estimate != right.estimate {
		return left.estimate < right.estimate
	}
	if left.distance != right.distance {
		return left.distance < right.distance
	}
	return left.vertex < right.vertex
}
