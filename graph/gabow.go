package graph

type gabowFrame struct {
	vertex   int
	nextEdge int
}

// GabowStronglyConnectedComponents partitions a directed adjacency list with
// Gabow's iterative path-based algorithm. It uses preorder numbers and two
// stacks instead of Tarjan's low-link values, and runs in O(V+E) time and
// O(V) auxiliary space.
func GabowStronglyConnectedComponents(adjacency [][]int) (componentIDs []int, components [][]int, err error) {
	n := len(adjacency)
	for _, neighbors := range adjacency {
		for _, neighbor := range neighbors {
			if neighbor < 0 || neighbor >= n {
				return nil, nil, ErrInvalidEdge
			}
		}
	}

	preorder := make([]int, n)
	componentIDs = make([]int, n)
	for vertex := range preorder {
		preorder[vertex] = -1
		componentIDs[vertex] = -1
	}
	vertexStack := make([]int, 0, n)
	rootStack := make([]int, 0, n)
	frames := make([]gabowFrame, 0, n)
	nextPreorder := 0

	for root := 0; root < n; root++ {
		if preorder[root] >= 0 {
			continue
		}
		preorder[root] = nextPreorder
		nextPreorder++
		vertexStack = append(vertexStack, root)
		rootStack = append(rootStack, root)
		frames = append(frames, gabowFrame{vertex: root})

		for len(frames) > 0 {
			frameIndex := len(frames) - 1
			vertex := frames[frameIndex].vertex
			if frames[frameIndex].nextEdge < len(adjacency[vertex]) {
				neighbor := adjacency[vertex][frames[frameIndex].nextEdge]
				frames[frameIndex].nextEdge++
				if preorder[neighbor] < 0 {
					preorder[neighbor] = nextPreorder
					nextPreorder++
					vertexStack = append(vertexStack, neighbor)
					rootStack = append(rootStack, neighbor)
					frames = append(frames, gabowFrame{vertex: neighbor})
				} else if componentIDs[neighbor] < 0 {
					for len(rootStack) > 0 && preorder[rootStack[len(rootStack)-1]] > preorder[neighbor] {
						rootStack = rootStack[:len(rootStack)-1]
					}
				}
				continue
			}

			if rootStack[len(rootStack)-1] == vertex {
				rootStack = rootStack[:len(rootStack)-1]
				componentID := len(components)
				component := make([]int, 0)
				for {
					last := len(vertexStack) - 1
					member := vertexStack[last]
					vertexStack = vertexStack[:last]
					componentIDs[member] = componentID
					component = append(component, member)
					if member == vertex {
						break
					}
				}
				components = append(components, component)
			}
			frames = frames[:frameIndex]
		}
	}
	return componentIDs, components, nil
}
