package graph

// RollbackDisjointSet maintains a partition of [0, Len()) and supports
// restoring a prior snapshot. Find deliberately does not compress paths;
// Union by size keeps tree height logarithmic while leaving each change
// reversible.
type RollbackDisjointSet struct {
	parent     []int
	size       []int
	components int
	history    []rollbackDisjointSetChange
}

type rollbackDisjointSetChange struct {
	child         int
	parent        int
	parentOldSize int
}

// NewRollbackDisjointSet creates size singleton components. A negative size
// panics.
func NewRollbackDisjointSet(size int) *RollbackDisjointSet {
	if size < 0 {
		panic("graph: negative rollback disjoint-set size")
	}
	set := &RollbackDisjointSet{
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
func (set *RollbackDisjointSet) Len() int {
	if set == nil {
		return 0
	}
	return len(set.parent)
}

// Components returns the current number of components.
func (set *RollbackDisjointSet) Components() int {
	if set == nil {
		return 0
	}
	return set.components
}

// Find returns the representative of element and false when element is out of
// range. It does not compress paths, so its changes remain reversible.
func (set *RollbackDisjointSet) Find(element int) (int, bool) {
	if set == nil || element < 0 || element >= len(set.parent) {
		return 0, false
	}
	for set.parent[element] != element {
		element = set.parent[element]
	}
	return element, true
}

// Union merges two distinct in-range components and reports whether it
// changed the partition. Successful merges are recorded for Rollback.
func (set *RollbackDisjointSet) Union(a, b int) bool {
	rootA, okA := set.Find(a)
	rootB, okB := set.Find(b)
	if !okA || !okB || rootA == rootB {
		return false
	}
	if set.size[rootA] < set.size[rootB] {
		rootA, rootB = rootB, rootA
	}
	set.history = append(set.history, rollbackDisjointSetChange{
		child:         rootB,
		parent:        rootA,
		parentOldSize: set.size[rootA],
	})
	set.parent[rootB] = rootA
	set.size[rootA] += set.size[rootB]
	set.components--
	return true
}

// Snapshot returns a token for the current state. Pass it to Rollback to undo
// every successful Union performed after the snapshot.
func (set *RollbackDisjointSet) Snapshot() int {
	if set == nil {
		return 0
	}
	return len(set.history)
}

// Rollback restores the state at snapshot and returns false if the token is
// outside the current history range. A token is the history depth; after
// rolling back, discard tokens from the abandoned branch before taking more
// snapshots.
func (set *RollbackDisjointSet) Rollback(snapshot int) bool {
	if set == nil || snapshot < 0 || snapshot > len(set.history) {
		return false
	}
	for len(set.history) > snapshot {
		last := len(set.history) - 1
		change := set.history[last]
		set.history = set.history[:last]
		set.parent[change.child] = change.child
		set.size[change.parent] = change.parentOldSize
		set.components++
	}
	return true
}

// Connected reports whether a and b belong to the same component. Invalid
// indices return false.
func (set *RollbackDisjointSet) Connected(a, b int) bool {
	rootA, okA := set.Find(a)
	rootB, okB := set.Find(b)
	return okA && okB && rootA == rootB
}

// ComponentSize returns the size of element's component, or false when the
// element is out of range.
func (set *RollbackDisjointSet) ComponentSize(element int) (int, bool) {
	root, ok := set.Find(element)
	if !ok {
		return 0, false
	}
	return set.size[root], true
}
