//go:build amd64

package hashmap

// swissControlMasks returns matching fingerprint lanes in bits 0..15 and
// empty-control lanes in bits 16..31.
func swissControlMasks(control *[swissGroupWidth]uint8, fingerprint uint8) uint32
