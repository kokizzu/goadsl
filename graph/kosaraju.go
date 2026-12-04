package graph

type kosarajuFrame struct {
	vertex   int
	nextEdge int
}

// KosarajuStronglyConnectedComponents partitions a directed adjacency list
// with two iterative depth-first passes. Component IDs follow the second-pass
// order on the transposed graph; vertices in each component follow stack-pop
// order. It runs in O(V+E) time and O(V+E) auxiliary space.
func KosarajuStronglyConnectedComponents(adjacency [][]int) (componentIDs []int, components [][]int, err error) {
	n := len(adjacency)
	transposeOffsets := make([]int, n+1)
	edgeCount := 0
	for _, neighbors := range adjacency {
		for _, to := range neighbors {
			if to < 0 || to >= n {
				return nil, nil, ErrInvalidEdge
			}
			transposeOffsets[to+1]++
			edgeCount++
		}
	}
	for vertex := 0; vertex < n; vertex++ {
		transposeOffsets[vertex+1] += transposeOffsets[vertex]
	}
	transposeEdges := make([]int, edgeCount)
	nextOffset := append([]int(nil), transposeOffsets[:n]...)
	for from, neighbors := range adjacency {
		for _, to := range neighbors {
			transposeEdges[nextOffset[to]] = from
			nextOffset[to]++
		}
	}

	visited := make([]bool, n)
	finishOrder := make([]int, 0, n)
	frames := make([]kosarajuFrame, 0, n)
	for root := 0; root < n; root++ {
		if visited[root] {
			continue
		}
		visited[root] = true
		frames = append(frames, kosarajuFrame{vertex: root})
		for len(frames) > 0 {
			frameIndex := len(frames) - 1
			vertex := frames[frameIndex].vertex
			if frames[frameIndex].nextEdge < len(adjacency[vertex]) {
				neighbor := adjacency[vertex][frames[frameIndex].nextEdge]
				frames[frameIndex].nextEdge++
				if !visited[neighbor] {
					visited[neighbor] = true
					frames = append(frames, kosarajuFrame{vertex: neighbor})
				}
				continue
			}
			finishOrder = append(finishOrder, vertex)
			frames = frames[:frameIndex]
		}
	}

	componentIDs = make([]int, n)
	for vertex := range componentIDs {
		componentIDs[vertex] = -1
	}
	stack := make([]int, 0, n)
	for index := len(finishOrder) - 1; index >= 0; index-- {
		root := finishOrder[index]
		if componentIDs[root] >= 0 {
			continue
		}
		componentID := len(components)
		component := make([]int, 0)
		componentIDs[root] = componentID
		stack = append(stack, root)
		for len(stack) > 0 {
			last := len(stack) - 1
			vertex := stack[last]
			stack = stack[:last]
			component = append(component, vertex)
			for edgeIndex := transposeOffsets[vertex]; edgeIndex < transposeOffsets[vertex+1]; edgeIndex++ {
				neighbor := transposeEdges[edgeIndex]
				if componentIDs[neighbor] >= 0 {
					continue
				}
				componentIDs[neighbor] = componentID
				stack = append(stack, neighbor)
			}
		}
		components = append(components, component)
	}
	return componentIDs, components, nil
}
