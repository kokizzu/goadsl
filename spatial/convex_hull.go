package spatial

import (
	"errors"
	"sort"
)

// ConvexHullCoordinateLimit bounds each coordinate so orientation
// determinants and squared distances fit exactly in int64 arithmetic.
const ConvexHullCoordinateLimit int64 = 1_000_000_000

var ErrCoordinateRange = errors.New("spatial: integer point coordinate is outside the exact-arithmetic range")

// IntPoint2 is a two-dimensional integer point used by the exact planar
// geometry routines in this package.
type IntPoint2 struct {
	X int64
	Y int64
}

// Diameter is the canonical farthest pair in a point set. SquaredDistance
// avoids an unnecessary square root and is exact within the supported range.
type Diameter struct {
	First           IntPoint2
	Second          IntPoint2
	SquaredDistance int64
}

// ConvexHull returns the unique extreme points in counterclockwise order,
// starting at the lexicographically smallest point. Duplicate points and
// collinear boundary points are removed. Empty and singleton inputs are
// preserved. It uses Andrew's monotone-chain algorithm in O(n log n) time.
// Coordinates must be within ±ConvexHullCoordinateLimit so orientation tests
// remain exact in int64 arithmetic.
func ConvexHull(points []IntPoint2) ([]IntPoint2, error) {
	ordered := append([]IntPoint2(nil), points...)
	for _, point := range ordered {
		if !validIntPoint2(point) {
			return nil, ErrCoordinateRange
		}
	}
	sort.Slice(ordered, func(i, j int) bool { return intPoint2Less(ordered[i], ordered[j]) })

	unique := ordered[:0]
	for _, point := range ordered {
		if len(unique) == 0 || unique[len(unique)-1] != point {
			unique = append(unique, point)
		}
	}
	ordered = unique
	if len(ordered) <= 1 {
		return ordered, nil
	}

	lower := make([]IntPoint2, 0, len(ordered))
	for _, point := range ordered {
		for len(lower) >= 2 && crossIntPoint2(lower[len(lower)-2], lower[len(lower)-1], point) <= 0 {
			lower = lower[:len(lower)-1]
		}
		lower = append(lower, point)
	}

	upper := make([]IntPoint2, 0, len(ordered))
	for i := len(ordered) - 1; i >= 0; i-- {
		point := ordered[i]
		for len(upper) >= 2 && crossIntPoint2(upper[len(upper)-2], upper[len(upper)-1], point) <= 0 {
			upper = upper[:len(upper)-1]
		}
		upper = append(upper, point)
	}

	hull := make([]IntPoint2, 0, len(lower)+len(upper)-2)
	hull = append(hull, lower[:len(lower)-1]...)
	hull = append(hull, upper[:len(upper)-1]...)
	return hull, nil
}

// HullDiameter returns the farthest pair from a strict counterclockwise hull
// produced by ConvexHull. Rotating calipers examines O(n) antipodal pairs.
// Equal-distance pairs use lexicographic endpoint order for deterministic
// results. Coordinates outside the exact-arithmetic range are rejected.
func HullDiameter(hull []IntPoint2) (Diameter, error) {
	for _, point := range hull {
		if !validIntPoint2(point) {
			return Diameter{}, ErrCoordinateRange
		}
	}
	if len(hull) == 0 {
		return Diameter{}, nil
	}
	if len(hull) == 1 {
		return Diameter{First: hull[0], Second: hull[0]}, nil
	}
	if len(hull) == 2 {
		return makeDiameter(hull[0], hull[1]), nil
	}

	best := Diameter{}
	initialized := false
	consider := func(first, second IntPoint2) {
		candidate := makeDiameter(first, second)
		if !initialized || candidate.SquaredDistance > best.SquaredDistance ||
			candidate.SquaredDistance == best.SquaredDistance && diameterPairLess(candidate, best) {
			best = candidate
			initialized = true
		}
	}

	n := len(hull)
	j := 1
	for i := range hull {
		nextI := (i + 1) % n
		for {
			nextJ := (j + 1) % n
			if crossIntPoint2(hull[i], hull[nextI], hull[nextJ]) <= crossIntPoint2(hull[i], hull[nextI], hull[j]) {
				break
			}
			j = nextJ
		}
		consider(hull[i], hull[j])
		consider(hull[nextI], hull[j])
		nextJ := (j + 1) % n
		if crossIntPoint2(hull[i], hull[nextI], hull[nextJ]) == crossIntPoint2(hull[i], hull[nextI], hull[j]) {
			consider(hull[i], hull[nextJ])
			consider(hull[nextI], hull[nextJ])
		}
	}
	return best, nil
}

func validIntPoint2(point IntPoint2) bool {
	return point.X >= -ConvexHullCoordinateLimit && point.X <= ConvexHullCoordinateLimit &&
		point.Y >= -ConvexHullCoordinateLimit && point.Y <= ConvexHullCoordinateLimit
}

func intPoint2Less(left, right IntPoint2) bool {
	if left.X != right.X {
		return left.X < right.X
	}
	return left.Y < right.Y
}

func crossIntPoint2(origin, first, second IntPoint2) int64 {
	return (first.X-origin.X)*(second.Y-origin.Y) - (first.Y-origin.Y)*(second.X-origin.X)
}

func makeDiameter(first, second IntPoint2) Diameter {
	if intPoint2Less(second, first) {
		first, second = second, first
	}
	dx, dy := second.X-first.X, second.Y-first.Y
	return Diameter{First: first, Second: second, SquaredDistance: dx*dx + dy*dy}
}

func diameterPairLess(left, right Diameter) bool {
	if left.First != right.First {
		return intPoint2Less(left.First, right.First)
	}
	return intPoint2Less(left.Second, right.Second)
}
