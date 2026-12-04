package bitmap

import (
	"math/rand"
	"strconv"
	"testing"
)

func TestRankSelectBitVectorAgainstBooleanModel(t *testing.T) {
	rng := rand.New(rand.NewSource(20261204))
	for _, length := range []int{0, 1, 63, 64, 65, 511, 512, 513, 4095, 4096, 4097, 9001} {
		t.Run(strconv.Itoa(length), func(t *testing.T) {
			values := make([]bool, length)
			for index := range values {
				values[index] = rng.Intn(5) < 2
			}
			vector := NewRankSelectBitVector(values)
			wantOnes := 0
			onePositions := make([]int, 0)
			zeroPositions := make([]int, 0)
			for index, want := range values {
				got, ok := vector.Access(index)
				if !ok || got != want {
					t.Fatalf("Access(%d) = %v, %v; want %v, true", index, got, ok, want)
				}
				if want {
					wantOnes++
					onePositions = append(onePositions, index)
				} else {
					zeroPositions = append(zeroPositions, index)
				}
			}
			if vector.Len() != length || vector.Ones() != wantOnes {
				t.Fatalf("Len/Ones = %d/%d, want %d/%d", vector.Len(), vector.Ones(), length, wantOnes)
			}
			count := 0
			for end := 0; end <= length; end++ {
				gotOnes, okOnes := vector.Rank1(end)
				gotZeros, okZeros := vector.Rank0(end)
				if !okOnes || !okZeros || gotOnes != count || gotZeros != end-count {
					t.Fatalf("rank at %d = %d/%d (%v/%v), want %d/%d", end, gotOnes, gotZeros, okOnes, okZeros, count, end-count)
				}
				if end < length && values[end] {
					count++
				}
			}
			for rank, want := range onePositions {
				got, ok := vector.Select1(rank)
				if !ok || got != want {
					t.Fatalf("Select1(%d) = %d, %v; want %d", rank, got, ok, want)
				}
			}
			for rank, want := range zeroPositions {
				got, ok := vector.Select0(rank)
				if !ok || got != want {
					t.Fatalf("Select0(%d) = %d, %v; want %d", rank, got, ok, want)
				}
			}
			if _, ok := vector.Access(length); ok {
				t.Fatal("Access accepted index Len")
			}
			if _, ok := vector.Rank1(length + 1); ok {
				t.Fatal("Rank1 accepted an end past Len")
			}
			if _, ok := vector.Select1(len(onePositions)); ok {
				t.Fatal("Select1 accepted rank Ones")
			}
			if _, ok := vector.Select0(len(zeroPositions)); ok {
				t.Fatal("Select0 accepted rank of all zero bits")
			}
		})
	}
}

func TestRankSelectBitVectorAllZeroAndAllOne(t *testing.T) {
	for _, value := range []bool{false, true} {
		values := make([]bool, 8193)
		for index := range values {
			values[index] = value
		}
		vector := NewRankSelectBitVector(values)
		for index := range values {
			got, ok := vector.Access(index)
			if !ok || got != value {
				t.Fatalf("Access(%d) = %v, %v; want %v", index, got, ok, value)
			}
		}
		if value && vector.Ones() != len(values) || !value && vector.Ones() != 0 {
			t.Fatalf("Ones = %d for all-%v input", vector.Ones(), value)
		}
	}
}
