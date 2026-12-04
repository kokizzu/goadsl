package spatial

import "sort"

// ClosestPairResult describes the closest two input coordinates. Identical
// coordinates are reported as a zero-distance pair with equal endpoints.
// Found is false when fewer than two points are supplied.
type ClosestPairResult struct {
	Found           bool
	First           IntPoint2
	Second          IntPoint2
	SquaredDistance int64
}

// ClosestPair returns a closest pair of points in O(n log n) time and O(n)
// auxiliary space using divide and conquer. Equal-distance pairs are resolved
// by lexicographic endpoint order. Coordinates must be within
// ±ConvexHullCoordinateLimit so squared distances fit exactly in int64.
func ClosestPair(points []IntPoint2) (ClosestPairResult, error) {
	ordered := append([]IntPoint2(nil), points...)
	for _, point := range ordered {
		if !validIntPoint2(point) {
			return ClosestPairResult{}, ErrCoordinateRange
		}
	}
	if len(ordered) < 2 {
		return ClosestPairResult{}, nil
	}
	sort.Slice(ordered, func(i, j int) bool { return intPoint2Less(ordered[i], ordered[j]) })
	for i := 1; i < len(ordered); i++ {
		if ordered[i] == ordered[i-1] {
			return closestPairOf(ordered[i], ordered[i]), nil
		}
	}

	scratch := make([]IntPoint2, len(ordered))
	return closestPairDivide(ordered, scratch), nil
}

func closestPairDivide(points, scratch []IntPoint2) ClosestPairResult {
	if len(points) <= 3 {
		best := ClosestPairResult{}
		for i, first := range points {
			for _, second := range points[i+1:] {
				best = betterClosestPair(best, closestPairOf(first, second))
			}
		}
		sort.Slice(points, func(i, j int) bool { return intPoint2YLess(points[i], points[j]) })
		return best
	}

	middle := len(points) / 2
	middleX := points[middle].X
	best := betterClosestPair(
		closestPairDivide(points[:middle], scratch[:middle]),
		closestPairDivide(points[middle:], scratch[middle:]),
	)

	left, right := 0, middle
	for output := range points {
		if right == len(points) || left < middle && intPoint2YLess(points[left], points[right]) {
			scratch[output] = points[left]
			left++
		} else {
			scratch[output] = points[right]
			right++
		}
	}
	copy(points, scratch)

	stripLength := 0
	for _, point := range points {
		dx := point.X - middleX
		if dx*dx <= best.SquaredDistance {
			scratch[stripLength] = point
			stripLength++
		}
	}
	for i := 0; i < stripLength; i++ {
		for j := i + 1; j < stripLength; j++ {
			dy := scratch[j].Y - scratch[i].Y
			if dy*dy > best.SquaredDistance {
				break
			}
			best = betterClosestPair(best, closestPairOf(scratch[i], scratch[j]))
		}
	}
	return best
}

func closestPairOf(first, second IntPoint2) ClosestPairResult {
	if intPoint2Less(second, first) {
		first, second = second, first
	}
	dx, dy := second.X-first.X, second.Y-first.Y
	return ClosestPairResult{Found: true, First: first, Second: second, SquaredDistance: dx*dx + dy*dy}
}

func betterClosestPair(left, right ClosestPairResult) ClosestPairResult {
	if !right.Found {
		return left
	}
	if !left.Found || right.SquaredDistance < left.SquaredDistance ||
		right.SquaredDistance == left.SquaredDistance && closestPairResultLess(right, left) {
		return right
	}
	return left
}

func closestPairResultLess(left, right ClosestPairResult) bool {
	if left.First != right.First {
		return intPoint2Less(left.First, right.First)
	}
	return intPoint2Less(left.Second, right.Second)
}

func intPoint2YLess(left, right IntPoint2) bool {
	if left.Y != right.Y {
		return left.Y < right.Y
	}
	return left.X < right.X
}
