package algorithms

// BerlekampMassey998244353 finds the shortest linear recurrence matching the
// supplied sequence over the field modulo 998244353. The returned coefficients
// use a[n] = c[0]*a[n-1] + ... + c[k-1]*a[n-k]. An empty result represents the
// all-zero sequence (or an empty input). The algorithm takes O(n²) field
// operations for n observed terms.
func BerlekampMassey998244353(sequence []uint32) []uint32 {
	connection := []uint32{1}
	previous := []uint32{1}
	length := 0
	shift := 1
	previousDiscrepancy := uint32(1)

	for position, term := range sequence {
		discrepancy := term % NTT998244353Mod
		for degree := 1; degree <= length; degree++ {
			product := ntt998244353Multiply(connection[degree], sequence[position-degree]%NTT998244353Mod)
			discrepancy = uint32((uint64(discrepancy) + uint64(product)) % uint64(NTT998244353Mod))
		}
		if discrepancy == 0 {
			shift++
			continue
		}

		oldConnection := append([]uint32(nil), connection...)
		factor := ntt998244353Multiply(discrepancy, ntt998244353Power(previousDiscrepancy, NTT998244353Mod-2))
		requiredLength := len(previous) + shift
		for len(connection) < requiredLength {
			connection = append(connection, 0)
		}
		for degree, coefficient := range previous {
			index := degree + shift
			subtract := ntt998244353Multiply(factor, coefficient)
			connection[index] = (connection[index] + NTT998244353Mod - subtract) % NTT998244353Mod
		}

		if 2*length <= position {
			length = position + 1 - length
			previous = oldConnection
			previousDiscrepancy = discrepancy
			shift = 1
		} else {
			shift++
		}
	}

	recurrence := make([]uint32, length)
	for degree := range recurrence {
		recurrence[degree] = (NTT998244353Mod - connection[degree+1]) % NTT998244353Mod
	}
	return recurrence
}
