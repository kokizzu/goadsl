package graph

import (
	"errors"
	"math"
)

var (
	ErrArborescenceRoot           = errors.New("graph: arborescence root is out of range")
	ErrNoArborescence             = errors.New("graph: no rooted spanning arborescence exists")
	ErrArborescenceWeightOverflow = errors.New("graph: arborescence weight exceeds int64")
)

// Arborescence is a minimum-weight directed spanning tree rooted at Root.
// Parent and ParentEdge have one entry per vertex; both entries for Root are
// -1. ParentEdge contains indexes into the input edge slice.
type Arborescence struct {
	Root       int
	Weight     int64
	Parent     []int
	ParentEdge []int
}

type arborescenceWeight struct {
	high int64
	low  uint64
}

func arborescenceWeightFromInt64(value int64) arborescenceWeight {
	return arborescenceWeight{high: value >> 63, low: uint64(value)}
}

func (weight arborescenceWeight) subtract(other arborescenceWeight) arborescenceWeight {
	borrow := int64(0)
	if weight.low < other.low {
		borrow = 1
	}
	return arborescenceWeight{high: weight.high - other.high - borrow, low: weight.low - other.low}
}

func (weight arborescenceWeight) addInt64(value int64) arborescenceWeight {
	low := weight.low + uint64(value)
	carry := int64(0)
	if low < weight.low {
		carry = 1
	}
	return arborescenceWeight{high: weight.high + (value >> 63) + carry, low: low}
}

func (weight arborescenceWeight) less(other arborescenceWeight) bool {
	if weight.high != other.high {
		return weight.high < other.high
	}
	return weight.low < other.low
}

func (weight arborescenceWeight) int64() (int64, bool) {
	if weight.high == 0 && weight.low <= math.MaxInt64 {
		return int64(weight.low), true
	}
	if weight.high == -1 && weight.low >= uint64(1)<<63 {
		return int64(weight.low), true
	}
	return 0, false
}

type arborescenceEdge struct {
	from         int
	to           int
	weight       arborescenceWeight
	originalEdge int
}

type arborescenceLevel struct {
	edges                 []arborescenceEdge
	incoming              []int
	contractedVertexCount int
	contractedRoot        int
	nextEdgePrevious      []int
}

// MinimumArborescence finds the minimum-weight directed spanning tree rooted
// at root using Chu–Liu/Edmonds cycle contraction. Negative and parallel edges
// are supported; self-loops and edges entering the root are ignored. It returns
// ErrNoArborescence when some vertex cannot be reached from root. Cycle edge
// reductions use signed 128-bit intermediates so valid int64 inputs are not
// rejected when an intermediate reduced cost exceeds int64. The total must
// still fit in int64. Time is O(VE); retaining contraction levels uses O(VE)
// additional space in the worst case.
func MinimumArborescence(vertexCount, root int, edges []WeightedEdge) (Arborescence, error) {
	if vertexCount < 0 {
		return Arborescence{}, ErrInvalidVertexCount
	}
	if root < 0 || root >= vertexCount {
		return Arborescence{}, ErrArborescenceRoot
	}
	currentEdges := make([]arborescenceEdge, len(edges))
	for index, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return Arborescence{}, ErrInvalidEdge
		}
		currentEdges[index] = arborescenceEdge{
			from: edge.From, to: edge.To, weight: arborescenceWeightFromInt64(edge.Weight), originalEdge: index,
		}
	}

	currentVertexCount, currentRoot := vertexCount, root
	levels := make([]arborescenceLevel, 0)
	var selected []int
	for {
		incoming := make([]int, currentVertexCount)
		for vertex := range incoming {
			incoming[vertex] = -1
		}
		for edgeIndex, edge := range currentEdges {
			if edge.to == currentRoot || edge.from == edge.to {
				continue
			}
			previous := incoming[edge.to]
			if previous < 0 || edge.weight.less(currentEdges[previous].weight) ||
				(!currentEdges[previous].weight.less(edge.weight) && edge.originalEdge < currentEdges[previous].originalEdge) {
				incoming[edge.to] = edgeIndex
			}
		}
		for vertex, edgeIndex := range incoming {
			if vertex != currentRoot && edgeIndex < 0 {
				return Arborescence{}, ErrNoArborescence
			}
		}

		component := make([]int, currentVertexCount)
		seen := make([]int, currentVertexCount)
		for vertex := range component {
			component[vertex], seen[vertex] = -1, -1
		}
		cycleCount := 0
		for start := 0; start < currentVertexCount; start++ {
			vertex := start
			for vertex != currentRoot && component[vertex] < 0 && seen[vertex] != start {
				seen[vertex] = start
				vertex = currentEdges[incoming[vertex]].from
			}
			if vertex == currentRoot || component[vertex] >= 0 {
				continue
			}
			member := vertex
			for {
				component[member] = cycleCount
				member = currentEdges[incoming[member]].from
				if member == vertex {
					break
				}
			}
			cycleCount++
		}
		if cycleCount == 0 {
			selected = incoming
			break
		}

		componentCount := cycleCount
		for vertex := range component {
			if component[vertex] < 0 {
				component[vertex] = componentCount
				componentCount++
			}
		}
		contractedRoot := component[currentRoot]
		nextEdges := make([]arborescenceEdge, 0, len(currentEdges))
		nextEdgePrevious := make([]int, 0, len(currentEdges))
		for edgeIndex, edge := range currentEdges {
			from, to := component[edge.from], component[edge.to]
			if from == to || to == contractedRoot {
				continue
			}
			adjusted := edge.weight.subtract(currentEdges[incoming[edge.to]].weight)
			nextEdges = append(nextEdges, arborescenceEdge{
				from: from, to: to, weight: adjusted, originalEdge: edge.originalEdge,
			})
			nextEdgePrevious = append(nextEdgePrevious, edgeIndex)
		}
		levels = append(levels, arborescenceLevel{
			edges: currentEdges, incoming: incoming,
			contractedVertexCount: componentCount, contractedRoot: contractedRoot, nextEdgePrevious: nextEdgePrevious,
		})
		currentVertexCount, currentRoot, currentEdges = componentCount, contractedRoot, nextEdges
	}

	for levelIndex := len(levels) - 1; levelIndex >= 0; levelIndex-- {
		level := levels[levelIndex]
		expanded := append([]int(nil), level.incoming...)
		for component := 0; component < level.contractedVertexCount; component++ {
			if component == level.contractedRoot {
				continue
			}
			contractedEdge := selected[component]
			if contractedEdge < 0 || contractedEdge >= len(level.nextEdgePrevious) {
				return Arborescence{}, ErrNoArborescence
			}
			previousEdge := level.nextEdgePrevious[contractedEdge]
			expanded[level.edges[previousEdge].to] = previousEdge
		}
		selected = expanded
	}

	parent := make([]int, vertexCount)
	parentEdge := make([]int, vertexCount)
	for vertex := range parent {
		parent[vertex], parentEdge[vertex] = -1, -1
	}
	total := arborescenceWeight{}
	for vertex, edgeIndex := range selected {
		if vertex == root {
			continue
		}
		if edgeIndex < 0 || edgeIndex >= len(edges) {
			return Arborescence{}, ErrNoArborescence
		}
		edge := edges[edgeIndex]
		parent[vertex], parentEdge[vertex] = edge.From, edgeIndex
		total = total.addInt64(edge.Weight)
	}
	weight, ok := total.int64()
	if !ok {
		return Arborescence{}, ErrArborescenceWeightOverflow
	}
	return Arborescence{Root: root, Weight: weight, Parent: parent, ParentEdge: parentEdge}, nil
}
