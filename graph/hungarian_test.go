package graph

import (
	"errors"
	"math"
	"math/rand"
	"testing"
)

func TestHungarianMinCostRectangularAndNegativeCosts(t *testing.T) {
	costs := [][]int64{
		{4, 1, 3, 9},
		{2, 0, 5, 9},
		{3, 2, 2, 9},
	}
	assignment, total, err := HungarianMinCost(costs)
	if err != nil {
		t.Fatal(err)
	}
	if !equalAssignment(assignment, []int{1, 0, 2}) || total != 5 {
		t.Fatalf("assignment = %v, total %d; want [1 0 2], 5", assignment, total)
	}

	negative := [][]int64{{-5, -2}, {0, -1}}
	assignment, total, err = HungarianMinCost(negative)
	if err != nil || !equalAssignment(assignment, []int{0, 1}) || total != -6 {
		t.Fatalf("negative-cost assignment = %v, total %d, err %v", assignment, total, err)
	}

	moreRows := [][]int64{{100, 100}, {1, 10}, {10, 1}}
	assignment, total, err = HungarianMinCost(moreRows)
	if err != nil || !equalAssignment(assignment, []int{-1, 0, 1}) || total != 2 {
		t.Fatalf("rows > columns assignment = %v, total %d, err %v", assignment, total, err)
	}
}

func TestHungarianMinCostAgainstBruteForce(t *testing.T) {
	rng := rand.New(rand.NewSource(41329))
	for trial := 0; trial < 300; trial++ {
		rows := rng.Intn(6) + 1
		columns := rng.Intn(6) + 1
		costs := make([][]int64, rows)
		for row := range costs {
			costs[row] = make([]int64, columns)
			for column := range costs[row] {
				costs[row][column] = int64(rng.Intn(81) - 40)
			}
		}

		assignment, total, err := HungarianMinCost(costs)
		if err != nil {
			t.Fatalf("trial %d: %v", trial, err)
		}
		want := bruteHungarianMinCost(costs)
		if total != want {
			t.Fatalf("trial %d: total = %d, want %d; costs=%v assignment=%v", trial, total, want, costs, assignment)
		}
		used := make([]bool, columns)
		matched := 0
		var checkedTotal int64
		for row, column := range assignment {
			if column == -1 {
				continue
			}
			if column < 0 || column >= columns || used[column] {
				t.Fatalf("trial %d: invalid assignment %v", trial, assignment)
			}
			used[column] = true
			matched++
			checkedTotal += costs[row][column]
		}
		if matched != min(rows, columns) || checkedTotal != total {
			t.Fatalf("trial %d: assignment %v has %d pairs and total %d", trial, assignment, matched, checkedTotal)
		}
	}
}

func TestHungarianMinCostDimensionsAndOverflow(t *testing.T) {
	if assignment, total, err := HungarianMinCost([][]int64{{}, {}}); err != nil || total != 0 || !equalAssignment(assignment, []int{-1, -1}) {
		t.Fatalf("zero-column assignment = %v, total %d, err %v", assignment, total, err)
	}
	if assignment, total, err := HungarianMinCost(nil); err != nil || assignment == nil || len(assignment) != 0 || total != 0 {
		t.Fatalf("empty assignment = %v, total %d, err %v", assignment, total, err)
	}
	if assignment, total, err := HungarianMinCost([][]int64{{1, 2}, {3}}); !errors.Is(err, ErrInvalidCostMatrix) || assignment != nil || total != 0 {
		t.Fatalf("ragged matrix = %v, total %d, err %v", assignment, total, err)
	}
	for _, cost := range []int64{math.MinInt64, math.MaxInt64} {
		assignment, total, err := HungarianMinCost([][]int64{{cost}})
		if err != nil || !equalAssignment(assignment, []int{0}) || total != cost {
			t.Fatalf("single extreme cost %d = %v, total %d, err %v", cost, assignment, total, err)
		}
	}
	if assignment, total, err := HungarianMinCost([][]int64{{math.MaxInt64, math.MaxInt64}, {math.MaxInt64, math.MaxInt64}}); !errors.Is(err, ErrAssignmentOverflow) || assignment != nil || total != 0 {
		t.Fatalf("overflowing assignment = %v, total %d, err %v", assignment, total, err)
	}
}

func bruteHungarianMinCost(costs [][]int64) int64 {
	rows, columns := len(costs), len(costs[0])
	best := int64(math.MaxInt64)
	if rows <= columns {
		used := make([]bool, columns)
		var search func(int, int64)
		search = func(row int, total int64) {
			if row == rows {
				if total < best {
					best = total
				}
				return
			}
			for column := 0; column < columns; column++ {
				if used[column] {
					continue
				}
				used[column] = true
				search(row+1, total+costs[row][column])
				used[column] = false
			}
		}
		search(0, 0)
		return best
	}
	used := make([]bool, rows)
	var search func(int, int64)
	search = func(column int, total int64) {
		if column == columns {
			if total < best {
				best = total
			}
			return
		}
		for row := 0; row < rows; row++ {
			if used[row] {
				continue
			}
			used[row] = true
			search(column+1, total+costs[row][column])
			used[row] = false
		}
	}
	search(0, 0)
	return best
}

func equalAssignment(a, b []int) bool {
	if len(a) != len(b) {
		return false
	}
	for index := range a {
		if a[index] != b[index] {
			return false
		}
	}
	return true
}
