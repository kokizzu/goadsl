import std;
import math;

const XOR_FILTER_MAX_ATTEMPTS: i64 = 128;
const XOR_FILTER_MAX_HASHES: i64 = 4294967295;

struct XorFilterPeel { hash: u64, index: i64 }

root struct XorFilter {
    length: i64 = 0,
    block_length: i64 = 0,
    fingerprint_count: i64 = 0,
    fingerprint_bits: i64 = 0,
    seed: u64 = 0,
    fingerprints: u64[>..] = [],
}

fn xor_filter_mix(value: u64) -> u64 {
    var mixed = value;
    mixed ^= mixed >> 30;
    mixed *= 0xbf58476d1ce4e5b9;
    mixed ^= mixed >> 27;
    mixed *= 0x94d049bb133111eb;
    return mixed ^ (mixed >> 31);
}

fn xor_filter_seed(attempt: i64) -> u64 {
    return xor_filter_mix((attempt as! u64) + 0x9e3779b97f4a7c15);
}

fn xor_filter_position(hash: u64, seed: u64, block_length: i64, partition: i64) -> i64 {
    var salt: u64 = 0x243f6a8885a308d3;
    if partition == 1 { salt = 0x13198a2e03707344; }
    else if partition == 2 { salt = 0xa4093822299f31d0; }
    let mixed = xor_filter_mix(hash ^ seed ^ salt);
    return partition * block_length + (mixed % (block_length as! u64)) as! i64;
}

fn xor_filter_fingerprint(hash: u64, seed: u64, bits: i64) -> u16 {
    let mask = ((1 as! u64) << bits) - 1;
    return (xor_filter_mix(hash ^ seed ^ 0x082efa98ec4e6c89) & mask) as! u16;
}

fn xor_filter_get(words: u64[:], index: i64, bits: i64) -> u16 {
    let bit_offset = index * bits;
    let word_index = bit_offset / 64;
    let shift = bit_offset % 64;
    var value = words[word_index] >> shift;
    if shift + bits > 64 { value |= words[word_index + 1] << (64 - shift); }
    let mask = ((1 as! u64) << bits) - 1;
    return (value & mask) as! u16;
}

fn xor_filter_set(words: u64[>..]&, index: i64, bits: i64, fingerprint: u16) {
    let bit_offset = index * bits;
    let word_index = bit_offset / 64;
    let shift = bit_offset % 64;
    let mask = ((1 as! u64) << bits) - 1;
    let value = fingerprint & mask;
    words[word_index] |= value << shift;
    if shift + bits > 64 { words[word_index + 1] |= value >> (64 - shift); }
}

fn xor_filter_unique_hashes<T, H: fn(T) -> u64>(keys: T[:], hashes: u64[>..]&) -> bool {
    if keys.len > XOR_FILTER_MAX_HASHES || keys.len > 4611686018427387903 { return false; }
    var capacity = 1;
    let target = keys.len * 2;
    while capacity < target {
        if capacity > 4611686018427387903 { return false; }
        capacity *= 2;
    }
    var slots: u64[>..] = [];
    var used: bool[>..] = [];
    for _ in capacity {
        slots.push(0);
        used.push(false);
    }
    for key in keys {
        let hash = H(key);
        var index = (xor_filter_mix(hash) % (capacity as! u64)) as! i64;
        var probes = 0;
        var resolved = false;
        while probes < capacity && !resolved {
            if !used[index] {
                used[index] = true;
                slots[index] = hash;
                hashes.push(hash);
                resolved = true;
            } else if slots[index] == hash {
                resolved = true;
            } else {
                index = (index + 1) & (capacity - 1);
            }
            probes += 1;
        }
        if !resolved { return false; }
    }
    return true;
}

