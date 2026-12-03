package optimization

import (
	"errors"
	"math"
	"math/rand"
	"testing"
)

func TestMinLiChaoTreeQueries(t *testing.T) {
	coordinates := []int64{-10, -3, 0, 2, 11}
	tree, err := NewMinLiChaoTree(coordinates)
	if err != nil {
		t.Fatal(err)
	}
	coordinates[0] = 100 // The tree owns its coordinate copy.
	if value, ok := tree.Query(-10); ok || value != 0 {
		t.Fatalf("query before insertion = %d, %v; want 0, false", value, ok)
	}
	lines := []LiChaoLine{{Slope: 1}, {Slope: -1}, {Slope: 2, Intercept: -10}, {Slope: 0, Intercept: -4}}
	for _, line := range lines {
		if err := tree.AddLine(line); err != nil {
			t.Fatalf("AddLine(%+v): %v", line, err)
		}
	}
	for _, x := range []int64{-10, -3, 0, 2, 11} {
		want := int64(math.MaxInt64)
		for _, line := range lines {
			if value := line.Slope*x + line.Intercept; value < want {
				want = value
			}
		}
		if got, ok := tree.Query(x); !ok || got != want {
			t.Fatalf("Query(%d) = %d, %v; want %d, true", x, got, ok, want)
		}
	}
	if _, ok := tree.Query(1); ok {
		t.Fatal("query accepted a coordinate outside the configured set")
	}
}

func TestMinLiChaoTreeAgainstBruteForce(t *testing.T) {
	rng := rand.New(rand.NewSource(19870322))
	for trial := 0; trial < 100; trial++ {
		coordinates := make([]int64, 0, 65)
		for x := int64(-96); x <= 96; x += int64(1 + rng.Intn(4)) {
			coordinates = append(coordinates, x)
		}
		tree, err := NewMinLiChaoTree(coordinates)
		if err != nil {
			t.Fatal(err)
		}
		lines := make([]LiChaoLine, 0, 80)
		for insertion := 0; insertion < 80; insertion++ {
			line := LiChaoLine{Slope: int64(rng.Intn(4001) - 2000), Intercept: int64(rng.Intn(20001) - 10000)}
			if err := tree.AddLine(line); err != nil {
				t.Fatalf("trial %d insertion %d: %v", trial, insertion, err)
			}
			lines = append(lines, line)
			for _, x := range coordinates {
				want := lines[0].Slope*x + lines[0].Intercept
				for _, candidate := range lines[1:] {
					if value := candidate.Slope*x + candidate.Intercept; value < want {
						want = value
					}
				}
				if got, ok := tree.Query(x); !ok || got != want {
					t.Fatalf("trial %d after line %d Query(%d) = %d, %v; want %d, true", trial, insertion, x, got, ok, want)
				}
			}
		}
	}
}

func TestMinLiChaoTreeValidationAndOverflow(t *testing.T) {
	for _, coordinates := range [][]int64{{2, 1}, {1, 1}} {
		if tree, err := NewMinLiChaoTree(coordinates); !errors.Is(err, ErrInvalidLiChaoCoordinates) || tree != nil {
			t.Fatalf("NewMinLiChaoTree(%v) = %v, %v", coordinates, tree, err)
		}
	}
	if tree, err := NewMinLiChaoTree(nil); err != nil {
		t.Fatal(err)
	} else {
		if err := tree.AddLine(LiChaoLine{}); !errors.Is(err, ErrEmptyLiChaoDomain) {
			t.Fatalf("AddLine on empty domain = %v", err)
		}
		if _, ok := tree.Query(0); ok {
			t.Fatal("query succeeded on empty domain")
		}
	}
	tree, err := NewMinLiChaoTree([]int64{0, 1, 2})
	if err != nil {
		t.Fatal(err)
	}
	if err := tree.AddLine(LiChaoLine{Intercept: 7}); err != nil {
		t.Fatal(err)
	}
	if err := tree.AddLine(LiChaoLine{Slope: math.MaxInt64}); !errors.Is(err, ErrLiChaoEvaluationOverflow) {
		t.Fatalf("overflowing line returned %v", err)
	}
	if err := tree.AddLine(LiChaoLine{Slope: 1, Intercept: math.MaxInt64}); !errors.Is(err, ErrLiChaoEvaluationOverflow) {
		t.Fatalf("overflowing line value returned %v", err)
	}
	if got, ok := tree.Query(2); !ok || got != 7 {
		t.Fatalf("query after rejected line = %d, %v; want 7, true", got, ok)
	}
	minimum, err := NewMinLiChaoTree([]int64{0})
	if err != nil {
		t.Fatal(err)
	}
	if err := minimum.AddLine(LiChaoLine{Intercept: math.MinInt64}); err != nil {
		t.Fatalf("minimum int64 line: %v", err)
	}
	if got, ok := minimum.Query(0); !ok || got != math.MinInt64 {
		t.Fatalf("minimum int64 query = %d, %v", got, ok)
	}
}
