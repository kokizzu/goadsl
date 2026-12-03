package graph

// dominatorFrame stores one frame in the iterative depth-first search used to
// number vertices in a flow graph.
type dominatorFrame struct {
	vertex   int
	nextEdge int
}

// ImmediateDominators returns the immediate dominator of every vertex reachable
// from root. The root dominates itself; unreachable vertices have value -1.
// Adjacency is validated in full, including unreachable vertices. Self-loops
// and duplicate edges are allowed. The input is not modified.
//
// The implementation uses the Lengauer-Tarjan algorithm and an iterative DFS.
func ImmediateDominators(adjacency [][]int, root int) ([]int, error) {
	vertexCount := len(adjacency)
	if root < 0 || root >= vertexCount {
		return nil, ErrInvalidRoot
	}
	for _, neighbors := range adjacency {
		for _, neighbor := range neighbors {
			if neighbor < 0 || neighbor >= vertexCount {
				return nil, ErrInvalidEdge
			}
		}
	}

	dfsNumber := make([]int, vertexCount)
	vertexByNumber := make([]int, 1, vertexCount+1)
	vertexByNumber = append(vertexByNumber, root)
	dfsParent := make([]int, 2, vertexCount+1)
	dfsNumber[root] = 1
	frames := []dominatorFrame{{vertex: root}}
	for len(frames) > 0 {
		frameIndex := len(frames) - 1
		vertex := frames[frameIndex].vertex
		if frames[frameIndex].nextEdge == len(adjacency[vertex]) {
			frames = frames[:frameIndex]
			continue
		}
		neighbor := adjacency[vertex][frames[frameIndex].nextEdge]
		frames[frameIndex].nextEdge++
		if dfsNumber[neighbor] != 0 {
			continue
		}
		dfsNumber[neighbor] = len(vertexByNumber)
		vertexByNumber = append(vertexByNumber, neighbor)
		dfsParent = append(dfsParent, dfsNumber[vertex])
		frames = append(frames, dominatorFrame{vertex: neighbor})
	}

	dfsCount := len(vertexByNumber) - 1
	predecessors := make([][]int, dfsCount+1)
	for from, neighbors := range adjacency {
		fromNumber := dfsNumber[from]
		if fromNumber == 0 {
			continue
		}
		for _, to := range neighbors {
			toNumber := dfsNumber[to]
			if toNumber != 0 {
				predecessors[toNumber] = append(predecessors[toNumber], fromNumber)
			}
		}
	}

	semi := make([]int, dfsCount+1)
	label := make([]int, dfsCount+1)
	ancestor := make([]int, dfsCount+1)
	idomByNumber := make([]int, dfsCount+1)
	buckets := make([][]int, dfsCount+1)
	for number := 1; number <= dfsCount; number++ {
		semi[number] = number
		label[number] = number
	}
	evalPath := make([]int, 0, dfsCount)

	for vertex := dfsCount; vertex >= 2; vertex-- {
		for _, predecessor := range predecessors[vertex] {
			best, path := dominatorEval(predecessor, ancestor, label, semi, evalPath)
			evalPath = path
			if semi[best] < semi[vertex] {
				semi[vertex] = semi[best]
			}
		}
		buckets[semi[vertex]] = append(buckets[semi[vertex]], vertex)
		parent := dfsParent[vertex]
		ancestor[vertex] = parent
		for _, candidate := range buckets[parent] {
			best, path := dominatorEval(candidate, ancestor, label, semi, evalPath)
			evalPath = path
			if semi[best] < semi[candidate] {
				idomByNumber[candidate] = best
			} else {
				idomByNumber[candidate] = parent
			}
		}
		buckets[parent] = nil
	}

	for vertex := 2; vertex <= dfsCount; vertex++ {
		if idomByNumber[vertex] != semi[vertex] {
			idomByNumber[vertex] = idomByNumber[idomByNumber[vertex]]
		}
	}

	immediateDominators := make([]int, vertexCount)
	for vertex := range immediateDominators {
		immediateDominators[vertex] = -1
	}
	immediateDominators[root] = root
	for number := 2; number <= dfsCount; number++ {
		vertex := vertexByNumber[number]
		immediateDominators[vertex] = vertexByNumber[idomByNumber[number]]
	}
	return immediateDominators, nil
}

func dominatorEval(vertex int, ancestor, label, semi, path []int) (int, []int) {
	if ancestor[vertex] == 0 {
		return label[vertex], path[:0]
	}
	path = path[:0]
	current := vertex
	for ancestor[ancestor[current]] != 0 {
		path = append(path, current)
		current = ancestor[current]
	}
	for index := len(path) - 1; index >= 0; index-- {
		node := path[index]
		parent := ancestor[node]
		if semi[label[parent]] < semi[label[node]] {
			label[node] = label[parent]
		}
		ancestor[node] = ancestor[parent]
	}
	return label[vertex], path[:0]
}
