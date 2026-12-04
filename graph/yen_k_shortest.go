package graph

import (
	"encoding/binary"
	"errors"
	"math"
	"sort"

	"github.com/kokizzu/goadsl/collections"
)

var (
	ErrInvalidK        = errors.New("graph: path count must be nonnegative")
	ErrInvalidYenGraph = errors.New("graph: loopless path graph is nil")
)

// LooplessPath is a simple directed path and its total edge weight.
type LooplessPath struct {
	Vertices []int
	Distance int64
}

// LooplessPathGraph stores a validated, canonical directed graph for repeated
// K-shortest-path queries. Its adjacency is immutable after construction, so
// queries can run concurrently.
type LooplessPathGraph struct {
	adjacency [][]Edge
}

type looplessPathCandidate struct {
	path LooplessPath
}

// NewLooplessPathGraph validates and copies adjacency. Parallel arcs are
// reduced to their minimum weight, and each vertex's arcs are sorted by target.
func NewLooplessPathGraph(adjacency [][]Edge) (*LooplessPathGraph, error) {
	vertexCount := len(adjacency)
	canonical := make([][]Edge, vertexCount)
	for from, edges := range adjacency {
		minimum := make(map[int]int64, len(edges))
		for _, edge := range edges {
			if edge.To < 0 || edge.To >= vertexCount {
				return nil, ErrInvalidEdge
			}
			if edge.Weight < 0 {
				return nil, ErrNegativeWeight
			}
			if weight, exists := minimum[edge.To]; !exists || edge.Weight < weight {
				minimum[edge.To] = edge.Weight
			}
		}
		for to, weight := range minimum {
			canonical[from] = append(canonical[from], Edge{To: to, Weight: weight})
		}
		sort.Slice(canonical[from], func(i, j int) bool { return canonical[from][i].To < canonical[from][j].To })
	}
	return &LooplessPathGraph{adjacency: canonical}, nil
}

// KShortestLooplessPaths validates and copies adjacency, then returns up to k
// distinct minimum-cost vertex paths in nondecreasing cost order. Equal-cost
// paths are returned deterministically, but their order is not part of the API
// contract. Paths whose total weight cannot be represented below math.MaxInt64
// are ignored, matching Dijkstra's distance sentinel convention.
func KShortestLooplessPaths(adjacency [][]Edge, source, target, k int) ([]LooplessPath, error) {
	graph, err := NewLooplessPathGraph(adjacency)
	if err != nil {
		return nil, err
	}
	return graph.KShortestPaths(source, target, k)
}

// KShortestPaths returns up to k distinct minimum-cost loopless paths from
// source to target. The graph was validated by NewLooplessPathGraph.
func (graph *LooplessPathGraph) KShortestPaths(source, target, k int) ([]LooplessPath, error) {
	if graph == nil {
		return nil, ErrInvalidYenGraph
	}
	if k < 0 {
		return nil, ErrInvalidK
	}
	vertexCount := len(graph.adjacency)
	if source < 0 || source >= vertexCount {
		return nil, ErrInvalidSource
	}
	if target < 0 || target >= vertexCount {
		return nil, ErrInvalidTarget
	}
	if k == 0 {
		return []LooplessPath{}, nil
	}

	first, ok := looplessShortestPath(graph.adjacency, source, target, nil, nil, -1)
	if !ok {
		return []LooplessPath{}, nil
	}
	result := make([]LooplessPath, 0, min(k, 64))
	result = append(result, first)
	seen := map[string]struct{}{looplessPathKey(first.Vertices): {}}
	blockedVertices := make([]bool, vertexCount)
	blockedNext := make([]bool, vertexCount)
	queue := collections.NewHeap(func(left, right looplessPathCandidate) bool {
		return looplessPathLess(left.path, right.path)
	})

	for len(result) < k {
		previous := result[len(result)-1]
		for spurIndex := 0; spurIndex+1 < len(previous.Vertices); spurIndex++ {
			spur := previous.Vertices[spurIndex]
			root := previous.Vertices[:spurIndex+1]
			clear(blockedVertices)
			clear(blockedNext)
			for _, vertex := range root[:len(root)-1] {
				blockedVertices[vertex] = true
			}
			for _, accepted := range result {
				if len(accepted.Vertices) > spurIndex+1 && looplessPathHasPrefix(accepted.Vertices, root) {
					blockedNext[accepted.Vertices[spurIndex+1]] = true
				}
			}
			spurPath, ok := looplessShortestPath(graph.adjacency, spur, target, blockedVertices, blockedNext, spur)
			if !ok {
				continue
			}
			rootDistance, ok := looplessRootDistance(graph.adjacency, root)
			if !ok || rootDistance >= math.MaxInt64-spurPath.Distance {
				continue
			}
			combined := make([]int, 0, spurIndex+len(spurPath.Vertices)+1)
			combined = append(combined, root[:len(root)-1]...)
			combined = append(combined, spurPath.Vertices...)
			path := LooplessPath{Vertices: combined, Distance: rootDistance + spurPath.Distance}
			key := looplessPathKey(path.Vertices)
			if _, exists := seen[key]; exists {
				continue
			}
			seen[key] = struct{}{}
			queue.Push(looplessPathCandidate{path: path})
		}
		if queue.Empty() {
			break
		}
		next, _ := queue.Pop()
		result = append(result, next.path)
	}
	return result, nil
}

