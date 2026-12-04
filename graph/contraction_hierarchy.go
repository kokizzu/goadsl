package graph

import (
	"math"
	"sort"

	"github.com/kokizzu/goadsl/collections"
)

type contractionArc struct {
	from, to int
	weight   int64
	left     int
	right    int
}

type contractionCandidate struct {
	vertex   int
	distance int64
}

// ContractionHierarchy is an immutable shortcut graph for exact point-to-point
// queries on a directed graph with nonnegative int64 edge weights.
type ContractionHierarchy struct {
	vertexCount int
	rank        []int
	arcs        []contractionArc
	forward     [][]int
	backward    [][]int
}

// BuildContractionHierarchy builds an exact contraction hierarchy. It orders
// vertices by their initial incident degree, contracts them in that order, and
// uses bounded witness searches to add shortcuts when no equal-or-shorter path
// avoids the contracted vertex. The order affects hierarchy size and query
// speed, but not distances. Negative weights and invalid endpoints are rejected.
func BuildContractionHierarchy(vertexCount int, edges []WeightedEdge) (*ContractionHierarchy, error) {
	if vertexCount < 0 {
		return nil, ErrInvalidVertexCount
	}
	index := &ContractionHierarchy{
		vertexCount: vertexCount,
		rank:        make([]int, vertexCount),
		forward:     make([][]int, vertexCount),
		backward:    make([][]int, vertexCount),
	}
	outgoing := make([][]int, vertexCount)
	incoming := make([][]int, vertexCount)
	degree := make([]int, vertexCount)
	for _, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return nil, ErrInvalidEdge
		}
		if edge.Weight < 0 {
			return nil, ErrNegativeWeight
		}
		id := len(index.arcs)
		index.arcs = append(index.arcs, contractionArc{from: edge.From, to: edge.To, weight: edge.Weight, left: -1, right: -1})
		outgoing[edge.From] = append(outgoing[edge.From], id)
		incoming[edge.To] = append(incoming[edge.To], id)
		degree[edge.From]++
		degree[edge.To]++
	}

	order := make([]int, vertexCount)
	maximumDegree := 0
	for _, value := range degree {
		if value > maximumDegree {
			maximumDegree = value
		}
	}
	degreeCounts := make([]int, maximumDegree+1)
	for _, value := range degree {
		degreeCounts[value]++
	}
	position := 0
	for value := range degreeCounts {
		count := degreeCounts[value]
		degreeCounts[value] = position
		position += count
	}
	for vertex, value := range degree {
		order[degreeCounts[value]] = vertex
		degreeCounts[value]++
	}
	contracted := make([]bool, vertexCount)
	for rank, vertex := range order {
		incomingBest := make(map[int]int)
		outgoingBest := make(map[int]int)
		for _, id := range incoming[vertex] {
			arc := index.arcs[id]
			if contracted[arc.from] || arc.from == vertex {
				continue
			}
			previous, exists := incomingBest[arc.from]
			if !exists || arc.weight < index.arcs[previous].weight || arc.weight == index.arcs[previous].weight && id < previous {
				incomingBest[arc.from] = id
			}
		}
		for _, id := range outgoing[vertex] {
			arc := index.arcs[id]
			if contracted[arc.to] || arc.to == vertex {
				continue
			}
			previous, exists := outgoingBest[arc.to]
			if !exists || arc.weight < index.arcs[previous].weight || arc.weight == index.arcs[previous].weight && id < previous {
				outgoingBest[arc.to] = id
			}
		}
		sources := make([]int, 0, len(incomingBest))
		for source := range incomingBest {
			sources = append(sources, source)
		}
		sort.Ints(sources)
		destinations := make([]int, 0, len(outgoingBest))
		for destination := range outgoingBest {
			destinations = append(destinations, destination)
		}
		sort.Ints(destinations)
		witnessArcLimit := len(index.arcs)
		for _, source := range sources {
			inID := incomingBest[source]
			inArc := index.arcs[inID]
			limit := int64(0)
			for _, destination := range destinations {
				if source == destination {
					continue
				}
				outArc := index.arcs[outgoingBest[destination]]
				if candidate, ok := contractionAdd(inArc.weight, outArc.weight); ok && candidate > limit {
					limit = candidate
				}
			}
			witness := contractionWitnessDistances(index.arcs, outgoing, contracted, vertex, source, limit, witnessArcLimit)
			for _, destination := range destinations {
				if source == destination {
					continue
				}
				outID := outgoingBest[destination]
				outArc := index.arcs[outID]
				candidate, ok := contractionAdd(inArc.weight, outArc.weight)
				if !ok || witness[destination] <= candidate {
					continue
				}
				id := len(index.arcs)
				index.arcs = append(index.arcs, contractionArc{
					from:   source,
					to:     destination,
					weight: candidate,
					left:   inID,
					right:  outID,
				})
				outgoing[source] = append(outgoing[source], id)
				incoming[destination] = append(incoming[destination], id)
			}
		}
		contracted[vertex] = true
		index.rank[vertex] = rank
	}

	for id, arc := range index.arcs {
		if index.rank[arc.from] < index.rank[arc.to] {
			index.forward[arc.from] = append(index.forward[arc.from], id)
		} else if index.rank[arc.from] > index.rank[arc.to] {
			index.backward[arc.to] = append(index.backward[arc.to], id)
		}
	}
	return index, nil
}

