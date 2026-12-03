package graph

// HopcroftKarp returns a maximum-cardinality matching for a bipartite graph.
// The outer adjacency index is a left vertex; each neighbor is a right vertex
// in [0, rightCount). Duplicate neighbors are allowed. The returned match
// slices map each left/right vertex to its partner or -1 when unmatched. It
// runs in O(E√V) time and O(V+E) space.
func HopcroftKarp(adjacency [][]int, rightCount int) (size int, leftMatch, rightMatch []int, err error) {
	if rightCount < 0 {
		return 0, nil, nil, ErrInvalidVertexCount
	}
	for _, neighbors := range adjacency {
		for _, right := range neighbors {
			if right < 0 || right >= rightCount {
				return 0, nil, nil, ErrInvalidEdge
			}
		}
	}

	leftMatch = make([]int, len(adjacency))
	rightMatch = make([]int, rightCount)
	for left := range leftMatch {
		leftMatch[left] = -1
	}
	for right := range rightMatch {
		rightMatch[right] = -1
	}
	distance := make([]int, len(adjacency))
	nextEdge := make([]int, len(adjacency))
	infinity := len(adjacency) + 1
	for {
		shortest := hopcroftKarpLayers(adjacency, leftMatch, rightMatch, distance, infinity)
		if shortest == infinity {
			break
		}
		for left := range nextEdge {
			nextEdge[left] = 0
		}
		for left := range leftMatch {
			if leftMatch[left] == -1 && hopcroftKarpAugment(left, shortest, infinity, adjacency, leftMatch, rightMatch, distance, nextEdge) {
				size++
			}
		}
	}
	return size, leftMatch, rightMatch, nil
}

func hopcroftKarpLayers(adjacency [][]int, leftMatch, rightMatch, distance []int, infinity int) int {
	queue := make([]int, 0, len(adjacency))
	for left, partner := range leftMatch {
		if partner == -1 {
			distance[left] = 0
			queue = append(queue, left)
		} else {
			distance[left] = infinity
		}
	}
	shortest := infinity
	for head := 0; head < len(queue); head++ {
		left := queue[head]
		if distance[left] >= shortest {
			continue
		}
		for _, right := range adjacency[left] {
			partner := rightMatch[right]
			if partner == -1 {
				shortest = distance[left] + 1
			} else if distance[partner] == infinity {
				distance[partner] = distance[left] + 1
				queue = append(queue, partner)
			}
		}
	}
	return shortest
}

func hopcroftKarpAugment(left, shortest, infinity int, adjacency [][]int, leftMatch, rightMatch, distance, nextEdge []int) bool {
	for nextEdge[left] < len(adjacency[left]) {
		right := adjacency[left][nextEdge[left]]
		nextEdge[left]++
		partner := rightMatch[right]
		if partner == -1 {
			if distance[left]+1 != shortest {
				continue
			}
		} else if distance[partner] != distance[left]+1 || !hopcroftKarpAugment(partner, shortest, infinity, adjacency, leftMatch, rightMatch, distance, nextEdge) {
			continue
		}
		leftMatch[left] = right
		rightMatch[right] = left
		return true
	}
	distance[left] = infinity
	return false
}
