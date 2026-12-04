package optimization

import "errors"

var (
	// ErrSMAWKInvalidDimensions is returned when either matrix dimension is negative.
	ErrSMAWKInvalidDimensions = errors.New("optimization: SMAWK dimensions must be nonnegative")
	// ErrSMAWKNilFunction is returned when the value or comparison function is nil.
	ErrSMAWKNilFunction = errors.New("optimization: SMAWK value and comparison functions must not be nil")
)

// SMAWKRowMinima returns the zero-based column of the leftmost minimum in each
// row of a totally monotone matrix. value evaluates one matrix entry, so the
// matrix can be implicit rather than stored. The matrix's leftmost row minima
// must be nondecreasing in every submatrix, and less must define a strict weak
// ordering. Ties are resolved toward the smallest column index.
//
// The algorithm uses O(rowCount+columnCount) value evaluations and auxiliary
// space. If there are no columns, each result is -1; zero rows return an empty
// result. Negative dimensions or nil functions return an error.
func SMAWKRowMinima[T any, C any](
	rowCount, columnCount int,
	context C,
	value func(context C, row, column int) T,
	less func(first, second T) bool,
) ([]int, error) {
	if rowCount < 0 || columnCount < 0 {
		return nil, ErrSMAWKInvalidDimensions
	}
	if value == nil || less == nil {
		return nil, ErrSMAWKNilFunction
	}
	minima := make([]int, rowCount)
	if columnCount == 0 {
		for row := range minima {
			minima[row] = -1
		}
		return minima, nil
	}
	if rowCount == 0 {
		return minima, nil
	}

	rows := make([]int, rowCount)
	columns := make([]int, columnCount)
	for row := range rows {
		rows[row] = row
	}
	for column := range columns {
		columns[column] = column
	}

	var search func(rows, columns []int)
	search = func(rows, columns []int) {
		if len(rows) == 0 {
			return
		}

		reduced := make([]int, 0, min(len(rows), len(columns)))
		for _, column := range columns {
			for len(reduced) > 0 {
				row := rows[len(reduced)-1]
				previous := reduced[len(reduced)-1]
				if !less(value(context, row, column), value(context, row, previous)) {
					break
				}
				reduced = reduced[:len(reduced)-1]
			}
			if len(reduced) < len(rows) {
				reduced = append(reduced, column)
			}
		}

		oddRows := make([]int, 0, len(rows)/2)
		for index := 1; index < len(rows); index += 2 {
			oddRows = append(oddRows, rows[index])
		}
		search(oddRows, reduced)

		left, right := 0, 0
		for index := 0; index < len(rows); index += 2 {
			if index > 0 {
				previousMinimum := minima[rows[index-1]]
				for left < len(reduced) && reduced[left] != previousMinimum {
					left++
				}
			}
			if index+1 < len(rows) {
				if right < left {
					right = left
				}
				nextMinimum := minima[rows[index+1]]
				for right < len(reduced) && reduced[right] != nextMinimum {
					right++
				}
			} else {
				right = len(reduced) - 1
			}

			best := left
			for candidate := left + 1; candidate <= right; candidate++ {
				if less(value(context, rows[index], reduced[candidate]), value(context, rows[index], reduced[best])) {
					best = candidate
				}
			}
			minima[rows[index]] = reduced[best]
		}
	}

	search(rows, columns)
	return minima, nil
}
