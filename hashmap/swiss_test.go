package hashmap

import (
	"math/rand"
	"testing"
)

func TestSwissMapRandomizedAgainstMap(t *testing.T) {
	table := NewSwissMap[int, int](hashInt, func(a, b int) bool { return a == b })
	want := make(map[int]int)
	rng := rand.New(rand.NewSource(9901))
	for step := 0; step < 2400; step++ {
		key := rng.Intn(500) - 250
		if rng.Intn(3) == 0 {
			_, existed := want[key]
			if got := table.Delete(key); got != existed {
				t.Fatalf("Delete(%d) = %v, existed %v", key, got, existed)
			}
			delete(want, key)
		} else {
			_, existed := want[key]
			value := step*19 - key
			if got := table.Set(key, value); got != existed {
				t.Fatalf("Set(%d) replaced = %v, existed %v", key, got, existed)
			}
			want[key] = value
		}
		if table.Len() != len(want) {
			t.Fatalf("len = %d, want %d", table.Len(), len(want))
		}
		for key, value := range want {
			if got, ok := table.Get(key); !ok || got != value {
				t.Fatalf("Get(%d) = %d, %v; want %d, true", key, got, ok, value)
			}
		}
		checkSwissMap(t, table)
	}
}

func TestSwissMapGroupWraparoundCollisionsAndTombstoneReuse(t *testing.T) {
	table := NewSwissMap[int, int](func(int) uint64 { return ^uint64(0) }, func(a, b int) bool { return a == b })
	for key := 0; key < 80; key++ {
		if table.Set(key, key*7) {
			t.Fatalf("Set(%d) unexpectedly replaced an entry", key)
		}
	}
	if table.Capacity() < 128 {
		t.Fatalf("capacity = %d, want at least 128", table.Capacity())
	}
	for key := 0; key < 80; key += 2 {
		if !table.Delete(key) {
			t.Fatalf("Delete(%d) failed", key)
		}
	}
	for key := 100; key < 140; key++ {
		if table.Set(key, key*7) {
			t.Fatalf("Set(%d) unexpectedly replaced an entry", key)
		}
	}
	for key := 1; key < 80; key += 2 {
		if got, ok := table.Get(key); !ok || got != key*7 {
			t.Fatalf("Get(%d) = %d, %v", key, got, ok)
		}
	}
	checkSwissMap(t, table)
}

func TestSwissControlMasksMatchScalarReference(t *testing.T) {
	rng := rand.New(rand.NewSource(5100))
	for trial := 0; trial < 2000; trial++ {
		var control [swissGroupWidth]uint8
		fingerprint := uint8(rng.Intn(128))
		for lane := range control {
			switch rng.Intn(5) {
			case 0:
				control[lane] = swissControlEmpty
			case 1:
				control[lane] = swissControlDeleted
			case 2:
				control[lane] = fingerprint
			default:
				control[lane] = uint8(rng.Intn(128))
			}
		}
		got := swissControlMasks(&control, fingerprint)
		var matches, empty uint16
		for lane, value := range control {
			if value == fingerprint {
				matches |= 1 << lane
			}
			if value == swissControlEmpty {
				empty |= 1 << lane
			}
		}
		want := uint32(matches) | uint32(empty)<<16
		if got != want {
			t.Fatalf("trial %d masks = %#08x, want %#08x", trial, got, want)
		}
	}
}

func checkSwissMap[K, V any](t *testing.T, table *SwissMap[K, V]) {
	t.Helper()
	used, tombstones := 0, 0
	for index, entry := range table.slots {
		control := table.controls[index]
		switch {
		case control < swissControlEmpty:
			used++
			if control != swissFingerprint(entry.hash) {
				t.Fatalf("slot %d fingerprint = %d, want %d", index, control, swissFingerprint(entry.hash))
			}
			if _, found := table.find(entry.key, entry.hash); !found {
				t.Fatalf("stored key in slot %d is not searchable", index)
			}
		case control == swissControlDeleted:
			tombstones++
		case control != swissControlEmpty:
			t.Fatalf("slot %d has invalid control byte %d", index, control)
		}
	}
	if used != table.size || tombstones != table.tombstones {
		t.Fatalf("occupied/tombstone counts = %d/%d, recorded %d/%d", used, tombstones, table.size, table.tombstones)
	}
}
