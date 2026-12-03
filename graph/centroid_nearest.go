package graph

// CentroidNearest supports activating and deactivating vertices in a fixed
// unweighted tree, then querying the distance from any vertex to the nearest
// active vertex. Updates take O(log² n); queries take O(log n). Construction
// takes O(n log n) time and space. The decomposition and all traversals are
// iterative.
type CentroidNearest struct {
	length          int
	records         []centroidNearestRecord
	vertexRecord    []int
	coordinateStart []int
	coordinateCount []int
	coordinates     []int
	frequency       []int
	fenwickStart    []int
	fenwick         []int
	minimumRank     []int
	active          []bool
}

type centroidNearestRecord struct {
	centroid int
	distance int
	next     int
	rank     int
}

type centroidNearestIncidence struct {
	vertex int
	edgeID int
}

type centroidNearestWalk struct {
	vertex   int
	parent   int
	distance int
}

type centroidNearestPair struct {
	centroid int
	distance int
	record   int
}

// NewCentroidNearest validates an unweighted tree and builds a centroid
// decomposition rooted at vertex zero. Each vertex can be activated or
// deactivated once per state transition. The returned index owns its state.
func NewCentroidNearest(vertexCount int, edges []UndirectedEdge) (*CentroidNearest, error) {
	if vertexCount <= 0 {
		return nil, ErrInvalidVertexCount
	}
	if len(edges) != vertexCount-1 {
		return nil, ErrNotTree
	}
	for _, edge := range edges {
		if edge.From < 0 || edge.From >= vertexCount || edge.To < 0 || edge.To >= vertexCount {
			return nil, ErrInvalidEdge
		}
	}

	adjacency := make([][]centroidNearestIncidence, vertexCount)
	for edgeID, edge := range edges {
		adjacency[edge.From] = append(adjacency[edge.From], centroidNearestIncidence{vertex: edge.To, edgeID: edgeID})
		adjacency[edge.To] = append(adjacency[edge.To], centroidNearestIncidence{vertex: edge.From, edgeID: edgeID})
	}
	parent := make([]int, vertexCount)
	parentEdge := make([]int, vertexCount)
	for vertex := range parent {
		parent[vertex] = -1
		parentEdge[vertex] = -1
	}
	parent[0] = 0
	queue := []int{0}
	for queueHead := 0; queueHead < len(queue); queueHead++ {
		vertex := queue[queueHead]
		for _, incidence := range adjacency[vertex] {
			if incidence.edgeID == parentEdge[vertex] {
				continue
			}
			if parent[incidence.vertex] >= 0 {
				return nil, ErrNotTree
			}
			parent[incidence.vertex] = vertex
			parentEdge[incidence.vertex] = incidence.edgeID
			queue = append(queue, incidence.vertex)
		}
	}
	if len(queue) != vertexCount {
		return nil, ErrNotTree
	}

	recordHead := make([]int, vertexCount)
	for vertex := range recordHead {
		recordHead[vertex] = -1
	}
	records := make([]centroidNearestRecord, 0, vertexCount)
	blocked := make([]bool, vertexCount)
	walkParent := make([]int, vertexCount)
	subtreeSize := make([]int, vertexCount)
	work := []int{0}
	for len(work) > 0 {
		last := len(work) - 1
		seed := work[last]
		work = work[:last]
		if blocked[seed] {
			continue
		}

		component := []int{seed}
		walkParent[seed] = -1
		for cursor := 0; cursor < len(component); cursor++ {
			vertex := component[cursor]
			for _, incidence := range adjacency[vertex] {
				neighbor := incidence.vertex
				if blocked[neighbor] || neighbor == walkParent[vertex] {
					continue
				}
				walkParent[neighbor] = vertex
				component = append(component, neighbor)
			}
		}
		for _, vertex := range component {
			subtreeSize[vertex] = 1
		}
		for index := len(component) - 1; index > 0; index-- {
			vertex := component[index]
			subtreeSize[walkParent[vertex]] += subtreeSize[vertex]
		}

		total := len(component)
		centroid := -1
		for _, vertex := range component {
			largestPart := total - subtreeSize[vertex]
			for _, incidence := range adjacency[vertex] {
				if !blocked[incidence.vertex] && walkParent[incidence.vertex] == vertex && subtreeSize[incidence.vertex] > largestPart {
					largestPart = subtreeSize[incidence.vertex]
				}
			}
			if largestPart <= total/2 {
				centroid = vertex
				break
			}
		}
		if centroid < 0 {
			return nil, ErrNotTree
		}

		blocked[centroid] = true
		appendCentroidNearestRecord(&records, recordHead, centroid, centroid, 0)
		for _, incidence := range adjacency[centroid] {
			neighbor := incidence.vertex
			if blocked[neighbor] {
				continue
			}
			work = append(work, neighbor)
			walk := []centroidNearestWalk{{vertex: neighbor, parent: centroid, distance: 1}}
			for cursor := 0; cursor < len(walk); cursor++ {
				current := walk[cursor]
				appendCentroidNearestRecord(&records, recordHead, current.vertex, centroid, current.distance)
				for _, next := range adjacency[current.vertex] {
					if blocked[next.vertex] || next.vertex == current.parent {
						continue
					}
					walk = append(walk, centroidNearestWalk{vertex: next.vertex, parent: current.vertex, distance: current.distance + 1})
				}
			}
		}
	}

	pairs := make([]centroidNearestPair, len(records))
	for recordID, record := range records {
		pairs[recordID] = centroidNearestPair{centroid: record.centroid, distance: record.distance, record: recordID}
	}
	centroidNearestCountingSort(pairs, vertexCount, true)
	centroidNearestCountingSort(pairs, vertexCount, false)
	coordinateStart := make([]int, vertexCount)
	coordinateCount := make([]int, vertexCount)
	coordinates := make([]int, 0, len(records))
	previousCentroid, previousDistance := -1, -1
	for _, pair := range pairs {
		if pair.centroid != previousCentroid || pair.distance != previousDistance {
			if coordinateCount[pair.centroid] == 0 {
				coordinateStart[pair.centroid] = len(coordinates)
			}
			coordinates = append(coordinates, pair.distance)
			coordinateCount[pair.centroid]++
			previousCentroid, previousDistance = pair.centroid, pair.distance
		}
		records[pair.record].rank = coordinateCount[pair.centroid] - 1
	}

	fenwickStart := make([]int, vertexCount)
	fenwickLength := 0
	for centroid := 0; centroid < vertexCount; centroid++ {
		fenwickStart[centroid] = fenwickLength
		fenwickLength += coordinateCount[centroid] + 1
	}
	minimumRank := make([]int, vertexCount)
	for centroid := range minimumRank {
		minimumRank[centroid] = -1
	}
	return &CentroidNearest{
		length: vertexCount, records: records, vertexRecord: recordHead,
		coordinateStart: coordinateStart, coordinateCount: coordinateCount,
		coordinates: coordinates, frequency: make([]int, len(coordinates)),
		fenwickStart: fenwickStart, fenwick: make([]int, fenwickLength),
		minimumRank: minimumRank, active: make([]bool, vertexCount),
	}, nil
}

