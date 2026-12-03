package graph

// UndirectedEdge is an edge in an undirected graph. Its endpoints are
// interchangeable; parallel edges and self-loops are allowed.
type UndirectedEdge struct {
	From int
	To   int
}

type undirectedIncidence struct {
	to     int
	edgeID int
}

// UndirectedLowLink returns the graph's bridge edges and articulation
// vertices using an iterative depth-first traversal. Bridge endpoints are
// normalized so From <= To; bridge order follows DFS completion order, while
// articulation points are returned in ascending vertex order. Parallel edges,
// self-loops, and disconnected graphs are supported. Invalid counts or
// endpoints return ErrInvalidVertexCount or ErrInvalidEdge. It runs in
// O(V+E) time and space.
func UndirectedLowLink(vertexCount int, edges []UndirectedEdge) (bridges []UndirectedEdge, articulationPoints []int, err error) {
	if vertexCount < 0 {
		return nil, nil, ErrInvalidVertexCount
	}
	for _, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return nil, nil, ErrInvalidEdge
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

	bridges = make([]UndirectedEdge, 0)
	timer := 0
	for root := 0; root < vertexCount; root++ {
		if discovery[root] >= 0 {
			continue
		}
		discovery[root] = timer
		low[root] = timer
		timer++
		nextEdge[root] = 0
		stack := []int{root}
		for len(stack) > 0 {
			vertex := stack[len(stack)-1]
			if nextEdge[vertex] < len(adjacency[vertex]) {
				incidence := adjacency[vertex][nextEdge[vertex]]
				nextEdge[vertex]++
				if incidence.edgeID == parentEdge[vertex] {
					continue
				}
				if discovery[incidence.to] < 0 {
					parent[incidence.to] = vertex
					parentEdge[incidence.to] = incidence.edgeID
					childCount[vertex]++
					discovery[incidence.to] = timer
					low[incidence.to] = timer
					timer++
					nextEdge[incidence.to] = 0
					stack = append(stack, incidence.to)
				} else if discovery[incidence.to] < low[vertex] {
					low[vertex] = discovery[incidence.to]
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
			if low[vertex] > discovery[ancestor] {
				edge := edges[parentEdge[vertex]]
				if edge.From > edge.To {
					edge.From, edge.To = edge.To, edge.From
				}
				bridges = append(bridges, edge)
			}
			if parent[ancestor] >= 0 && low[vertex] >= discovery[ancestor] {
				isArticulation[ancestor] = true
			}
			if low[vertex] < low[ancestor] {
				low[ancestor] = low[vertex]
			}
		}
	}

	articulationPoints = make([]int, 0)
	for vertex, isArticulation := range isArticulation {
		if isArticulation {
			articulationPoints = append(articulationPoints, vertex)
		}
	}
	return bridges, articulationPoints, nil
}