// Distance returns the exact shortest-path distance between two vertices.
// It returns false for invalid vertices, unreachable targets, or paths whose
// distance is not representable below math.MaxInt64.
func (index *ContractionHierarchy) Distance(source, target int) (int64, bool) {
	meeting, distance, _, _, _, _ := index.querySearch(source, target, false)
	return distance, meeting >= 0
}

// Query returns one exact shortest path and its distance. Shortcut edges are
// expanded into original vertices. It returns false for invalid vertices or
// when no representable path reaches target.
func (index *ContractionHierarchy) Query(source, target int) ([]int, int64, bool) {
	meeting, distance, parent, parentArc, next, nextArc := index.querySearch(source, target, true)
	if meeting < 0 {
		return nil, distance, false
	}
	path := []int{source}
	reverseArcs := make([]int, 0)
	vertex := meeting
	for steps := 0; vertex != source && steps <= index.vertexCount; steps++ {
		if vertex < 0 || vertex >= index.vertexCount || parentArc[vertex] < 0 {
			return nil, 0, false
		}
		reverseArcs = append(reverseArcs, parentArc[vertex])
		vertex = parent[vertex]
	}
	if vertex != source {
		return nil, 0, false
	}
	for position := len(reverseArcs) - 1; position >= 0; position-- {
		path = index.expandArc(reverseArcs[position], path)
	}
	vertex = meeting
	for steps := 0; vertex != target && steps <= index.vertexCount; steps++ {
		if vertex < 0 || vertex >= index.vertexCount || nextArc[vertex] < 0 {
			return nil, 0, false
		}
		path = index.expandArc(nextArc[vertex], path)
		vertex = next[vertex]
	}
	if path[len(path)-1] != target {
		return nil, 0, false
	}
	return path, distance, true
}