func appendCentroidNearestRecord(records *[]centroidNearestRecord, heads []int, vertex, centroid, distance int) {
	*records = append(*records, centroidNearestRecord{
		centroid: centroid, distance: distance, next: heads[vertex], rank: -1,
	})
	heads[vertex] = len(*records) - 1
}

// centroidNearestCountingSort performs a stable counting sort by centroid
// (when byDistance is false) or distance (when it is true).
func centroidNearestCountingSort(pairs []centroidNearestPair, keyCount int, byDistance bool) {
	counts := make([]int, keyCount)
	for _, pair := range pairs {
		key := pair.centroid
		if byDistance {
			key = pair.distance
		}
		counts[key]++
	}
	position := 0
	for key := range counts {
		count := counts[key]
		counts[key] = position
		position += count
	}
	sorted := make([]centroidNearestPair, len(pairs))
	for _, pair := range pairs {
		key := pair.centroid
		if byDistance {
			key = pair.distance
		}
		sorted[counts[key]] = pair
		counts[key]++
	}
	copy(pairs, sorted)
}

func (index *CentroidNearest) valid(vertex int) bool {
	return index != nil && vertex >= 0 && vertex < index.length
}

func (index *CentroidNearest) updateFrequency(centroid, rank, delta int) {
	frequencyIndex := index.coordinateStart[centroid] + rank
	index.frequency[frequencyIndex] += delta
	for position := rank + 1; position <= index.coordinateCount[centroid]; position += position & -position {
		index.fenwick[index.fenwickStart[centroid]+position] += delta
	}
}

