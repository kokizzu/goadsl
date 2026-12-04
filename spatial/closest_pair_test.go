package spatial

import (
	"math/rand"
	"testing"
)

func TestClosestPairDegenerateDuplicateAndTieCases(t *testing.T) {
	tests := []struct {
		name   string
		points []IntPoint2
		want   ClosestPairResult
	}{
		{name: "empty"},
		{name: "singleton", points: []IntPoint2{{X: 1, Y: 2}}},
		{
			name:   "two points",
			points: []IntPoint2{{X: 4, Y: -1}, {X: -2, Y: 2}},
			want:   ClosestPairResult{Found: true, First: IntPoint2{X: -2, Y: 2}, Second: IntPoint2{X: 4, Y: -1}, SquaredDistance: 45},
		},
		{
			name:   "duplicate coordinates choose lexicographically first",
			points: []IntPoint2{{X: 5, Y: 5}, {X: -2, Y: 0}, {X: 5, Y: 5}, {X: -2, Y: 0}},
			want:   ClosestPairResult{Found: true, First: IntPoint2{X: -2, Y: 0}, Second: IntPoint2{X: -2, Y: 0}},
		},
		{
			name:   "square ties choose canonical pair",
			points: []IntPoint2{{X: 1, Y: 1}, {X: 0, Y: 1}, {X: 1, Y: 0}, {X: 0, Y: 0}},
			want:   ClosestPairResult{Found: true, First: IntPoint2{X: 0, Y: 0}, Second: IntPoint2{X: 0, Y: 1}, SquaredDistance: 1},
		},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			got, err := ClosestPair(test.points)
			if err != nil {
				t.Fatal(err)
			}
			if got != test.want {
				t.Fatalf("ClosestPair(%v) = %+v, want %+v", test.points, got, test.want)
			}
		})
	}
}

func TestClosestPairExactRangeAndOverflowBound(t *testing.T) {
	if _, err := ClosestPair([]IntPoint2{{X: ConvexHullCoordinateLimit + 1}}); err != ErrCoordinateRange {
		t.Fatalf("ClosestPair(out-of-range) error = %v, want %v", err, ErrCoordinateRange)
	}
	points := []IntPoint2{
		{X: -ConvexHullCoordinateLimit, Y: -ConvexHullCoordinateLimit},
		{X: ConvexHullCoordinateLimit, Y: -ConvexHullCoordinateLimit},
		{X: ConvexHullCoordinateLimit, Y: ConvexHullCoordinateLimit},
		{X: -ConvexHullCoordinateLimit, Y: ConvexHullCoordinateLimit},
	}
	got, err := ClosestPair(points)
	if err != nil {
		t.Fatal(err)
	}
	if !got.Found || got.SquaredDistance != 4_000_000_000_000_000_000 {
		t.Fatalf("ClosestPair(extreme square) = %+v, want squared distance 4000000000000000000", got)
	}
}

func TestClosestPairMatchesBruteForce(t *testing.T) {
	rng := rand.New(rand.NewSource(1983))
	for trial := 0; trial < 800; trial++ {
		points := make([]IntPoint2, rng.Intn(41))
		for i := range points {
			points[i] = IntPoint2{X: int64(rng.Intn(81) - 40), Y: int64(rng.Intn(81) - 40)}
		}
		got, err := ClosestPair(points)
		if err != nil {
			t.Fatalf("trial %d ClosestPair: %v", trial, err)
		}
		want := bruteClosestPair(points)
		if got != want {
			t.Fatalf("trial %d ClosestPair(%v) = %+v, brute force wants %+v", trial, points, got, want)
		}
	}
}

func bruteClosestPair(points []IntPoint2) ClosestPairResult {
	best := ClosestPairResult{}
	for i, first := range points {
		for _, second := range points[i+1:] {
			best = betterClosestPair(best, closestPairOf(first, second))
		}
	}
	return best
}
