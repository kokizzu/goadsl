package graph

// sccFrame stores an iterative depth-first-search frame for one vertex.
type sccFrame struct {
	vertex   int
	nextEdge int
}

// StronglyConnectedComponents partitions a directed adjacency list using
// Tarjan's algorithm. componentIDs[v] indexes components; components are
// returned in Tarjan pop order, and their vertices in DFS stack-pop order.
// The implementation is iterative and runs in O(V+E) time and space.
func StronglyConnectedComponents(adjacency [][]int) (componentIDs []int, components [][]int, err error) {
	n := len(adjacency)
	for _, neighbors := range adjacency {
		for _, neighbor := range neighbors {
			if neighbor < 0 || neighbor >= n {
				return nil, nil, ErrInvalidEdge
			}
		}
	}

	indices := make([]int, n)
	low := make([]int, n)
	onStack := make([]bool, n)
	for vertex := range indices {
		indices[vertex] = -1
	}
	componentIDs = make([]int, n)
	vertexStack := make([]int, 0, n)
	frames := make([]sccFrame, 0, n)
	nextIndex := 0

	for root := 0; root < n; root++ {
		if indices[root] >= 0 {
			continue
		}
		indices[root], low[root] = nextIndex, nextIndex
		nextIndex++
		vertexStack = append(vertexStack, root)
		onStack[root] = true
		frames = append(frames, sccFrame{vertex: root})

		for len(frames) > 0 {
			frameIndex := len(frames) - 1
			vertex := frames[frameIndex].vertex
			if frames[frameIndex].nextEdge < len(adjacency[vertex]) {
				neighbor := adjacency[vertex][frames[frameIndex].nextEdge]
				frames[frameIndex].nextEdge++
				if indices[neighbor] < 0 {
					indices[neighbor], low[neighbor] = nextIndex, nextIndex
					nextIndex++
					vertexStack = append(vertexStack, neighbor)
					onStack[neighbor] = true
					frames = append(frames, sccFrame{vertex: neighbor})
				} else if onStack[neighbor] && indices[neighbor] < low[vertex] {
					low[vertex] = indices[neighbor]
				}
				continue
			}

			if low[vertex] == indices[vertex] {
				componentID := len(components)
				component := make([]int, 0)
				for {
					last := len(vertexStack) - 1
					member := vertexStack[last]
					vertexStack = vertexStack[:last]
					onStack[member] = false
					componentIDs[member] = componentID
					component = append(component, member)
					if member == vertex {
						break
					}
				}
				components = append(components, component)
			}

			frames = frames[:frameIndex]
			if len(frames) > 0 {
				parent := frames[len(frames)-1].vertex
				if low[vertex] < low[parent] {
					low[parent] = low[vertex]
				}
			}
		}
	}
	return componentIDs, components, nil
}