func (index *CentroidNearest) firstActiveRank(centroid int) int {
	count := index.coordinateCount[centroid]
	position := 0
	prefix := 0
	step := 1
	for step <= count/2 {
		step *= 2
	}
	for step > 0 {
		next := position + step
		if next <= count && prefix+index.fenwick[index.fenwickStart[centroid]+next] < 1 {
			position = next
			prefix += index.fenwick[index.fenwickStart[centroid]+next]
		}
		step /= 2
	}
	if position >= count {
		return -1
	}
	return position
}

// Activate marks an inactive vertex. It returns false for an invalid or
// already-active vertex.
func (index *CentroidNearest) Activate(vertex int) bool {
	if !index.valid(vertex) || index.active[vertex] {
		return false
	}
	index.active[vertex] = true
	for recordID := index.vertexRecord[vertex]; recordID >= 0; recordID = index.records[recordID].next {
		record := index.records[recordID]
		index.updateFrequency(record.centroid, record.rank, 1)
		if index.minimumRank[record.centroid] < 0 || record.rank < index.minimumRank[record.centroid] {
			index.minimumRank[record.centroid] = record.rank
		}
	}
	return true
}

// Deactivate unmarks an active vertex. It returns false for an invalid or
// already-inactive vertex.
func (index *CentroidNearest) Deactivate(vertex int) bool {
	if !index.valid(vertex) || !index.active[vertex] {
		return false
	}
	index.active[vertex] = false
	for recordID := index.vertexRecord[vertex]; recordID >= 0; recordID = index.records[recordID].next {
		record := index.records[recordID]
		slot := index.coordinateStart[record.centroid] + record.rank
		index.updateFrequency(record.centroid, record.rank, -1)
		if record.rank == index.minimumRank[record.centroid] && index.frequency[slot] == 0 {
			index.minimumRank[record.centroid] = index.firstActiveRank(record.centroid)
		}
	}
	return true
}

// IsActive reports whether a valid vertex is marked active.
func (index *CentroidNearest) IsActive(vertex int) bool {
	return index.valid(vertex) && index.active[vertex]
}

// NearestDistance returns the tree distance to the closest active vertex.
// It returns false for an invalid vertex or when no vertex is active.
func (index *CentroidNearest) NearestDistance(vertex int) (int, bool) {
	if !index.valid(vertex) {
		return 0, false
	}
	nearest := -1
	for recordID := index.vertexRecord[vertex]; recordID >= 0; recordID = index.records[recordID].next {
		record := index.records[recordID]
		rank := index.minimumRank[record.centroid]
		if rank < 0 {
			continue
		}
		distance := record.distance + index.coordinates[index.coordinateStart[record.centroid]+rank]
		if nearest < 0 || distance < nearest {
			nearest = distance
		}
	}
	if nearest < 0 {
		return 0, false
	}
	return nearest, true
}