func looplessShortestPath(adjacency [][]Edge, source, target int, blockedVertices, blockedNext []bool, blockedFrom int) (LooplessPath, bool) {
	distance := make([]int64, len(adjacency))
	previous := make([]int, len(adjacency))
	for vertex := range distance {
		distance[vertex], previous[vertex] = math.MaxInt64, -1
	}
	distance[source] = 0
	queue := collections.NewHeap(func(left, right candidate) bool {
		if left.distance != right.distance {
			return left.distance < right.distance
		}
		return left.vertex < right.vertex
	})
	queue.Push(candidate{vertex: source})
	for !queue.Empty() {
		current, _ := queue.Pop()
		if current.distance != distance[current.vertex] {
			continue
		}
		if current.vertex == target {
			path, ok := Path(distance, previous, source, target)
			return LooplessPath{Vertices: path, Distance: current.distance}, ok
		}
		for _, edge := range adjacency[current.vertex] {
			if blockedVertices != nil && blockedVertices[edge.To] {
				continue
			}
			if current.vertex == blockedFrom && blockedNext != nil && blockedNext[edge.To] {
				continue
			}
			if current.distance > math.MaxInt64-edge.Weight {
				continue
			}
			candidateDistance := current.distance + edge.Weight
			if candidateDistance >= distance[edge.To] {
				continue
			}
			distance[edge.To] = candidateDistance
			previous[edge.To] = current.vertex
			queue.Push(candidate{vertex: edge.To, distance: candidateDistance})
		}
	}
	return LooplessPath{}, false
}

func looplessPathLess(left, right LooplessPath) bool {
	if left.Distance != right.Distance {
		return left.Distance < right.Distance
	}
	limit := min(len(left.Vertices), len(right.Vertices))
	for index := 0; index < limit; index++ {
		if left.Vertices[index] != right.Vertices[index] {
			return left.Vertices[index] < right.Vertices[index]
		}
	}
	return len(left.Vertices) < len(right.Vertices)
}

func looplessPathHasPrefix(path, prefix []int) bool {
	if len(path) < len(prefix) {
		return false
	}
	for index, vertex := range prefix {
		if path[index] != vertex {
			return false
		}
	}
	return true
}

func looplessRootDistance(adjacency [][]Edge, root []int) (int64, bool) {
	var distance int64
	for index := 1; index < len(root); index++ {
		edges := adjacency[root[index-1]]
		position := sort.Search(len(edges), func(i int) bool { return edges[i].To >= root[index] })
		if position == len(edges) || edges[position].To != root[index] {
			return 0, false
		}
		weight := edges[position].Weight
		if distance > math.MaxInt64-weight {
			return 0, false
		}
		distance += weight
	}
	return distance, true
}

func looplessPathKey(path []int) string {
	encoded := make([]byte, len(path)*8)
	for index, vertex := range path {
		binary.LittleEndian.PutUint64(encoded[index*8:], uint64(vertex))
	}
	return string(encoded)
}
