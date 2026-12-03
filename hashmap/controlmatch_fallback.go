//go:build !amd64

package hashmap

func swissControlMasks(control *[swissGroupWidth]uint8, fingerprint uint8) uint32 {
	var matches, empty uint16
	for lane, value := range control {
		if value == fingerprint {
			matches |= 1 << lane
		}
		if value == swissControlEmpty {
			empty |= 1 << lane
		}
	}
	return uint32(matches) | uint32(empty)<<16
}
