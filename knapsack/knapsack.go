// Package knapsack contains capacity-constrained dynamic-programming solvers.
package knapsack

import "errors"

var (
	ErrNegativeCapacity = errors.New("knapsack: capacity must be nonnegative")
	ErrInvalidWeight    = errors.New("knapsack: item weight is invalid for this variant")
	ErrCapacityTooLarge = errors.New("knapsack: DP table size overflows int")
	ErrValueOverflow    = errors.New("knapsack: maximum value overflows int64")
)

// Item has an integral weight and value. Zero weights are allowed only by the
// 0/1 variant, where each item can still be selected at most once.
type Item struct {
	Weight int
	Value  int64
}

// Knapsack01 selects each item at most once and returns its maximum value and
// selected input indexes in original order. The dynamic program is O(n*C).
func Knapsack01(items []Item, capacity int) (int64, []int, error) {
	if capacity < 0 {
		return 0, nil, ErrNegativeCapacity
	}
	for _, item := range items {
		if item.Weight < 0 {
			return 0, nil, ErrInvalidWeight
		}
	}
	width := capacity + 1
	maxInt := int(^uint(0) >> 1)
	if width <= 0 || len(items)+1 > maxInt/width {
		return 0, nil, ErrCapacityTooLarge
	}
	dp := make([]int64, (len(items)+1)*width)
	for i, item := range items {
		previousRow, currentRow := i*width, (i+1)*width
		for c := 0; c <= capacity; c++ {
			best := dp[previousRow+c]
			if item.Weight <= c && item.Value > 0 {
				base := dp[previousRow+c-item.Weight]
				if base > int64(^uint64(0)>>1)-item.Value {
					return 0, nil, ErrValueOverflow
				}
				candidate := base + item.Value
				if candidate > best {
					best = candidate
				}
			}
			dp[currentRow+c] = best
		}
	}
	selected := make([]int, 0)
	remaining := capacity
	for i := len(items); i > 0; i-- {
		if dp[i*width+remaining] == dp[(i-1)*width+remaining] {
			continue
		}
		index := i - 1
		selected = append(selected, index)
		remaining -= items[index].Weight
	}
	for i, j := 0, len(selected)-1; i < j; i, j = i+1, j-1 {
		selected[i], selected[j] = selected[j], selected[i]
	}
	return dp[len(items)*width+capacity], selected, nil
}

// KnapsackUnbounded allows any item to be selected repeatedly. It returns the
// maximum value and a count per input item. Every weight must be positive.
func KnapsackUnbounded(items []Item, capacity int) (int64, []int, error) {
	if capacity < 0 {
		return 0, nil, ErrNegativeCapacity
	}
	for _, item := range items {
		if item.Weight <= 0 {
			return 0, nil, ErrInvalidWeight
		}
	}
	best := make([]int64, capacity+1)
	choice := make([]int, capacity+1)
	for i := range choice {
		choice[i] = -1
	}
	for c := 1; c <= capacity; c++ {
		for i, item := range items {
			if item.Weight > c || item.Value <= 0 {
				continue
			}
			base := best[c-item.Weight]
			if base > int64(^uint64(0)>>1)-item.Value {
				return 0, nil, ErrValueOverflow
			}
			candidate := base + item.Value
			if candidate > best[c] {
				best[c] = candidate
				choice[c] = i
			}
		}
	}
	counts := make([]int, len(items))
	for remaining := capacity; remaining > 0 && choice[remaining] >= 0; {
		index := choice[remaining]
		counts[index]++
		remaining -= items[index].Weight
	}
	return best[capacity], counts, nil
}