fn xor_filter_try_build(hashes: u64[:], block_length: i64, bits: i64, seed: u64, output: u64[>..]&) -> bool {
    let table_size = block_length * 3;
    var counts: i64[>..] = [];
    var xors: u64[>..] = [];
    for _ in table_size {
        counts.push(0);
        xors.push(0);
    }
    var queue: i64[>..] = [];
    var stack: XorFilterPeel[>..] = [];
    for hash in hashes {
        for partition in 3 {
            let index = xor_filter_position(hash, seed, block_length, partition);
            counts[index] += 1;
            xors[index] ^= hash;
        }
    }
    for index in table_size { if counts[index] == 1 { queue.push(index); } }

    var next = 0;
    while next < queue.len {
        let index = queue[next];
        next += 1;
        if counts[index] != 1 { continue; }
        let hash = xors[index];
        stack.push(XorFilterPeel { hash: hash, index: index });
        for partition in 3 {
            let position = xor_filter_position(hash, seed, block_length, partition);
            counts[position] -= 1;
            xors[position] ^= hash;
            if counts[position] == 1 { queue.push(position); }
        }
    }
    if stack.len != hashes.len { return false; }

    let word_count = (table_size * bits + 63) / 64;
    var table: u64[>..] = [];
    for _ in word_count { table.push(0); }
    var reverse = stack.len;
    while reverse > 0 {
        reverse -= 1;
        let entry = stack[reverse];
        var fingerprint = xor_filter_fingerprint(entry.hash, seed, bits);
        for partition in 3 {
            let position = xor_filter_position(entry.hash, seed, block_length, partition);
            if position != entry.index { fingerprint ^= xor_filter_get(table, position, bits); }
        }
        xor_filter_set(table, entry.index, bits, fingerprint);
    }
    for hash in hashes {
        let index0 = xor_filter_position(hash, seed, block_length, 0);
        let index1 = xor_filter_position(hash, seed, block_length, 1);
        let index2 = xor_filter_position(hash, seed, block_length, 2);
        let expected = xor_filter_fingerprint(hash, seed, bits);
        if xor_filter_get(table, index0, bits) ^ xor_filter_get(table, index1, bits) ^ xor_filter_get(table, index2, bits) != expected { return false; }
    }
    output = copy(table);
    return true;
}

// Immutable filter: initialize once and use the same stable hash function for queries.
// Keys with the same 64-bit hash are represented as one key.
fn xor_filter_init<T, H: fn(T) -> u64>(filter: XorFilter&, keys: T[:], target_rate: f64) -> bool {
    if !(target_rate > 0.0 && target_rate < 1.0) { return false; }
    let requested_bits = ceil(-log(target_rate) / log(2.0));
    if requested_bits < 1.0 || requested_bits > 16.0 { return false; }
    var hashes: u64[>..] = [];
    if !xor_filter_unique_hashes(keys, hashes, H) { return false; }
    if hashes.len == 0 {
        filter.length = 0;
        filter.block_length = 0;
        filter.fingerprint_count = 0;
        filter.fingerprint_bits = requested_bits as! i64;
        filter.seed = 0;
        filter.fingerprints = [];
        return true;
    }

    let requested_table_size = ceil(1.23 * (hashes.len as! f64) + 32.0);
    if requested_table_size >= 4611686018427387904.0 { return false; }
    let block_length = ceil(requested_table_size / 3.0) as! i64;
    if block_length <= 0 || block_length > 1537228672809129301 { return false; }
    let fingerprint_count = block_length * 3;
    if fingerprint_count > 4611686018427387903 / (requested_bits as! i64) { return false; }

    for attempt in XOR_FILTER_MAX_ATTEMPTS {
        let seed = xor_filter_seed(attempt);
        var fingerprints: u64[>..] = [];
        if xor_filter_try_build(hashes, block_length, requested_bits as! i64, seed, fingerprints) {
            filter.length = hashes.len;
            filter.block_length = block_length;
            filter.fingerprint_count = fingerprint_count;
            filter.fingerprint_bits = requested_bits as! i64;
            filter.seed = seed;
            filter.fingerprints = copy(fingerprints);
            return true;
        }
    }
    return false;
}

fn xor_filter_len(filter: XorFilter&) -> i64 { return filter.length; }
fn xor_filter_table_size(filter: XorFilter&) -> i64 { return filter.fingerprint_count; }
fn xor_filter_storage_bytes(filter: XorFilter&) -> i64 { return filter.fingerprints.len * 8; }
fn xor_filter_fingerprint_bits(filter: XorFilter&) -> i64 { return filter.fingerprint_bits; }

fn xor_filter_max_false_positive(filter: XorFilter&) -> f64 {
    if filter.fingerprint_bits <= 0 { return 0.0; }
    let denominator: f64 = (1 as! u64) << filter.fingerprint_bits;
    return 1.0 / denominator;
}

