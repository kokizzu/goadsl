// Package optimization contains optimization data structures.
package optimization

import (
	"errors"
	"math"
	"sort"
)

// LiChaoLine is the linear function Slope*x + Intercept.
type LiChaoLine struct {
	Slope     int64
	Intercept int64
}

// MinLiChaoTree maintains the minimum of inserted lines over a fixed set of
// sorted, distinct query coordinates.
type MinLiChaoTree struct {
	coordinates []int64
	lines       []LiChaoLine
	present     []bool
}

var (
	// ErrInvalidLiChaoCoordinates is returned for unsorted or repeated coordinates.
	ErrInvalidLiChaoCoordinates = errors.New("optimization: Li Chao coordinates must be strictly increasing")
	// ErrLiChaoTreeTooLarge is returned when the backing node-array size would overflow int.
	ErrLiChaoTreeTooLarge = errors.New("optimization: Li Chao coordinate set is too large")
	// ErrEmptyLiChaoDomain is returned when a line is added to an empty coordinate set.
	ErrEmptyLiChaoDomain = errors.New("optimization: cannot add a line to an empty Li Chao domain")
	// ErrLiChaoEvaluationOverflow is returned when a line cannot be evaluated safely over the full domain.
	ErrLiChaoEvaluationOverflow = errors.New("optimization: Li Chao line evaluation exceeds int64")
)

// NewMinLiChaoTree copies coordinates and creates a minimum Li Chao tree.
// Coordinates must be strictly increasing; an empty coordinate set is valid,
// but cannot accept lines or answer queries. The tree uses O(n) space for n
// coordinates.
func NewMinLiChaoTree(coordinates []int64) (*MinLiChaoTree, error) {
	if len(coordinates) > int(^uint(0)>>1)/4 {
		return nil, ErrLiChaoTreeTooLarge
	}
	for index := 1; index < len(coordinates); index++ {
		if coordinates[index-1] >= coordinates[index] {
			return nil, ErrInvalidLiChaoCoordinates
		}
	}
	return &MinLiChaoTree{
		coordinates: append([]int64(nil), coordinates...),
		lines:       make([]LiChaoLine, 4*len(coordinates)),
		present:     make([]bool, 4*len(coordinates)),
	}, nil
}

// AddLine inserts a line in O(log n) time, where n is the number of query
// coordinates. It returns ErrLiChaoEvaluationOverflow if slope*x or the final
// line value cannot be represented as int64 at either domain endpoint. Each
// line is monotone or constant over the sorted domain, so endpoint validation
// guarantees safe evaluation at every coordinate in between.
func (tree *MinLiChaoTree) AddLine(line LiChaoLine) error {
	if tree == nil || len(tree.coordinates) == 0 {
		return ErrEmptyLiChaoDomain
	}
	if _, ok := evaluateLiChaoLine(line, tree.coordinates[0]); !ok {
		return ErrLiChaoEvaluationOverflow
	}
	if _, ok := evaluateLiChaoLine(line, tree.coordinates[len(tree.coordinates)-1]); !ok {
		return ErrLiChaoEvaluationOverflow
	}

	node, left, right := 1, 0, len(tree.coordinates)
	for {
		if !tree.present[node] {
			tree.lines[node] = line
			tree.present[node] = true
			return nil
		}
		middle := left + (right-left)/2
		current := tree.lines[node]
		leftBetter := liChaoLineLessAt(line, current, tree.coordinates[left])
		middleBetter := liChaoLineLessAt(line, current, tree.coordinates[middle])
		if middleBetter {
			tree.lines[node], line = line, current
		}
		if right-left == 1 {
			return nil
		}
		if leftBetter != middleBetter {
			node *= 2
			right = middle
		} else {
			node = node*2 + 1
			left = middle
		}
	}
}

// Query returns the minimum value among inserted lines at x. It returns false
// when x is not in the configured coordinate set or no line has been added.
// A successful query takes O(log n) time.
func (tree *MinLiChaoTree) Query(x int64) (int64, bool) {
	if tree == nil || len(tree.coordinates) == 0 {
		return 0, false
	}
	index := sort.Search(len(tree.coordinates), func(i int) bool { return tree.coordinates[i] >= x })
	if index == len(tree.coordinates) || tree.coordinates[index] != x {
		return 0, false
	}

	node, left, right := 1, 0, len(tree.coordinates)
	var minimum int64
	found := false
	for {
		if tree.present[node] {
			value, ok := evaluateLiChaoLine(tree.lines[node], x)
			if !ok {
				return 0, false // AddLine validates every inserted line over this domain.
			}
			if !found || value < minimum {
				minimum = value
				found = true
			}
		}
		if right-left == 1 {
			return minimum, found
		}
		middle := left + (right-left)/2
		if index < middle {
			node *= 2
			right = middle
		} else {
			node = node*2 + 1
			left = middle
		}
	}
}

func liChaoLineLessAt(first, second LiChaoLine, x int64) bool {
	firstValue, firstOK := evaluateLiChaoLine(first, x)
	secondValue, secondOK := evaluateLiChaoLine(second, x)
	return firstOK && secondOK && firstValue < secondValue
}

func evaluateLiChaoLine(line LiChaoLine, x int64) (int64, bool) {
	product, ok := checkedLiChaoMultiply(line.Slope, x)
	if !ok {
		return 0, false
	}
	return checkedLiChaoAdd(product, line.Intercept)
}

func checkedLiChaoMultiply(first, second int64) (int64, bool) {
	if first == 0 || second == 0 {
		return 0, true
	}
	if first > 0 {
		if second > 0 && first > math.MaxInt64/second || second < 0 && second < math.MinInt64/first {
			return 0, false
		}
	} else if second > 0 {
		if first < math.MinInt64/second {
			return 0, false
		}
	} else if first < math.MaxInt64/second {
		return 0, false
	}
	return first * second, true
}

func checkedLiChaoAdd(first, second int64) (int64, bool) {
	if second > 0 && first > math.MaxInt64-second || second < 0 && first < math.MinInt64-second {
		return 0, false
	}
	return first + second, true
}
