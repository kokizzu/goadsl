package graph

// UndirectedBiconnectedResult stores edge-biconnected blocks in flat form.
// Component i contains ComponentEdgeIDs[ComponentOffsets[i]:ComponentOffsets[i+1]].
// Isolated vertices do not produce edge blocks.
type UndirectedBiconnectedResult struct {
	ComponentOffsets   []int
	ComponentEdgeIDs   []int
	ArticulationPoints []int
}

// UndirectedBiconnectedComponents partitions the input edge IDs into maximal
// vertex-biconnected blocks and returns the articulation vertices in ascending
// order. Parallel edges remain distinct. Each self-loop forms its own
// one-edge block and does not affect articulation points. Components are
// emitted in deterministic DFS completion order, with loop blocks emitted on
// first encounter. Isolated vertices have no block. The iterative low-link
// traversal runs in O(V+E) time and space.
func UndirectedBiconnectedComponents(vertexCount int, edges []UndirectedEdge) (UndirectedBiconnectedResult, error) {
	if vertexCount < 0 {
		return UndirectedBiconnectedResult{}, ErrInvalidVertexCount
	}
	for _, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return UndirectedBiconnectedResult{}, ErrInvalidEdge
		}
	}

	adjacency := make([][]undirectedIncidence, vertexCount)
	for edgeID, edge := range edges {
		adjacency[edge.From] = append(adjacency[edge.From], undirectedIncidence{to: edge.To, edgeID: edgeID})
		adjacency[edge.To] = append(adjacency[edge.To], undirectedIncidence{to: edge.From, edgeID: edgeID})
	}

	discovery := make([]int, vertexCount)
	low := make([]int, vertexCount)
	parent := make([]int, vertexCount)
	parentEdge := make([]int, vertexCount)
	childCount := make([]int, vertexCount)
	nextEdge := make([]int, vertexCount)
	isArticulation := make([]bool, vertexCount)
	for vertex := range discovery {
		discovery[vertex] = -1
		parent[vertex] = -1
		parentEdge[vertex] = -1
	}

	result := UndirectedBiconnectedResult{
		ComponentOffsets:   []int{0},
		ComponentEdgeIDs:   make([]int, 0, len(edges)),
		ArticulationPoints: make([]int, 0),
	}
	loopEmitted := make([]bool, len(edges))
	edgeStack := make([]int, 0, len(edges))
	timer := 0
	for root := 0; root < vertexCount; root++ {
		if discovery[root] >= 0 {
			continue
		}
		discovery[root] = timer
		low[root] = timer
		timer++
		stack := []int{root}
		for len(stack) > 0 {
			vertex := stack[len(stack)-1]
			if nextEdge[vertex] < len(adjacency[vertex]) {
				incidence := adjacency[vertex][nextEdge[vertex]]
				nextEdge[vertex]++
				if incidence.edgeID == parentEdge[vertex] {
					continue
				}
				edge := edges[incidence.edgeID]
				if edge.From == edge.To {
					if !loopEmitted[incidence.edgeID] {
						loopEmitted[incidence.edgeID] = true
						result.ComponentEdgeIDs = append(result.ComponentEdgeIDs, incidence.edgeID)
						result.ComponentOffsets = append(result.ComponentOffsets, len(result.ComponentEdgeIDs))
					}
					continue
				}
				if discovery[incidence.to] < 0 {
					parent[incidence.to] = vertex
					parentEdge[incidence.to] = incidence.edgeID
					childCount[vertex]++
					edgeStack = append(edgeStack, incidence.edgeID)
					discovery[incidence.to] = timer
					low[incidence.to] = timer
					timer++
					stack = append(stack, incidence.to)
				} else if discovery[incidence.to] < discovery[vertex] {
					edgeStack = append(edgeStack, incidence.edgeID)
					if discovery[incidence.to] < low[vertex] {
						low[vertex] = discovery[incidence.to]
					}
				}
				continue
			}

			stack = stack[:len(stack)-1]
			ancestor := parent[vertex]
			if ancestor < 0 {
				if childCount[vertex] > 1 {
					isArticulation[vertex] = true
				}
				continue
			}
			if low[vertex] < low[ancestor] {
				low[ancestor] = low[vertex]
			}
			if low[vertex] >= discovery[ancestor] {
				if parent[ancestor] >= 0 {
					isArticulation[ancestor] = true
				}
				for len(edgeStack) > 0 {
					edgeID := edgeStack[len(edgeStack)-1]
					edgeStack = edgeStack[:len(edgeStack)-1]
					result.ComponentEdgeIDs = append(result.ComponentEdgeIDs, edgeID)
					if edgeID == parentEdge[vertex] {
						break
					}
				}
				result.ComponentOffsets = append(result.ComponentOffsets, len(result.ComponentEdgeIDs))
			}
		}
	}

	for vertex, articulation := range isArticulation {
		if articulation {
			result.ArticulationPoints = append(result.ArticulationPoints, vertex)
		}
	}
	return result, nil
}
