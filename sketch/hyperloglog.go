package sketch

import (
	"errors"
	"math"
	"math/bits"
)

const (
	minimumHyperLogLogPrecision = 4
	maximumHyperLogLogPrecision = 18
)

var (
	errInvalidHyperLogLogConfig = errors.New("HyperLogLog precision and hash function must be valid")
	errIncompatibleHyperLogLog  = errors.New("HyperLogLog sketches must have the same precision and hash mapping")
)

// HyperLogLog estimates distinct values with one byte per register. Add and
// Estimate use the caller's stable, uniformly distributed 64-bit hash.
type HyperLogLog[T any] struct {
	registers []uint8
	precision uint8
	hash      func(T) uint64
}

// NewHyperLogLog creates a sketch with 2^precision registers. The accepted
// precision range is 4 through 18, balancing useful accuracy with bounded
// register memory.
func NewHyperLogLog[T any](precision uint8, hash func(T) uint64) (*HyperLogLog[T], error) {
	if precision < minimumHyperLogLogPrecision || precision > maximumHyperLogLogPrecision || hash == nil {
		return nil, errInvalidHyperLogLogConfig
	}
	return &HyperLogLog[T]{
		registers: make([]uint8, 1<<precision),
		precision: precision,
		hash:      hash,
	}, nil
}

// Add records value, returning false for an uninitialized or zero-value sketch.
func (sketch *HyperLogLog[T]) Add(value T) bool {
	if sketch == nil || len(sketch.registers) == 0 || sketch.hash == nil {
		return false
	}
	hash := sketch.hash(value)
	index := hash >> (64 - sketch.precision)
	suffix := hash << sketch.precision
	rank := uint8(64 - sketch.precision + 1)
	if suffix != 0 {
		rank = uint8(bits.LeadingZeros64(suffix) + 1)
	}
	if rank > sketch.registers[index] {
		sketch.registers[index] = rank
	}
	return true
}

// Estimate returns the estimated distinct count. It uses the standard HLL
// harmonic-mean estimator, linear counting for small ranges, and the 64-bit
// large-range correction when the estimate approaches the hash space limit.
func (sketch *HyperLogLog[T]) Estimate() float64 {
	if sketch == nil || len(sketch.registers) == 0 {
		return 0
	}
	m := float64(len(sketch.registers))
	sum := 0.0
	zeroRegisters := 0
	for _, register := range sketch.registers {
		sum += math.Exp2(-float64(register))
		if register == 0 {
			zeroRegisters++
		}
	}
	alpha := 0.7213 / (1 + 1.079/m)
	if len(sketch.registers) == 16 {
		alpha = 0.673
	} else if len(sketch.registers) == 32 {
		alpha = 0.697
	} else if len(sketch.registers) == 64 {
		alpha = 0.709
	}
	estimate := alpha * m * m / sum
	if estimate <= 2.5*m && zeroRegisters > 0 {
		estimate = m * math.Log(m/float64(zeroRegisters))
	}
	twoTo64 := math.Exp2(64)
	if estimate >= twoTo64 {
		return twoTo64
	}
	if estimate > twoTo64/30 {
		estimate = -twoTo64 * math.Log(1-estimate/twoTo64)
	}
	return estimate
}

// Merge combines another sketch for the same hash mapping and precision.
func (sketch *HyperLogLog[T]) Merge(other *HyperLogLog[T]) error {
	if sketch == nil || other == nil || len(sketch.registers) == 0 || len(other.registers) == 0 || sketch.precision != other.precision {
		return errIncompatibleHyperLogLog
	}
	for index, register := range other.registers {
		if register > sketch.registers[index] {
			sketch.registers[index] = register
		}
	}
	return nil
}

// Clear resets the registers and keeps the precision and hash function.
func (sketch *HyperLogLog[T]) Clear() {
	if sketch != nil {
		clear(sketch.registers)
	}
}

// Precision returns the number of high hash bits used to select a register.
func (sketch *HyperLogLog[T]) Precision() uint8 { return sketch.precision }

// RegisterCount returns the number of one-byte registers.
func (sketch *HyperLogLog[T]) RegisterCount() int { return len(sketch.registers) }

// StorageBytes returns register storage, excluding slice metadata.
func (sketch *HyperLogLog[T]) StorageBytes() int { return len(sketch.registers) }

// StandardError returns the usual relative standard error estimate 1.04/√m.
func (sketch *HyperLogLog[T]) StandardError() float64 {
	if len(sketch.registers) == 0 {
		return 0
	}
	return 1.04 / math.Sqrt(float64(len(sketch.registers)))
}
