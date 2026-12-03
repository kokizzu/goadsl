package spatial

import (
	"math"
	"math/bits"
	"math/rand"
	"reflect"
	"testing"
)

func TestKDTreeRangeAndNearestMatchBruteForce(t *testing.T) {
	rng := rand.New(rand.NewSource(1975))
	points := make([]Point[int], 600)
	for i := range points {
		points[i] = Point[int]{Coordinates: []float64{float64(rng.Intn(81) - 40), float64(rng.Intn(81) - 40), float64(rng.Intn(81) - 40)}, Value: i}
	}
	tree, err := NewKDTree(3, points)
	if err != nil {
		t.Fatal(err)
	}
	if tree.Len() != len(points) || tree.Dimensions() != 3 {
		t.Fatalf("tree size/dimensions = %d/%d", tree.Len(), tree.Dimensions())
	}
	if height := kdHeight(tree.root); height > bits.Len(uint(len(points))) {
		t.Fatalf("tree height = %d for %d points, want at most %d", height, len(points), bits.Len(uint(len(points))))
	}
	minimum, maximum := []float64{-10, -15, -8}, []float64{12, 9, 20}
	gotRange, err := tree.Range(minimum, maximum)
	if err != nil {
		t.Fatal(err)
	}
	wantValues := make(map[int]bool)
	for _, point := range points {
		if inBounds(point.Coordinates, minimum, maximum) {
			wantValues[point.Value] = true
		}
	}
	if len(gotRange) != len(wantValues) {
		t.Fatalf("range returned %d points, want %d", len(gotRange), len(wantValues))
	}
	for _, point := range gotRange {
		if !wantValues[point.Value] || !inBounds(point.Coordinates, minimum, maximum) {
			t.Fatalf("unexpected range result: %+v", point)
		}
		delete(wantValues, point.Value)
	}
	if len(wantValues) != 0 {
		t.Fatalf("range missed values: %v", wantValues)
	}
	for trial := 0; trial < 100; trial++ {
		query := []float64{float64(rng.Intn(121) - 60), float64(rng.Intn(121) - 60), float64(rng.Intn(121) - 60)}
		got, distance, found, err := tree.Nearest(query)
		if err != nil || !found {
			t.Fatalf("Nearest(%v) = (%+v, %v, %v, %v)", query, got, distance, found, err)
		}
		wantDistance := math.Inf(1)
		for _, point := range points {
			if candidate := pointDistance(point.Coordinates, query); candidate < wantDistance {
				wantDistance = candidate
			}
		}
		if distance != wantDistance || pointDistance(got.Coordinates, query) != wantDistance {
			t.Fatalf("Nearest(%v) distance = %v for %+v, want %v", query, distance, got, wantDistance)
		}
	}
}

func TestKDTreeCopiesInputsAndQueryResults(t *testing.T) {
	coordinates := []float64{1, 2}
	tree, err := NewKDTree(2, []Point[string]{{Coordinates: coordinates, Value: "origin"}})
	if err != nil {
		t.Fatal(err)
	}
	coordinates[0] = 99
	nearest, _, found, err := tree.Nearest([]float64{1, 2})
	if err != nil || !found || !reflect.DeepEqual(nearest.Coordinates, []float64{1, 2}) {
		t.Fatalf("Nearest after input mutation = %+v, %v, %v", nearest, found, err)
	}
	nearest.Coordinates[0] = 99
	ranged, err := tree.Range([]float64{1, 2}, []float64{1, 2})
	if err != nil || len(ranged) != 1 || ranged[0].Coordinates[0] != 1 {
		t.Fatalf("Range after result mutation = %+v, %v", ranged, err)
	}
}

func TestKDTreeDuplicatesBoundariesAndEmpty(t *testing.T) {
	tree, err := NewKDTree(2, []Point[int]{
		{Coordinates: []float64{0, 0}, Value: 1},
		{Coordinates: []float64{0, 0}, Value: 2},
		{Coordinates: []float64{1, 1}, Value: 3},
	})
	if err != nil {
		t.Fatal(err)
	}
	points, err := tree.Range([]float64{0, 0}, []float64{0, 0})
	if err != nil || len(points) != 2 {
		t.Fatalf("duplicate boundary range = %+v, %v", points, err)
	}
	nearest, distance, found, err := tree.Nearest([]float64{0, 0})
	if err != nil || !found || distance != 0 || nearest.Value != 1 {
		t.Fatalf("duplicate nearest = %+v, %v, %v, %v", nearest, distance, found, err)
	}
	empty, err := NewKDTree[int](2, nil)
	if err != nil {
		t.Fatal(err)
	}
	if _, _, found, err := empty.Nearest([]float64{0, 0}); err != nil || found {
		t.Fatalf("empty nearest found=%v, err=%v", found, err)
	}
}

func TestKDTreeRejectsInvalidDimensionsAndBounds(t *testing.T) {
	if _, err := NewKDTree[int](0, nil); err == nil {
		t.Fatal("zero dimensions accepted")
	}
	if _, err := NewKDTree(2, []Point[int]{{Coordinates: []float64{1}}}); err == nil {
		t.Fatal("dimension mismatch accepted")
	}
	if _, err := NewKDTree(1, []Point[int]{{Coordinates: []float64{math.NaN()}}}); err == nil {
		t.Fatal("NaN point accepted")
	}
	tree, _ := NewKDTree[int](1, nil)
	if _, err := tree.Range([]float64{2}, []float64{1}); err == nil {
		t.Fatal("reversed bounds accepted")
	}
	if _, _, _, err := tree.Nearest([]float64{math.Inf(1)}); err == nil {
		t.Fatal("infinite query accepted")
	}
}

func inBounds(point, minimum, maximum []float64) bool {
	for axis, coordinate := range point {
		if coordinate < minimum[axis] || coordinate > maximum[axis] {
			return false
		}
	}
	return true
}

func kdHeight[T any](node *kdNode[T]) int {
	if node == nil {
		return 0
	}
	left, right := kdHeight(node.left), kdHeight(node.right)
	if right > left {
		left = right
	}
	return left + 1
}