func (index *ContractionHierarchy) querySearch(source, target int, trackPath bool) (int, int64, []int, []int, []int, []int) {
	if index == nil || source < 0 || source >= index.vertexCount || target < 0 || target >= index.vertexCount {
		return -1, math.MaxInt64, nil, nil, nil, nil
	}
	if source == target {
		if !trackPath {
			return source, 0, nil, nil, nil, nil
		}
		return source, 0, make([]int, index.vertexCount), make([]int, index.vertexCount), make([]int, index.vertexCount), make([]int, index.vertexCount)
	}
	distanceForward := make([]int64, index.vertexCount)
	distanceBackward := make([]int64, index.vertexCount)
	var parent, parentArc, next, nextArc []int
	if trackPath {
		parent, parentArc = make([]int, index.vertexCount), make([]int, index.vertexCount)
		next, nextArc = make([]int, index.vertexCount), make([]int, index.vertexCount)
	}
	for vertex := 0; vertex < index.vertexCount; vertex++ {
		distanceForward[vertex], distanceBackward[vertex] = math.MaxInt64, math.MaxInt64
		if trackPath {
			parent[vertex], parentArc[vertex], next[vertex], nextArc[vertex] = -1, -1, -1, -1
		}
	}
	distanceForward[source], distanceBackward[target] = 0, 0
	less := func(left, right contractionCandidate) bool {
		if left.distance != right.distance {
			return left.distance < right.distance
		}
		return left.vertex < right.vertex
	}
	forwardQueue, backwardQueue := collections.NewHeap(less), collections.NewHeap(less)
	forwardQueue.Push(contractionCandidate{vertex: source})
	backwardQueue.Push(contractionCandidate{vertex: target})
	meeting, best := -1, int64(math.MaxInt64)
	peekValid := func(queue *collections.Heap[contractionCandidate], distances []int64) (contractionCandidate, bool) {
		for {
			candidate, ok := queue.Peek()
			if !ok {
				return contractionCandidate{}, false
			}
			if candidate.distance == distances[candidate.vertex] {
				return candidate, true
			}
			queue.Pop()
		}
	}
	considerMeeting := func(vertex int) {
		if distanceForward[vertex] == math.MaxInt64 || distanceBackward[vertex] == math.MaxInt64 {
			return
		}
		candidate, ok := contractionAdd(distanceForward[vertex], distanceBackward[vertex])
		if ok && candidate < best {
			meeting, best = vertex, candidate
		}
	}
	for {
		forwardMin, hasForward := peekValid(forwardQueue, distanceForward)
		backwardMin, hasBackward := peekValid(backwardQueue, distanceBackward)
		if !hasForward && !hasBackward {
			break
		}
		if best < math.MaxInt64 && (!hasForward || forwardMin.distance >= best) && (!hasBackward || backwardMin.distance >= best) {
			break
		}
		forward := hasForward && (!hasBackward || less(forwardMin, backwardMin))
		queue, ownDistance := backwardQueue, distanceBackward
		adjacency := index.backward
		if forward {
			queue, ownDistance = forwardQueue, distanceForward
			adjacency = index.forward
		}
		current, _ := queue.Pop()
		considerMeeting(current.vertex)
		for _, id := range adjacency[current.vertex] {
			arc := index.arcs[id]
			neighbor := arc.from
			if forward {
				neighbor = arc.to
			}
			candidate, ok := contractionAdd(current.distance, arc.weight)
			if !ok || candidate >= ownDistance[neighbor] {
				continue
			}
			ownDistance[neighbor] = candidate
			if trackPath {
				if forward {
					parent[neighbor], parentArc[neighbor] = current.vertex, id
				} else {
					next[neighbor], nextArc[neighbor] = current.vertex, id
				}
			}
			queue.Push(contractionCandidate{vertex: neighbor, distance: candidate})
			considerMeeting(neighbor)
		}
	}
	return meeting, best, parent, parentArc, next, nextArc
}

func contractionWitnessDistances(arcs []contractionArc, outgoing [][]int, contracted []bool, banned, source int, limit int64, arcLimit int) []int64 {
	distance := make([]int64, len(outgoing))
	for vertex := range distance {
		distance[vertex] = math.MaxInt64
	}
	distance[source] = 0
	queue := collections.NewHeap(func(left, right contractionCandidate) bool {
		if left.distance != right.distance {
			return left.distance < right.distance
		}
		return left.vertex < right.vertex
	})
	queue.Push(contractionCandidate{vertex: source})
	for !queue.Empty() {
		current, _ := queue.Pop()
		if current.distance != distance[current.vertex] || current.distance > limit {
			continue
		}
		for _, id := range outgoing[current.vertex] {
			if id >= arcLimit {
				continue
			}
			arc := arcs[id]
			if arc.to == banned || contracted[arc.to] {
				continue
			}
			candidate, ok := contractionAdd(current.distance, arc.weight)
			if !ok || candidate > limit || candidate >= distance[arc.to] {
				continue
			}
			distance[arc.to] = candidate
			queue.Push(contractionCandidate{vertex: arc.to, distance: candidate})
		}
	}
	return distance
}

func contractionAdd(left, right int64) (int64, bool) {
	if left < 0 || right < 0 || left > math.MaxInt64-right {
		return 0, false
	}
	sum := left + right
	return sum, sum < math.MaxInt64
}

func (index *ContractionHierarchy) expandArc(id int, path []int) []int {
	stack := []int{id}
	for len(stack) > 0 {
		last := len(stack) - 1
		current := stack[last]
		stack = stack[:last]
		arc := index.arcs[current]
		if arc.left < 0 {
			path = append(path, arc.to)
			continue
		}
		stack = append(stack, arc.right, arc.left)
	}
	return path
}
