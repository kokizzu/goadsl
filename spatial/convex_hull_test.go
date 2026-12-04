package spatial

import (
	"math/rand"
	"testing"
)

func TestConvexHullOrderDuplicatesCollinearAndDegenerateInputs(t *testing.T) {
	tests := []struct {
		name  string
		input []IntPoint2
		want  []IntPoint2
	}{
		{name: "empty"},
		{name: "singleton", input: []IntPoint2{{X: 3, Y: -2}}, want: []IntPoint2{{X: 3, Y: -2}}},
		{
			name: "square drops interior edge and duplicate points",
			input: []IntPoint2{
				{X: 1, Y: 1}, {X: 0, Y: 1}, {X: 1, Y: 0}, {X: 0, Y: 0},
				{X: 0, Y: 0}, {X: 0, Y: 2}, {X: 0, Y: 1}, {X: 2, Y: 0},
				{X: 2, Y: 2}, {X: 1, Y: 2}, {X: 1, Y: 1},
			},
			want: []IntPoint2{{X: 0, Y: 0}, {X: 2, Y: 0}, {X: 2, Y: 2}, {X: 0, Y: 2}},
		},
		{
			name:  "all collinear",
			input: []IntPoint2{{X: 3, Y: 3}, {X: -2, Y: -2}, {X: 0, Y: 0}, {X: 3, Y: 3}},
			want:  []IntPoint2{{X: -2, Y: -2}, {X: 3, Y: 3}},
		},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			got, err := ConvexHull(test.input)
			if err != nil {
				t.Fatal(err)
			}
			if !sameIntPoints(got, test.want) {
				t.Fatalf("ConvexHull(%v) = %v, want %v", test.input, got, test.want)
			}
		})
	}
}

func TestConvexHullRejectsCoordinatesOutsideExactRange(t *testing.T) {
	for _, point := range []IntPoint2{
		{X: ConvexHullCoordinateLimit + 1},
		{X: -ConvexHullCoordinateLimit - 1},
		{Y: ConvexHullCoordinateLimit + 1},
		{Y: -ConvexHullCoordinateLimit - 1},
	} {
		if _, err := ConvexHull([]IntPoint2{point}); err != ErrCoordinateRange {
			t.Fatalf("ConvexHull(%v) error = %v, want %v", point, err, ErrCoordinateRange)
		}
		if _, err := HullDiameter([]IntPoint2{point}); err != ErrCoordinateRange {
			t.Fatalf("HullDiameter(%v) error = %v, want %v", point, err, ErrCoordinateRange)
		}
	}
}

func TestHullDiameterHandlesDegenerateAndTiedPairs(t *testing.T) {
	tests := []struct {
		name string
		hull []IntPoint2
		want Diameter
	}{
		{name: "empty"},
		{
			name: "one point",
			hull: []IntPoint2{{X: 4, Y: -1}},
			want: Diameter{First: IntPoint2{X: 4, Y: -1}, Second: IntPoint2{X: 4, Y: -1}},
		},
		{
			name: "two points",
			hull: []IntPoint2{{X: 4, Y: -1}, {X: -2, Y: 2}},
			want: Diameter{First: IntPoint2{X: -2, Y: 2}, Second: IntPoint2{X: 4, Y: -1}, SquaredDistance: 45},
		},
		{
			name: "square tie is lexicographic",
			hull: []IntPoint2{{X: 0, Y: 0}, {X: 2, Y: 0}, {X: 2, Y: 2}, {X: 0, Y: 2}},
			want: Diameter{First: IntPoint2{X: 0, Y: 0}, Second: IntPoint2{X: 2, Y: 2}, SquaredDistance: 8},
		},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			got, err := HullDiameter(test.hull)
			if err != nil {
				t.Fatal(err)
			}
			if got != test.want {
				t.Fatalf("HullDiameter(%v) = %+v, want %+v", test.hull, got, test.want)
			}
		})
	}

	extreme := []IntPoint2{
		{X: -ConvexHullCoordinateLimit, Y: -ConvexHullCoordinateLimit},
		{X: ConvexHullCoordinateLimit, Y: -ConvexHullCoordinateLimit},
		{X: ConvexHullCoordinateLimit, Y: ConvexHullCoordinateLimit},
		{X: -ConvexHullCoordinateLimit, Y: ConvexHullCoordinateLimit},
	}
	hull, err := ConvexHull(extreme)
	if err != nil {
		t.Fatal(err)
	}
	got, err := HullDiameter(hull)
	if err != nil {
		t.Fatal(err)
	}
	if got.SquaredDistance != 8_000_000_000_000_000_000 {
		t.Fatalf("extreme-coordinate squared distance = %d, want 8000000000000000000", got.SquaredDistance)
	}
}

func TestConvexHullAndDiameterMatchBruteForce(t *testing.T) {
	rng := rand.New(rand.NewSource(1979))
	for trial := 0; trial < 600; trial++ {
		points := make([]IntPoint2, rng.Intn(31))
		for i := range points {
			points[i] = IntPoint2{X: int64(rng.Intn(61) - 30), Y: int64(rng.Intn(61) - 30)}
		}
		hull, err := ConvexHull(points)
		if err != nil {
			t.Fatalf("trial %d ConvexHull: %v", trial, err)
		}
		if !hullContainsAll(hull, points) {
			t.Fatalf("trial %d hull %v does not contain all points %v", trial, hull, points)
		}
		got, err := HullDiameter(hull)
		if err != nil {
			t.Fatalf("trial %d HullDiameter: %v", trial, err)
		}
		want := bruteDiameter(points)
		if got != want {
			t.Fatalf("trial %d HullDiameter(%v) = %+v, brute force wants %+v", trial, hull, got, want)
		}
	}
}

func hullContainsAll(hull, points []IntPoint2) bool {
	switch len(hull) {
	case 0:
		return len(points) == 0
	case 1:
		for _, point := range points {
			if point != hull[0] {
				return false
			}
		}
	case 2:
		for _, point := range points {
			if crossIntPoint2(hull[0], hull[1], point) != 0 ||
				point.X < hull[0].X && point.X < hull[1].X || point.X > hull[0].X && point.X > hull[1].X ||
				point.Y < hull[0].Y && point.Y < hull[1].Y || point.Y > hull[0].Y && point.Y > hull[1].Y {
				return false
			}
		}
	default:
		for i, first := range hull {
			second := hull[(i+1)%len(hull)]
			third := hull[(i+2)%len(hull)]
			if crossIntPoint2(first, second, third) <= 0 {
				return false
			}
			for _, point := range points {
				if crossIntPoint2(first, second, point) < 0 {
					return false
				}
			}
		}
	}
	return true
}

func bruteDiameter(points []IntPoint2) Diameter {
	best := Diameter{}
	initialized := false
	for i, first := range points {
		for _, second := range points[i:] {
			candidate := makeDiameter(first, second)
			if !initialized || candidate.SquaredDistance > best.SquaredDistance ||
				candidate.SquaredDistance == best.SquaredDistance && diameterPairLess(candidate, best) {
				best = candidate
				initialized = true
			}
		}
	}
	return best
}

func sameIntPoints(left, right []IntPoint2) bool {
	if len(left) != len(right) {
		return false
	}
	for i := range left {
		if left[i] != right[i] {
			return false
		}
	}
	return true
}
