package graph

import (
	"math"
	"math/rand"
	"sort"
	"testing"
)

func TestYenKShortestPathsFixtures(t *testing.T) {
	adjacency := [][]Edge{
		{{To: 1, Weight: 1}, {To: 2, Weight: 1}, {To: 3, Weight: 3}, {To: 1, Weight: 8}, {To: 0, Weight: 0}},
		{{To: 2, Weight: 0}, {To: 3, Weight: 1}},
		{{To: 1, Weight: 0}, {To: 3, Weight: 1}},
		{{To: 3, Weight: 0}},
	}
	got, err := KShortestLooplessPaths(adjacency, 0, 3, 10)
	if err != nil {
		t.Fatal(err)
	}
	want := bruteForceLooplessPaths(adjacency, 0, 3)
	assertLooplessPathSetEqual(t, got, want)
	if len(got) != 5 {
		t.Fatalf("found %d paths; want the five distinct loopless vertex paths: %+v", len(got), got)
	}
	if got[0].Distance != 2 || got[1].Distance != 2 || got[2].Distance != 2 || got[3].Distance != 2 || got[4].Distance != 3 {
		t.Fatalf("path costs = %v; want [2 2 2 2 3]", looplessPathDistances(got))
	}
	if same, err := KShortestLooplessPaths(adjacency, 2, 2, 4); err != nil || len(same) != 1 || same[0].Distance != 0 || len(same[0].Vertices) != 1 || same[0].Vertices[0] != 2 {
		t.Fatalf("source == target result = %+v, %v; want one zero-cost path", same, err)
	}
	if unreachable, err := KShortestLooplessPaths(adjacency, 3, 0, 2); err != nil || len(unreachable) != 0 {
		t.Fatalf("unreachable result = %+v, %v; want no paths", unreachable, err)
	}
}

func TestYenKShortestPathsRandomAgainstEnumeration(t *testing.T) {
	rng := rand.New(rand.NewSource(20261204))
	for trial := 0; trial < 60; trial++ {
		vertexCount := 2 + rng.Intn(6)
		adjacency := make([][]Edge, vertexCount)
		for edge := 0; edge < vertexCount*2; edge++ {
			from, to := rng.Intn(vertexCount), rng.Intn(vertexCount)
			adjacency[from] = append(adjacency[from], Edge{To: to, Weight: int64(rng.Intn(9))})
		}
		source, target := rng.Intn(vertexCount), rng.Intn(vertexCount)
		want := bruteForceLooplessPaths(adjacency, source, target)
		got, err := KShortestLooplessPaths(adjacency, source, target, 12)
		if err != nil {
			t.Fatalf("trial %d: %v", trial, err)
		}
		if len(want) > 12 {
			want = want[:12]
		}
		assertLooplessKShortestMatches(t, adjacency, source, target, got, want)
	}
}

func TestYenKShortestPathsValidationAndOverflow(t *testing.T) {
	valid := [][]Edge{{{To: 1, Weight: 1}}, {}}
	if _, err := KShortestLooplessPaths(valid, 0, 1, -1); err != ErrInvalidK {
		t.Fatalf("negative k error = %v; want %v", err, ErrInvalidK)
	}
	if _, err := KShortestLooplessPaths(valid, -1, 1, 1); err != ErrInvalidSource {
		t.Fatalf("invalid source error = %v; want %v", err, ErrInvalidSource)
	}
	if _, err := KShortestLooplessPaths(valid, 0, 2, 1); err != ErrInvalidTarget {
		t.Fatalf("invalid target error = %v; want %v", err, ErrInvalidTarget)
	}
	if _, err := KShortestLooplessPaths([][]Edge{{{To: 2, Weight: 1}}}, 0, 0, 1); err != ErrInvalidEdge {
		t.Fatalf("invalid edge error = %v; want %v", err, ErrInvalidEdge)
	}
	if _, err := KShortestLooplessPaths([][]Edge{{{To: 0, Weight: -1}}}, 0, 0, 1); err != ErrNegativeWeight {
		t.Fatalf("negative edge error = %v; want %v", err, ErrNegativeWeight)
	}
	overflow := [][]Edge{{{To: 1, Weight: math.MaxInt64}}, {}}
	paths, err := KShortestLooplessPaths(overflow, 0, 1, 1)
	if err != nil || len(paths) != 0 {
		t.Fatalf("overflowing path = %+v, %v; want no representable path", paths, err)
	}
	if paths, err := KShortestLooplessPaths(valid, 0, 1, 0); err != nil || len(paths) != 0 {
		t.Fatalf("zero requested paths = %+v, %v; want empty result", paths, err)
	}
	exactLimit := [][]Edge{
		{{To: 1, Weight: math.MaxInt64 - 1}},
		{{To: 3, Weight: 0}, {To: 2, Weight: 1}},
		{{To: 3, Weight: 0}},
		{},
	}
	paths, err = KShortestLooplessPaths(exactLimit, 0, 3, 2)
	if err != nil || len(paths) != 1 || paths[0].Distance != math.MaxInt64-1 {
		t.Fatalf("exact-sentinel alternative = %+v, %v; want only the representable route", paths, err)
	}
}

