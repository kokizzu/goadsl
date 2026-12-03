package graph

import "errors"

// ErrInvalidCostMatrix is returned when assignment costs do not form a
// rectangular matrix.
var ErrInvalidCostMatrix = errors.New("graph: assignment costs must be rectangular")

// ErrAssignmentOverflow is returned when a checked potential, reduced cost, or
// total assignment cost does not fit in int64.
var ErrAssignmentOverflow = errors.New("graph: assignment arithmetic overflows int64")

// HungarianMinCost finds a minimum-cost maximum-cardinality assignment for a
// rectangular cost matrix. Each pair contains one row and one column, and no
// row or column appears more than once. Every entry is a permitted assignment.
// The returned slice maps each row to its assigned column, or -1 when there
// are more rows than columns. Negative costs are supported. Invalid matrices
// and arithmetic overflow return a nil assignment and zero cost. The algorithm
// runs in O(min(r,c)² max(r,c)) time and O(r+c) auxiliary space.
func HungarianMinCost(costs [][]int64) (assignment []int, total int64, err error) {
	rows := len(costs)
	assignment = make([]int, rows)
	for row := range assignment {
		assignment[row] = -1
	}
	if rows == 0 {
		return assignment, 0, nil
	}
	columns := len(costs[0])
	for _, row := range costs[1:] {
		if len(row) != columns {
			return nil, 0, ErrInvalidCostMatrix
		}
	}
	if columns == 0 {
		return assignment, 0, nil
	}

	transposed := rows > columns
	smallCount, largeCount := rows, columns
	if transposed {
		smallCount, largeCount = columns, rows
	}
	rowPotential := make([]int64, smallCount+1)
	columnPotential := make([]int64, largeCount+1)
	matchedRow := make([]int, largeCount+1)
	previousColumn := make([]int, largeCount+1)

	costAt := func(row, column int) int64 {
		if transposed {
			return costs[column][row]
		}
		return costs[row][column]
	}
	for row := 1; row <= smallCount; row++ {
		matchedRow[0] = row
		minimum := make([]int64, largeCount+1)
		hasMinimum := make([]bool, largeCount+1)
		used := make([]bool, largeCount+1)
		column := 0
		for {
			used[column] = true
			currentRow := matchedRow[column]
			hasDelta := false
			var delta int64
			nextColumn := -1
			for candidateColumn := 1; candidateColumn <= largeCount; candidateColumn++ {
				if used[candidateColumn] {
					continue
				}
				reducedCost, ok := subtractDistance(costAt(currentRow-1, candidateColumn-1), rowPotential[currentRow])
				if !ok {
					return nil, 0, ErrAssignmentOverflow
				}
				reducedCost, ok = subtractDistance(reducedCost, columnPotential[candidateColumn])
				if !ok {
					return nil, 0, ErrAssignmentOverflow
				}
				if !hasMinimum[candidateColumn] || reducedCost < minimum[candidateColumn] {
					minimum[candidateColumn] = reducedCost
					hasMinimum[candidateColumn] = true
					previousColumn[candidateColumn] = column
				}
				if !hasDelta || minimum[candidateColumn] < delta {
					delta = minimum[candidateColumn]
					nextColumn = candidateColumn
					hasDelta = true
				}
			}
			if !hasDelta {
				return nil, 0, ErrInvalidCostMatrix
			}

			finishesAugment := matchedRow[nextColumn] == 0
			for candidateColumn := 0; candidateColumn <= largeCount; candidateColumn++ {
				if used[candidateColumn] {
					matched := matchedRow[candidateColumn]
					if matched != 0 {
						updated, ok := addDistance(rowPotential[matched], delta)
						if !ok {
							return nil, 0, ErrAssignmentOverflow
						}
						rowPotential[matched] = updated
					}
					if candidateColumn != 0 {
						updated, ok := subtractDistance(columnPotential[candidateColumn], delta)
						if !ok {
							return nil, 0, ErrAssignmentOverflow
						}
						columnPotential[candidateColumn] = updated
					}
				} else if !finishesAugment && hasMinimum[candidateColumn] {
					updated, ok := subtractDistance(minimum[candidateColumn], delta)
					if !ok {
						return nil, 0, ErrAssignmentOverflow
					}
					minimum[candidateColumn] = updated
				}
			}

			column = nextColumn
			if matchedRow[column] == 0 {
				break
			}
		}
		for {
			previous := previousColumn[column]
			matchedRow[column] = matchedRow[previous]
			column = previous
			if column == 0 {
				break
			}
		}
	}

	for column := 1; column <= largeCount; column++ {
		if matchedRow[column] == 0 {
			continue
		}
		if transposed {
			assignment[column-1] = matchedRow[column] - 1
		} else {
			assignment[matchedRow[column]-1] = column - 1
		}
	}
	for row, column := range assignment {
		if column < 0 {
			continue
		}
		updated, ok := addDistance(total, costs[row][column])
		if !ok {
			return nil, 0, ErrAssignmentOverflow
		}
		total = updated
	}
	return assignment, total, nil
}
