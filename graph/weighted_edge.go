package graph

import "errors"

// WeightedEdge stores endpoints and a signed weight. Shortest-path algorithms
// treat it as directed; Kruskal treats it as undirected.
type WeightedEdge struct {
	From   int
	To     int
	Weight int64
}

// ErrInvalidVertexCount is returned when a graph has a negative vertex count.
var ErrInvalidVertexCount = errors.New("graph: vertex count must be nonnegative")