// False proves absence; true may be a false positive.
fn xor_filter_may_contain<T, H: fn(T) -> u64>(filter: XorFilter&, value: T) -> bool {
    if filter.length <= 0 || filter.block_length <= 0 || filter.fingerprint_bits <= 0 { return false; }
    let hash = H(value);
    let index0 = xor_filter_position(hash, filter.seed, filter.block_length, 0);
    let index1 = xor_filter_position(hash, filter.seed, filter.block_length, 1);
    let index2 = xor_filter_position(hash, filter.seed, filter.block_length, 2);
    let fingerprint = xor_filter_fingerprint(hash, filter.seed, filter.fingerprint_bits);
    return xor_filter_get(filter.fingerprints, index0, filter.fingerprint_bits) ^ xor_filter_get(filter.fingerprints, index1, filter.fingerprint_bits) ^ xor_filter_get(filter.fingerprints, index2, filter.fingerprint_bits) == fingerprint;
}

fn xor_filter_test_hash(value: i64) -> u64 { return xor_filter_mix(value as! u64); }
fn xor_filter_constant_hash(_: i64) -> u64 { return 7; }

fn main() {
    var keys: i64[>..] = [];
    for value in 1000 { keys.push(value); }
    var filter = XorFilter {};
    assert(xor_filter_init(filter, keys, 0.01, xor_filter_test_hash));
    assert(xor_filter_len(filter) == 1000 && xor_filter_fingerprint_bits(filter) == 7);
    assert(xor_filter_table_size(filter) >= 1000 && xor_filter_table_size(filter) <= 1264);
    assert(xor_filter_storage_bytes(filter) > 0 && xor_filter_storage_bytes(filter) < xor_filter_table_size(filter) * 2);
    assert(xor_filter_max_false_positive(filter) <= 0.01);
    for value in 1000 { assert(xor_filter_may_contain(filter, value, xor_filter_test_hash)); }
    var false_positives = 0;
    for value in 10000 {
        if xor_filter_may_contain(filter, 4294967296 + value, xor_filter_test_hash) { false_positives += 1; }
    }
    assert(false_positives < 250);

    let rates: f64[>..] = [0.5, 0.01, 0.00390625, 0.001953125, 0.001, 0.0000152587890625];
    let expected_bits: i64[>..] = [1, 7, 8, 9, 10, 16];
    for config in rates.len {
        var packed = XorFilter {};
        assert(xor_filter_init(packed, keys, rates[config], xor_filter_test_hash));
        assert(xor_filter_fingerprint_bits(packed) == expected_bits[config]);
        let packed_bytes = ((xor_filter_table_size(packed) * expected_bits[config] + 63) / 64) * 8;
        assert(xor_filter_storage_bytes(packed) == packed_bytes);
        for value in 1000 { assert(xor_filter_may_contain(packed, value, xor_filter_test_hash)); }
    }

    let duplicates: i64[>..] = [1, 2, 1, 3];
    var duplicate_filter = XorFilter {};
    assert(xor_filter_init(duplicate_filter, duplicates, 0.1, xor_filter_constant_hash));
    assert(xor_filter_len(duplicate_filter) == 1);
    assert(xor_filter_may_contain(duplicate_filter, 1, xor_filter_constant_hash));
    assert(xor_filter_may_contain(duplicate_filter, 2, xor_filter_constant_hash));

    let empty_keys: i64[>..] = [];
    var empty = XorFilter {};
    assert(xor_filter_init(empty, empty_keys, 0.01, xor_filter_test_hash));
    assert(xor_filter_len(empty) == 0 && xor_filter_table_size(empty) == 0);
    assert(!xor_filter_may_contain(empty, 42, xor_filter_test_hash));
    var zero_filter = XorFilter {};
    assert(!xor_filter_may_contain(zero_filter, 42, xor_filter_test_hash));

    assert(!xor_filter_init(filter, keys, 0.0, xor_filter_test_hash));
    assert(!xor_filter_init(filter, keys, 1.0, xor_filter_test_hash));
    assert(!xor_filter_init(filter, keys, 0.00000000000000000001, xor_filter_test_hash));
    assert(xor_filter_len(filter) == 1000);
    print("Goose immutable Xor filter: ok");
}
