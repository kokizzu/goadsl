package graph

// DisjointSet maintains a partition of the integer range [0, Len()).
// Find uses path halving and Union uses union by size, giving amortized
// inverse-Ackermann time per operation.
type DisjointSet struct {
	parent     []int
	size       []int
	components int
}

// NewDisjointSet creates size singleton components. A negative size panics.
func NewDisjointSet(size int) *DisjointSet {
	if size < 0 {
		panic("graph: negative disjoint-set size")
	}
	set := &DisjointSet{
		parent:     make([]int, size),
		size:       make([]int, size),
		components: size,
	}
	for element := range set.parent {
		set.parent[element] = element
		set.size[element] = 1
	}
	return set
}

// Len returns the number of elements, including singleton components.
func (set *DisjointSet) Len() int {
	if set == nil {
		return 0
	}
	return len(set.parent)
}

// Components returns the current number of disjoint sets.
func (set *DisjointSet) Components() int {
	if set == nil {
		return 0
	}
	return set.components
}

// Find returns the representative of element and false when element is out of
// range. It compresses the traversed path by halving it.
func (set *DisjointSet) Find(element int) (int, bool) {
	if set == nil || element < 0 || element >= len(set.parent) {
		return 0, false
	}
	for set.parent[element] != element {
		set.parent[element] = set.parent[set.parent[element]]
		element = set.parent[element]
	}
	return element, true
}

// Union merges the components containing a and b. It returns true only when
// two distinct, in-range components were merged.
func (set *DisjointSet) Union(a, b int) bool {
	rootA, okA := set.Find(a)
	rootB, okB := set.Find(b)
	if !okA || !okB || rootA == rootB {
		return false
	}
	if set.size[rootA] < set.size[rootB] {
		rootA, rootB = rootB, rootA
	}
	set.parent[rootB] = rootA
	set.size[rootA] += set.size[rootB]
	set.components--
	return true
}

// Connected reports whether a and b belong to the same component. Invalid
// indices return false.
func (set *DisjointSet) Connected(a, b int) bool {
	rootA, okA := set.Find(a)
	rootB, okB := set.Find(b)
	return okA && okB && rootA == rootB
}

// ComponentSize returns the size of element's component, or false when the
// element is out of range.
func (set *DisjointSet) ComponentSize(element int) (int, bool) {
	root, ok := set.Find(element)
	if !ok {
		return 0, false
	}
	return set.size[root], true
}
