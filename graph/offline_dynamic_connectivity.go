package graph

import (
	"errors"
	"sort"
)

// OfflineConnectivityOperationKind identifies an operation in an offline
// dynamic-connectivity timeline.
type OfflineConnectivityOperationKind uint8

const (
	// OfflineConnectivityAdd activates the edge identified by ID between U and V.
	OfflineConnectivityAdd OfflineConnectivityOperationKind = iota
	// OfflineConnectivityRemove deactivates the currently active edge with ID.
	OfflineConnectivityRemove
	// OfflineConnectivityQuery asks whether U and V are connected.
	OfflineConnectivityQuery
)

// OfflineConnectivityOperation is one edge activation, deactivation, or
// connectivity query. Edge IDs must be unique among concurrently active edges;
// reusing an ID after removal is allowed. Distinct IDs may identify parallel
// edges. Remove operations use only ID; query operations use only U and V.
type OfflineConnectivityOperation struct {
	Kind OfflineConnectivityOperationKind
	ID   int
	U    int
	V    int
}

var (
	// ErrInvalidOfflineConnectivityVertexCount is returned for a negative vertex count.
	ErrInvalidOfflineConnectivityVertexCount = errors.New("graph: negative offline connectivity vertex count")
	// ErrInvalidOfflineConnectivityOperation is returned for an unknown operation kind or invalid vertex.
	ErrInvalidOfflineConnectivityOperation = errors.New("graph: invalid offline connectivity operation")
	// ErrDuplicateOfflineConnectivityEdgeID is returned when an active edge ID is added again.
	ErrDuplicateOfflineConnectivityEdgeID = errors.New("graph: duplicate active offline connectivity edge ID")
	// ErrInactiveOfflineConnectivityEdgeID is returned when removing an inactive or unknown edge ID.
	ErrInactiveOfflineConnectivityEdgeID = errors.New("graph: inactive offline connectivity edge ID")
	// ErrOfflineConnectivityTooLarge is returned when the segment-tree size overflows int.
	ErrOfflineConnectivityTooLarge = errors.New("graph: offline connectivity timeline is too large")
)

type offlineConnectivityActiveEdge struct {
	start  int
	u      int
	v      int
	active bool
}

type offlineConnectivitySegmentEdge struct {
	u    int
	v    int
	next int
}

// OfflineDynamicConnectivity answers undirected connectivity queries for a
// complete timeline of edge additions and removals. Query answers are returned
// in their original order. Edge IDs distinguish parallel edges and may be
// reused after removal. Invalid operations return an error and no answers.
//
// The algorithm compresses edge IDs, places each active lifetime into O(log T)
// nodes of a segment tree over T operations, and traverses it with a rollback
// disjoint set. Its time is O(T log T + I log T log V), where I is the number
// of edge-lifetime intervals, and its auxiliary space is O(T + I log T).
func OfflineDynamicConnectivity(vertexCount int, operations []OfflineConnectivityOperation) ([]bool, error) {
	if vertexCount < 0 {
		return nil, ErrInvalidOfflineConnectivityVertexCount
	}

	edgeIDs := make([]int, 0, len(operations))
	for _, operation := range operations {
		switch operation.Kind {
		case OfflineConnectivityAdd:
			if !validConnectivityVertex(operation.U, vertexCount) || !validConnectivityVertex(operation.V, vertexCount) {
				return nil, ErrInvalidOfflineConnectivityOperation
			}
			edgeIDs = append(edgeIDs, operation.ID)
		case OfflineConnectivityRemove:
			edgeIDs = append(edgeIDs, operation.ID)
		case OfflineConnectivityQuery:
			if !validConnectivityVertex(operation.U, vertexCount) || !validConnectivityVertex(operation.V, vertexCount) {
				return nil, ErrInvalidOfflineConnectivityOperation
			}
		default:
			return nil, ErrInvalidOfflineConnectivityOperation
		}
	}
	sort.Ints(edgeIDs)

	timelineLength := len(operations)
	base := 1
	maxInt := int(^uint(0) >> 1)
	for base < timelineLength {
		if base > maxInt/2 {
			return nil, ErrOfflineConnectivityTooLarge
		}
		base *= 2
	}
	if base > maxInt/2 {
		return nil, ErrOfflineConnectivityTooLarge
	}
	segmentHeads := make([]int, 2*base)
	for node := range segmentHeads {
		segmentHeads[node] = -1
	}
	segmentEdges := make([]offlineConnectivitySegmentEdge, 0)
	addInterval := func(start, end, u, v int) {
		left, right := start+base, end+base
		for left < right {
			if left&1 != 0 {
				segmentEdges = append(segmentEdges, offlineConnectivitySegmentEdge{u: u, v: v, next: segmentHeads[left]})
				segmentHeads[left] = len(segmentEdges) - 1
				left++
			}
			if right&1 != 0 {
				right--
				segmentEdges = append(segmentEdges, offlineConnectivitySegmentEdge{u: u, v: v, next: segmentHeads[right]})
				segmentHeads[right] = len(segmentEdges) - 1
			}
			left >>= 1
			right >>= 1
		}
	}

	activeByID := make([]offlineConnectivityActiveEdge, len(edgeIDs))
	findID := func(id int) int { return sort.SearchInts(edgeIDs, id) }
	for time, operation := range operations {
		switch operation.Kind {
		case OfflineConnectivityAdd:
			slot := findID(operation.ID)
			if activeByID[slot].active {
				return nil, ErrDuplicateOfflineConnectivityEdgeID
			}
			activeByID[slot] = offlineConnectivityActiveEdge{
				start: time, u: operation.U, v: operation.V, active: true,
			}
		case OfflineConnectivityRemove:
			slot := findID(operation.ID)
			active := activeByID[slot]
			if !active.active {
				return nil, ErrInactiveOfflineConnectivityEdgeID
			}
			addInterval(active.start, time, active.u, active.v)
			active.active = false
			activeByID[slot] = active
		}
	}
	for _, active := range activeByID {
		if active.active {
			addInterval(active.start, timelineLength, active.u, active.v)
		}
	}

	answers := make([]bool, 0)
	if timelineLength == 0 {
		return answers, nil
	}
	set := NewRollbackDisjointSet(vertexCount)
	type frame struct {
		node     int
		left     int
		right    int
		phase    uint8
		snapshot int
	}
	stack := []frame{{node: 1, left: 0, right: base}}
	for len(stack) > 0 {
		last := len(stack) - 1
		current := &stack[last]
		if current.phase == 0 {
			current.snapshot = set.Snapshot()
			for edge := segmentHeads[current.node]; edge >= 0; edge = segmentEdges[edge].next {
				set.Union(segmentEdges[edge].u, segmentEdges[edge].v)
			}
			if current.right-current.left == 1 {
				if current.left < timelineLength && operations[current.left].Kind == OfflineConnectivityQuery {
					answers = append(answers, set.Connected(operations[current.left].U, operations[current.left].V))
				}
				set.Rollback(current.snapshot)
				stack = stack[:last]
				continue
			}
			current.phase = 1
			middle := current.left + (current.right-current.left)/2
			stack = append(stack, frame{node: current.node * 2, left: current.left, right: middle})
			continue
		}
		if current.phase == 1 {
			current.phase = 2
			middle := current.left + (current.right-current.left)/2
			stack = append(stack, frame{node: current.node*2 + 1, left: middle, right: current.right})
			continue
		}
		set.Rollback(current.snapshot)
		stack = stack[:last]
	}
	return answers, nil
}

func validConnectivityVertex(vertex, vertexCount int) bool {
	return vertex >= 0 && vertex < vertexCount
}
