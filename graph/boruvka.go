package graph

import "slices"

// Boruvka returns the minimum spanning forest of an undirected graph and its
// total weight. It supports disconnected inputs, parallel edges, self-loops,
// and negative weights. The returned edges are ordered by weight, then
// endpoint. It runs in O(V + E α(V) log V) time and O(V) auxiliary space.
func Boruvka(vertexCount int, edges []WeightedEdge) (int64, []WeightedEdge, error) {
	if vertexCount < 0 {
		return 0, nil, ErrInvalidVertexCount
	}
	for _, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return 0, nil, ErrInvalidEdge
		}
	}

	set := NewDisjointSet(vertexCount)
	forestCapacity := vertexCount - 1
	if forestCapacity < 0 {
		forestCapacity = 0
	}
	forest := make([]WeightedEdge, 0, forestCapacity)
	var total signed128
	cheapest := make([]int, vertexCount)
	for vertex := range cheapest {
		cheapest[vertex] = -1
	}
	roots := make([]int, 0, vertexCount)
	for {
		roots = roots[:0]
		for edgeIndex, edge := range edges {
			fromRoot, _ := set.Find(edge.From)
			toRoot, _ := set.Find(edge.To)
			if fromRoot == toRoot {
				continue
			}
			if cheapest[fromRoot] < 0 {
				roots = append(roots, fromRoot)
				cheapest[fromRoot] = edgeIndex
			} else if boruvkaEdgeLess(edge, edges[cheapest[fromRoot]]) {
				cheapest[fromRoot] = edgeIndex
			}
			if cheapest[toRoot] < 0 {
				roots = append(roots, toRoot)
				cheapest[toRoot] = edgeIndex
			} else if boruvkaEdgeLess(edge, edges[cheapest[toRoot]]) {
				cheapest[toRoot] = edgeIndex
			}
		}

		merged := false
		for _, root := range roots {
			edgeIndex := cheapest[root]
			cheapest[root] = -1
			edge := edges[edgeIndex]
			if !set.Union(edge.From, edge.To) {
				continue
			}
			forest = append(forest, edge)
			total.add(edge.Weight)
			merged = true
		}
		if !merged {
			break
		}
	}

	slices.SortFunc(forest, compareWeightedEdge)
	weight, ok := total.toInt64()
	if !ok {
		return 0, nil, ErrWeightOverflow
	}
	return weight, forest, nil
}

func boruvkaEdgeLess(left, right WeightedEdge) bool {
	if left.Weight != right.Weight {
		return left.Weight < right.Weight
	}
	if left.From != right.From {
		return left.From < right.From
	}
	return left.To < right.To
}
