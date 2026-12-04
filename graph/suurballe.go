package graph

import (
	"errors"
	"math"

	"github.com/kokizzu/goadsl/collections"
)

var (
	ErrInvalidSuurballeTerminals = errors.New("graph: Suurballe requires distinct source and target vertices")
	ErrNoEdgeDisjointPathPair    = errors.New("graph: no edge-disjoint path pair exists")
	ErrSuurballeInvariant        = errors.New("graph: Suurballe residual path invariant failed")
	ErrSuurballeOverflow         = errors.New("graph: Suurballe path-pair cost exceeds int64")
)

// SuurballePath is a source-to-target path. Edges contains indexes into the
// WeightedEdge slice passed to SuurballeTwoEdgeDisjointPaths.
type SuurballePath struct {
	Vertices []int
	Edges    []int
	Weight   int64
}

// SuurballePathPair contains two minimum-total-weight, edge-disjoint paths.
type SuurballePathPair struct {
	Paths       [2]SuurballePath
	TotalWeight int64
}

type suurballeResidualArc struct {
	from, to int
	cost     int64
	edgeID   int
	reverse  bool
	next     int
}

// SuurballeTwoEdgeDisjointPaths finds two edge-disjoint directed source-to-
// target paths with minimum total weight. Edge weights must be nonnegative;
// parallel input edges are distinct and may be used by different paths. The
// result includes original edge indexes so parallel arcs remain distinguishable.
// It returns ErrNoEdgeDisjointPathPair when fewer than two paths exist.
func SuurballeTwoEdgeDisjointPaths(vertexCount int, edges []WeightedEdge, source, target int) (SuurballePathPair, error) {
	if vertexCount < 0 {
		return SuurballePathPair{}, ErrInvalidVertexCount
	}
	if source < 0 || source >= vertexCount {
		return SuurballePathPair{}, ErrInvalidSource
	}
	if target < 0 || target >= vertexCount {
		return SuurballePathPair{}, ErrInvalidTarget
	}
	if source == target {
		return SuurballePathPair{}, ErrInvalidSuurballeTerminals
	}
	outgoing := make([][]int, vertexCount)
	for edgeID, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return SuurballePathPair{}, ErrInvalidEdge
		}
		if edge.Weight < 0 {
			return SuurballePathPair{}, ErrNegativeWeight
		}
		outgoing[edge.From] = append(outgoing[edge.From], edgeID)
	}

	distance := make([]int64, vertexCount)
	previousEdge := make([]int, vertexCount)
	for vertex := range distance {
		distance[vertex], previousEdge[vertex] = math.MaxInt64, -1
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
		for _, edgeID := range outgoing[current.vertex] {
			edge := edges[edgeID]
			if current.distance > math.MaxInt64-edge.Weight {
				continue
			}
			candidateDistance := current.distance + edge.Weight
			if candidateDistance >= distance[edge.To] {
				continue
			}
			distance[edge.To], previousEdge[edge.To] = candidateDistance, edgeID
			queue.Push(candidate{vertex: edge.To, distance: candidateDistance})
		}
	}
	if distance[target] == math.MaxInt64 {
		return SuurballePathPair{}, ErrNoEdgeDisjointPathPair
	}

	firstEdges := make([]int, 0, vertexCount)
	for vertex, steps := target, 0; vertex != source && steps <= vertexCount; steps++ {
		edgeID := previousEdge[vertex]
		if edgeID < 0 || edges[edgeID].To != vertex {
			return SuurballePathPair{}, ErrSuurballeInvariant
		}
		firstEdges = append(firstEdges, edgeID)
		vertex = edges[edgeID].From
		if vertex == source {
			break
		}
		if steps == vertexCount {
			return SuurballePathPair{}, ErrSuurballeInvariant
		}
	}
	for left, right := 0, len(firstEdges)-1; left < right; left, right = left+1, right-1 {
		firstEdges[left], firstEdges[right] = firstEdges[right], firstEdges[left]
	}
	if len(firstEdges) == 0 || edges[firstEdges[0]].From != source || edges[firstEdges[len(firstEdges)-1]].To != target {
		return SuurballePathPair{}, ErrSuurballeInvariant
	}
	firstEdgeSet := make([]bool, len(edges))
	for _, edgeID := range firstEdges {
		firstEdgeSet[edgeID] = true
	}

	head := make([]int, vertexCount)
	for vertex := range head {
		head[vertex] = -1
	}
	residual := make([]suurballeResidualArc, 0, len(edges))
	addArc := func(from, to int, cost int64, edgeID int, reverse bool) {
		residual = append(residual, suurballeResidualArc{
			from: from, to: to, cost: cost, edgeID: edgeID, reverse: reverse, next: head[from],
		})
		head[from] = len(residual) - 1
	}
	for edgeID, edge := range edges {
		if firstEdgeSet[edgeID] {
			addArc(edge.To, edge.From, 0, edgeID, true)
			continue
		}
		if distance[edge.From] == math.MaxInt64 || distance[edge.From] > math.MaxInt64-edge.Weight {
			continue
		}
		through := distance[edge.From] + edge.Weight
		if through >= math.MaxInt64 || distance[edge.To] == math.MaxInt64 {
			continue
		}
		if through < distance[edge.To] {
			return SuurballePathPair{}, ErrSuurballeInvariant
		}
		addArc(edge.From, edge.To, through-distance[edge.To], edgeID, false)
	}

	secondDistance := make([]int64, vertexCount)
	secondPrevious := make([]int, vertexCount)
	for vertex := range secondDistance {
		secondDistance[vertex], secondPrevious[vertex] = math.MaxInt64, -1
	}
	secondDistance[source] = 0
	queue = collections.NewHeap(func(left, right candidate) bool {
		if left.distance != right.distance {
			return left.distance < right.distance
		}
		return left.vertex < right.vertex
	})
	queue.Push(candidate{vertex: source})
	for !queue.Empty() {
		current, _ := queue.Pop()
		if current.distance != secondDistance[current.vertex] {
			continue
		}
		for arcID := head[current.vertex]; arcID >= 0; arcID = residual[arcID].next {
			arc := residual[arcID]
			if current.distance > math.MaxInt64-arc.cost {
				continue
			}
			candidateDistance := current.distance + arc.cost
			if candidateDistance >= secondDistance[arc.to] {
				continue
			}
			secondDistance[arc.to], secondPrevious[arc.to] = candidateDistance, arcID
			queue.Push(candidate{vertex: arc.to, distance: candidateDistance})
		}
	}
	if secondDistance[target] == math.MaxInt64 {
		return SuurballePathPair{}, ErrNoEdgeDisjointPathPair
	}
	secondArcs := make([]int, 0, vertexCount)
	for vertex, steps := target, 0; vertex != source && steps <= vertexCount; steps++ {
		arcID := secondPrevious[vertex]
		if arcID < 0 || residual[arcID].to != vertex {
			return SuurballePathPair{}, ErrSuurballeInvariant
		}
		secondArcs = append(secondArcs, arcID)
		vertex = residual[arcID].from
		if vertex == source {
			break
		}
		if steps == vertexCount {
			return SuurballePathPair{}, ErrSuurballeInvariant
		}
	}
	for left, right := 0, len(secondArcs)-1; left < right; left, right = left+1, right-1 {
		secondArcs[left], secondArcs[right] = secondArcs[right], secondArcs[left]
	}
	if len(secondArcs) == 0 || residual[secondArcs[0]].from != source || residual[secondArcs[len(secondArcs)-1]].to != target {
		return SuurballePathPair{}, ErrSuurballeInvariant
	}

	usedEdges := append([]bool(nil), firstEdgeSet...)
	for _, arcID := range secondArcs {
		arc := residual[arcID]
		if arc.reverse {
			if !usedEdges[arc.edgeID] {
				return SuurballePathPair{}, ErrSuurballeInvariant
			}
			usedEdges[arc.edgeID] = false
			continue
		}
		if usedEdges[arc.edgeID] {
			return SuurballePathPair{}, ErrSuurballeInvariant
		}
		usedEdges[arc.edgeID] = true
	}
	paths, err := suurballeDecompose(usedEdges, outgoing, edges, source, target)
	if err != nil {
		return SuurballePathPair{}, err
	}
	if paths[0].Weight > math.MaxInt64-paths[1].Weight {
		return SuurballePathPair{}, ErrSuurballeOverflow
	}
	return SuurballePathPair{Paths: paths, TotalWeight: paths[0].Weight + paths[1].Weight}, nil
}