func bruteForceLooplessPaths(adjacency [][]Edge, source, target int) []LooplessPath {
	minimum := make([]map[int]int64, len(adjacency))
	for from, edges := range adjacency {
		minimum[from] = make(map[int]int64)
		for _, edge := range edges {
			if weight, exists := minimum[from][edge.To]; !exists || edge.Weight < weight {
				minimum[from][edge.To] = edge.Weight
			}
		}
	}
	visited := make([]bool, len(adjacency))
	visited[source] = true
	path := []int{source}
	result := make([]LooplessPath, 0)
	var visit func(int, int64)
	visit = func(vertex int, distance int64) {
		if vertex == target {
			result = append(result, LooplessPath{Vertices: append([]int(nil), path...), Distance: distance})
			return
		}
		for to, weight := range minimum[vertex] {
			if visited[to] || distance > math.MaxInt64-weight {
				continue
			}
			visited[to] = true
			path = append(path, to)
			visit(to, distance+weight)
			path = path[:len(path)-1]
			visited[to] = false
		}
	}
	visit(source, 0)
	sort.Slice(result, func(i, j int) bool { return looplessPathLess(result[i], result[j]) })
	return result
}

func assertLooplessPathSetEqual(t *testing.T, got, want []LooplessPath) {
	t.Helper()
	if len(got) != len(want) {
		t.Fatalf("got %d paths, want %d\ngot:  %+v\nwant: %+v", len(got), len(want), got, want)
	}
	for index := 1; index < len(got); index++ {
		if got[index].Distance < got[index-1].Distance {
			t.Fatalf("path costs are not nondecreasing: %+v", got)
		}
	}
	matched := make([]bool, len(want))
	for _, actual := range got {
		found := false
		for index, expected := range want {
			if !matched[index] && actual.Distance == expected.Distance && equalVertices(actual.Vertices, expected.Vertices) {
				matched[index], found = true, true
				break
			}
		}
		if !found {
			t.Fatalf("unexpected or duplicate path %+v in %+v; expected %+v", actual, got, want)
		}
	}
}

func assertLooplessKShortestMatches(t *testing.T, adjacency [][]Edge, source, target int, got, want []LooplessPath) {
	t.Helper()
	if len(got) != len(want) {
		t.Fatalf("got %d paths, want %d\ngot:  %+v\nwant: %+v", len(got), len(want), got, want)
	}
	seen := make(map[string]struct{}, len(got))
	for index, actual := range got {
		if index > 0 && actual.Distance < got[index-1].Distance {
			t.Fatalf("path costs are not nondecreasing: %+v", got)
		}
		if actual.Distance != want[index].Distance {
			t.Fatalf("path %d cost = %d; kth enumerated cost is %d (all paths: %+v)", index, actual.Distance, want[index].Distance, got)
		}
		if len(actual.Vertices) == 0 || actual.Vertices[0] != source || actual.Vertices[len(actual.Vertices)-1] != target {
			t.Fatalf("path %d endpoints are wrong: %+v", index, actual)
		}
		key := looplessPathKey(actual.Vertices)
		if _, exists := seen[key]; exists {
			t.Fatalf("duplicate vertex path %+v", actual.Vertices)
		}
		seen[key] = struct{}{}
		visited := make(map[int]bool, len(actual.Vertices))
		var distance int64
		for position, vertex := range actual.Vertices {
			if visited[vertex] {
				t.Fatalf("path %d repeats vertex %d: %+v", index, vertex, actual.Vertices)
			}
			visited[vertex] = true
			if position == 0 {
				continue
			}
			weight, exists := minimumArcWeight(adjacency[actual.Vertices[position-1]], vertex)
			if !exists {
				t.Fatalf("path %d uses missing arc %d -> %d: %+v", index, actual.Vertices[position-1], vertex, actual.Vertices)
			}
			distance += weight
		}
		if distance != actual.Distance {
			t.Fatalf("path %d distance = %d, but its arc weights sum to %d", index, actual.Distance, distance)
		}
	}
}

func minimumArcWeight(edges []Edge, target int) (int64, bool) {
	var minimum int64
	found := false
	for _, edge := range edges {
		if edge.To == target && (!found || edge.Weight < minimum) {
			minimum, found = edge.Weight, true
		}
	}
	return minimum, found
}

func equalVertices(left, right []int) bool {
	if len(left) != len(right) {
		return false
	}
	for index := range left {
		if left[index] != right[index] {
			return false
		}
	}
	return true
}

func looplessPathDistances(paths []LooplessPath) []int64 {
	distances := make([]int64, len(paths))
	for index := range paths {
		distances[index] = paths[index].Distance
	}
	return distances
}
