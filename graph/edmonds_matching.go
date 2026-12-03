package graph

// EdmondsMaximumMatching returns the maximum-cardinality matching of an
// undirected general graph. The partner slice contains -1 for unmatched
// vertices. Self-loops are ignored and parallel edges are allowed. The
// augmenting-path blossom algorithm runs in O(V³ + E) time and O(V+E) space.
func EdmondsMaximumMatching(vertexCount int, edges []UndirectedEdge) (size int, partner []int, err error) {
	if vertexCount < 0 {
		return 0, nil, ErrInvalidVertexCount
	}
	for _, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return 0, nil, ErrInvalidEdge
		}
	}
	adjacency := make([][]int, vertexCount)
	for _, edge := range edges {
		if edge.From == edge.To {
			continue
		}
		adjacency[edge.From] = append(adjacency[edge.From], edge.To)
		adjacency[edge.To] = append(adjacency[edge.To], edge.From)
	}
	seen := make([]bool, vertexCount)
	for vertex := range adjacency {
		unique := adjacency[vertex][:0]
		for _, neighbor := range adjacency[vertex] {
			if !seen[neighbor] {
				seen[neighbor] = true
				unique = append(unique, neighbor)
			}
		}
		for _, neighbor := range unique {
			seen[neighbor] = false
		}
		adjacency[vertex] = unique
	}

	matcher := newBlossomMatcher(adjacency)
	for vertex := range matcher.partner {
		matcher.partner[vertex] = -1
	}
	for root := 0; root < vertexCount; root++ {
		if matcher.partner[root] < 0 && matcher.findAugmentingPath(root) {
			size++
		}
	}
	return size, matcher.partner, nil
}

type blossomMatcher struct {
	adjacency [][]int
	partner   []int
	parent    []int
	base      []int
	used      []bool
	blossom   []bool
	lcaSeen   []bool
	queue     []int
}

func newBlossomMatcher(adjacency [][]int) blossomMatcher {
	vertexCount := len(adjacency)
	return blossomMatcher{
		adjacency: adjacency,
		partner:   make([]int, vertexCount),
		parent:    make([]int, vertexCount),
		base:      make([]int, vertexCount),
		used:      make([]bool, vertexCount),
		blossom:   make([]bool, vertexCount),
		lcaSeen:   make([]bool, vertexCount),
		queue:     make([]int, 0, vertexCount),
	}
}

func (matcher *blossomMatcher) lowestCommonAncestor(first, second int) int {
	clear(matcher.lcaSeen)
	for {
		first = matcher.base[first]
		matcher.lcaSeen[first] = true
		if matcher.partner[first] < 0 {
			break
		}
		first = matcher.parent[matcher.partner[first]]
	}
	for {
		second = matcher.base[second]
		if matcher.lcaSeen[second] {
			return second
		}
		second = matcher.parent[matcher.partner[second]]
	}
}

func (matcher *blossomMatcher) markPath(vertex, root, child int) {
	for matcher.base[vertex] != root {
		matched := matcher.partner[vertex]
		matcher.blossom[matcher.base[vertex]] = true
		matcher.blossom[matcher.base[matched]] = true
		matcher.parent[vertex] = child
		child = matched
		vertex = matcher.parent[matched]
	}
}

func (matcher *blossomMatcher) findAugmentingPath(root int) bool {
	for vertex := range matcher.parent {
		matcher.parent[vertex] = -1
		matcher.base[vertex] = vertex
		matcher.used[vertex] = false
	}
	matcher.queue = matcher.queue[:0]
	matcher.queue = append(matcher.queue, root)
	matcher.used[root] = true

	for head := 0; head < len(matcher.queue); head++ {
		vertex := matcher.queue[head]
		for _, neighbor := range matcher.adjacency[vertex] {
			if matcher.base[vertex] == matcher.base[neighbor] || matcher.partner[vertex] == neighbor {
				continue
			}
			if neighbor == root || matcher.partner[neighbor] >= 0 && matcher.parent[matcher.partner[neighbor]] >= 0 {
				commonBase := matcher.lowestCommonAncestor(vertex, neighbor)
				clear(matcher.blossom)
				matcher.markPath(vertex, commonBase, neighbor)
				matcher.markPath(neighbor, commonBase, vertex)
				for candidate := range matcher.base {
					if matcher.blossom[matcher.base[candidate]] {
						matcher.base[candidate] = commonBase
						if !matcher.used[candidate] {
							matcher.used[candidate] = true
							matcher.queue = append(matcher.queue, candidate)
						}
					}
				}
			} else if matcher.parent[neighbor] < 0 {
				matcher.parent[neighbor] = vertex
				if matcher.partner[neighbor] < 0 {
					for current := neighbor; current >= 0; {
						previous := matcher.parent[current]
						next := -1
						if previous >= 0 {
							next = matcher.partner[previous]
						}
						matcher.partner[current] = previous
						if previous >= 0 {
							matcher.partner[previous] = current
						}
						current = next
					}
					return true
				}
				matched := matcher.partner[neighbor]
				matcher.used[matched] = true
				matcher.queue = append(matcher.queue, matched)
			}
		}
	}
	return false
}