func suurballeDecompose(used []bool, outgoing [][]int, edges []WeightedEdge, source, target int) ([2]SuurballePath, error) {
	var result [2]SuurballePath
	for pathIndex := range result {
		previousEdge := make([]int, len(outgoing))
		visited := make([]bool, len(outgoing))
		for vertex := range previousEdge {
			previousEdge[vertex] = -1
		}
		visited[source] = true
		queue := []int{source}
		for head := 0; head < len(queue) && !visited[target]; head++ {
			vertex := queue[head]
			for _, edgeID := range outgoing[vertex] {
				if !used[edgeID] || visited[edges[edgeID].To] {
					continue
				}
				visited[edges[edgeID].To] = true
				previousEdge[edges[edgeID].To] = edgeID
				queue = append(queue, edges[edgeID].To)
			}
		}
		if !visited[target] {
			return [2]SuurballePath{}, ErrSuurballeInvariant
		}
		reverseEdges := make([]int, 0, len(outgoing))
		for vertex := target; vertex != source; {
			edgeID := previousEdge[vertex]
			if edgeID < 0 || edges[edgeID].To != vertex || !used[edgeID] {
				return [2]SuurballePath{}, ErrSuurballeInvariant
			}
			reverseEdges = append(reverseEdges, edgeID)
			used[edgeID] = false
			vertex = edges[edgeID].From
		}
		path := SuurballePath{Edges: make([]int, len(reverseEdges)), Vertices: make([]int, len(reverseEdges)+1)}
		path.Vertices[0] = source
		for position := range reverseEdges {
			edgeID := reverseEdges[len(reverseEdges)-1-position]
			path.Edges[position] = edgeID
			path.Vertices[position+1] = edges[edgeID].To
			if path.Weight > math.MaxInt64-edges[edgeID].Weight {
				return [2]SuurballePath{}, ErrSuurballeOverflow
			}
			path.Weight += edges[edgeID].Weight
		}
		result[pathIndex] = path
	}
	return result, nil
}
