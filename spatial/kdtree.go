package spatial

import (
	"errors"
	"math"
)

var (
	ErrDimensions  = errors.New("spatial: coordinate dimension mismatch")
	ErrBounds      = errors.New("spatial: invalid range bounds")
	ErrCoordinates = errors.New("spatial: coordinates must be finite")
)

// Point is a coordinate/value pair stored in a KDTree. Coordinates are copied
// when the tree is built, and query results own their coordinate slices.
type Point[T any] struct {
	Coordinates []float64
	Value       T
}

type kdEntry[T any] struct {
	point   Point[T]
	ordinal int
}

type kdNode[T any] struct {
	entry       kdEntry[T]
	axis        int
	left, right *kdNode[T]
}

// KDTree is a static, balanced k-d tree for finite, fixed-dimension points.
// Build it with NewKDTree; range bounds are inclusive and nearest distances
// are Euclidean. Equal-distance nearest points favor earlier input entries.
type KDTree[T any] struct {
	dimensions int
	length     int
	root       *kdNode[T]
}

// NewKDTree builds a balanced tree by selecting each subtree's median on its
// splitting axis. Median selection usually takes O(n log n) total build time;
// its deterministic quickselect pivot has an O(n²) worst case. Storage is O(n).
func NewKDTree[T any](dimensions int, points []Point[T]) (*KDTree[T], error) {
	if dimensions <= 0 {
		return nil, ErrDimensions
	}
	entries := make([]kdEntry[T], len(points))
	for i, point := range points {
		if len(point.Coordinates) != dimensions {
			return nil, ErrDimensions
		}
		coordinates := append([]float64(nil), point.Coordinates...)
		for _, coordinate := range coordinates {
			if math.IsNaN(coordinate) || math.IsInf(coordinate, 0) {
				return nil, ErrCoordinates
			}
		}
		entries[i] = kdEntry[T]{
			point:   Point[T]{Coordinates: coordinates, Value: point.Value},
			ordinal: i,
		}
	}
	tree := &KDTree[T]{dimensions: dimensions, length: len(entries)}
	tree.root = buildKD(entries, 0, dimensions)
	return tree, nil
}

// Len returns the number of indexed points.
func (tree *KDTree[T]) Len() int { return tree.length }

// Dimensions returns the fixed coordinate dimension of the tree.
func (tree *KDTree[T]) Dimensions() int { return tree.dimensions }

// Range returns all points inside the inclusive axis-aligned bounds. Result
// order is unspecified. Both bounds must have the tree's dimension, contain
// finite values, and satisfy minimum[i] <= maximum[i].
func (tree *KDTree[T]) Range(minimum, maximum []float64) ([]Point[T], error) {
	if tree == nil || len(minimum) != tree.dimensions || len(maximum) != tree.dimensions {
		return nil, ErrDimensions
	}
	for i := range minimum {
		if !finite(minimum[i]) || !finite(maximum[i]) || minimum[i] > maximum[i] {
			return nil, ErrBounds
		}
	}
	points := make([]Point[T], 0)
	rangeKD(tree.root, minimum, maximum, &points)
	return points, nil
}

// Nearest returns the closest indexed point and its Euclidean distance. It
// returns found=false for an empty tree. The query must have finite
// coordinates and the same dimension as the tree.
func (tree *KDTree[T]) Nearest(query []float64) (point Point[T], distance float64, found bool, err error) {
	if tree == nil || len(query) != tree.dimensions {
		return Point[T]{}, 0, false, ErrDimensions
	}
	for _, coordinate := range query {
		if !finite(coordinate) {
			return Point[T]{}, 0, false, ErrCoordinates
		}
	}
	var best kdEntry[T]
	bestDistance := math.Inf(1)
	nearestKD(tree.root, query, &best, &bestDistance, &found)
	if !found {
		return Point[T]{}, 0, false, nil
	}
	return clonePoint(best.point), bestDistance, true, nil
}

func buildKD[T any](entries []kdEntry[T], depth, dimensions int) *kdNode[T] {
	if len(entries) == 0 {
		return nil
	}
	axis := depth % dimensions
	middle := len(entries) / 2
	selectKD(entries, middle, axis)
	node := &kdNode[T]{entry: entries[middle], axis: axis}
	node.left = buildKD(entries[:middle], depth+1, dimensions)
	node.right = buildKD(entries[middle+1:], depth+1, dimensions)
	return node
}

func selectKD[T any](entries []kdEntry[T], nth, axis int) {
	low, high := 0, len(entries)
	for high-low > 1 {
		pivot := entries[low+(high-low)/2]
		lessEnd, current, greaterStart := low, low, high
		for current < greaterStart {
			if kdEntryLess(entries[current], pivot, axis) {
				entries[lessEnd], entries[current] = entries[current], entries[lessEnd]
				lessEnd++
				current++
			} else if kdEntryLess(pivot, entries[current], axis) {
				greaterStart--
				entries[current], entries[greaterStart] = entries[greaterStart], entries[current]
			} else {
				current++
			}
		}
		if nth < lessEnd {
			high = lessEnd
		} else if nth >= greaterStart {
			low = greaterStart
		} else {
			return
		}
	}
}

func kdEntryLess[T any](left, right kdEntry[T], axis int) bool {
	if left.point.Coordinates[axis] != right.point.Coordinates[axis] {
		return left.point.Coordinates[axis] < right.point.Coordinates[axis]
	}
	return left.ordinal < right.ordinal
}

func rangeKD[T any](node *kdNode[T], minimum, maximum []float64, output *[]Point[T]) {
	if node == nil {
		return
	}
	inside := true
	for axis, coordinate := range node.entry.point.Coordinates {
		if coordinate < minimum[axis] || coordinate > maximum[axis] {
			inside = false
			break
		}
	}
	if inside {
		*output = append(*output, clonePoint(node.entry.point))
	}
	split := node.entry.point.Coordinates[node.axis]
	if minimum[node.axis] <= split {
		rangeKD(node.left, minimum, maximum, output)
	}
	if maximum[node.axis] >= split {
		rangeKD(node.right, minimum, maximum, output)
	}
}

func nearestKD[T any](node *kdNode[T], query []float64, best *kdEntry[T], bestDistance *float64, found *bool) {
	if node == nil {
		return
	}
	distance := pointDistance(node.entry.point.Coordinates, query)
	if !*found || distance < *bestDistance || distance == *bestDistance && node.entry.ordinal < best.ordinal {
		*best = node.entry
		*bestDistance = distance
		*found = true
	}
	axis := node.axis
	delta := query[axis] - node.entry.point.Coordinates[axis]
	near, far := node.left, node.right
	if delta > 0 {
		near, far = node.right, node.left
	}
	nearestKD(near, query, best, bestDistance, found)
	if math.Abs(delta) <= *bestDistance {
		nearestKD(far, query, best, bestDistance, found)
	}
}

func pointDistance(left, right []float64) float64 {
	distance := 0.0
	for axis := range left {
		distance = math.Hypot(distance, left[axis]-right[axis])
	}
	return distance
}

func finite(value float64) bool { return !math.IsNaN(value) && !math.IsInf(value, 0) }

func clonePoint[T any](point Point[T]) Point[T] {
	point.Coordinates = append([]float64(nil), point.Coordinates...)
	return point
}
