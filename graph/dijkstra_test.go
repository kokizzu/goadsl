package graph

import (
	"math"
	"reflect"
	"testing"
)

func TestDijkstraAndPath(t *testing.T) {
	graph := [][]Edge{
		{{To: 1, Weight: 2}, {To: 3, Weight: 6}},
		{{To: 0, Weight: 2}, {To: 2, Weight: 3}, {To: 3, Weight: 8}, {To: 4, Weight: 5}},
		{{To: 1, Weight: 3}, {To: 4, Weight: 7}},
		{{To: 0, Weight: 6}, {To: 1, Weight: 8}, {To: 4, Weight: 9}},
		{{To: 1, Weight: 5}, {To: 2, Weight: 7}, {To: 3, Weight: 9}},
		{},
	}
	distance, previous, err := Dijkstra(graph, 0)
	if err != nil {
		t.Fatal(err)
	}
	wantDistance := []int64{0, 2, 5, 6, 7, math.MaxInt64}
	if !reflect.DeepEqual(distance, wantDistance) {
		t.Fatalf("distances = %v, want %v", distance, wantDistance)
	}
	path, ok := Path(distance, previous, 0, 4)
	if !ok || !reflect.DeepEqual(path, []int{0, 1, 4}) {
		t.Fatalf("path = %v, %v", path, ok)
	}
	if _, ok := Path(distance, previous, 0, 5); ok {
		t.Fatal("constructed a route to an unreachable vertex")
	}
}

func TestDijkstraRejectsMalformedGraph(t *testing.T) {
	if _, _, err := Dijkstra([][]Edge{{}}, 1); err != ErrInvalidSource {
		t.Fatalf("invalid source error = %v", err)
	}
	if _, _, err := Dijkstra([][]Edge{{{To: 1}}}, 0); err != ErrInvalidEdge {
		t.Fatalf("invalid endpoint error = %v", err)
	}
	if _, _, err := Dijkstra([][]Edge{{{To: 0, Weight: -1}}}, 0); err != ErrNegativeWeight {
		t.Fatalf("negative weight error = %v", err)
	}
}
