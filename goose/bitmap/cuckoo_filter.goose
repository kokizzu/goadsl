import std;
import math;

const CUCKOO_FILTER_BUCKET_SIZE: i64 = 4;
const CUCKOO_FILTER_MAX_KICKS: i64 = 500;

struct CuckooFilterChange { index: i64, before: u16 }

root struct CuckooFilter {
    bucket_count: i64 = 0,
    fingerprint_bits: i64 = 0,
    length: i64 = 0,
    buckets: u16[>..] = [],
}

fn cuckoo_filter_init(filter: CuckooFilter&, expected_items: i64, target_rate: f64) -> bool {
    if expected_items <= 0 || !(target_rate > 0.0 && target_rate < 1.0) { return false; }
    let requested_bits = ceil(log(8.0 / target_rate + 1.0) / log(2.0));
    if requested_bits < 1.0 || requested_bits > 16.0 { return false; }
    let requested_buckets = ceil(expected_items / (4.0 * 0.9));
    if requested_buckets >= 4611686018427387904.0 { return false; }
    var bucket_count = 2;
    while bucket_count < requested_buckets {
        if bucket_count >= 1152921504606846976 { return false; }
        bucket_count *= 2;
    }
    filter.bucket_count = bucket_count;
    filter.fingerprint_bits = requested_bits as! i64;
    filter.length = 0;
    filter.buckets = [];
    for _ in bucket_count * CUCKOO_FILTER_BUCKET_SIZE { filter.buckets.push(0); }
    return true;
}

fn cuckoo_filter_len(filter: CuckooFilter&) -> i64 { return filter.length; }
fn cuckoo_filter_capacity(filter: CuckooFilter&) -> i64 { return filter.bucket_count * CUCKOO_FILTER_BUCKET_SIZE; }
fn cuckoo_filter_bits(filter: CuckooFilter&) -> i64 { return filter.fingerprint_bits; }

fn cuckoo_filter_max_false_positive(filter: CuckooFilter&) -> f64 {
    if filter.fingerprint_bits <= 0 { return 0.0; }
    let fingerprints = ((1 as! u64) << filter.fingerprint_bits) - 1;
    return 8.0 / fingerprints;
}

fn cuckoo_filter_mix(value: u64) -> u64 {
    var mixed = value ^ 0x9e3779b97f4a7c15;
    mixed ^= mixed >> 30;
    mixed ^= mixed << 27;
    mixed ^= mixed >> 31;
    return mixed;
}

fn cuckoo_filter_fingerprint(filter: CuckooFilter&, hash: u64) -> u16 {
    let mask = ((1 as! u64) << filter.fingerprint_bits) - 1;
    let fingerprint = ((hash >> 32) & mask) as! u16;
    if fingerprint == 0 { return 1; }
    return fingerprint;
}

fn cuckoo_filter_alternate(filter: CuckooFilter&, bucket: i64, fingerprint: u16) -> i64 {
    let mask = filter.bucket_count - 1;
    var delta = (cuckoo_filter_mix(fingerprint) & (mask as! u64)) as! i64;
    if delta == 0 { delta = 1; }
    return bucket ^ delta;
}

fn cuckoo_filter_contains_fingerprint(filter: CuckooFilter&, bucket: i64, fingerprint: u16) -> bool {
    let start = bucket * CUCKOO_FILTER_BUCKET_SIZE;
    for slot in CUCKOO_FILTER_BUCKET_SIZE {
        if filter.buckets[start + slot] == fingerprint { return true; }
    }
    return false;
}

fn cuckoo_filter_insert_fingerprint(filter: CuckooFilter&, fingerprint: u16, start_bucket: i64) -> bool {
    var changes: CuckooFilterChange[>..] = [];
    var state = cuckoo_filter_mix(fingerprint ^ ((start_bucket as! u64) << 32) ^ (filter.length as! u64));
    if state == 0 { state = 0x9e3779b97f4a7c15; }
    var current = fingerprint;
    var bucket = start_bucket;
    var kicks = 0;
    while kicks < CUCKOO_FILTER_MAX_KICKS {
        state ^= state << 13;
        state ^= state >> 7;
        state ^= state << 17;
        let slot = (state & 3) as! i64;
        let index = bucket * CUCKOO_FILTER_BUCKET_SIZE + slot;
        let before = filter.buckets[index];
        if before == 0 {
            filter.buckets[index] = current;
            filter.length += 1;
            return true;
        }
        changes.push(CuckooFilterChange { index: index, before: before });
        filter.buckets[index] = current;
        current = before;
        bucket = cuckoo_filter_alternate(filter, bucket, current);
        kicks += 1;
    }
    while changes.len > 0 {
        let change = changes.pop();
        filter.buckets[change.index] = change.before;
    }
    return false;
}

// H is a compile-time hash function and must return a stable, well-distributed value.
fn cuckoo_filter_insert<T, H: fn(T) -> u64>(filter: CuckooFilter&, value: T) -> bool {
    if filter.bucket_count <= 0 || filter.fingerprint_bits <= 0 { return false; }
    let hash = H(value);
    let fingerprint = cuckoo_filter_fingerprint(filter, hash);
    let first = (hash % (filter.bucket_count as! u64)) as! i64;
    var start = first;
    if hash & ((1 as! u64) << 63) != 0 { start = cuckoo_filter_alternate(filter, first, fingerprint); }
    return cuckoo_filter_insert_fingerprint(filter, fingerprint, start);
}

// False proves absence; true may be a false positive.
fn cuckoo_filter_may_contain<T, H: fn(T) -> u64>(filter: CuckooFilter&, value: T) -> bool {
    if filter.bucket_count <= 0 || filter.fingerprint_bits <= 0 { return false; }
    let hash = H(value);
    let fingerprint = cuckoo_filter_fingerprint(filter, hash);
    let first = (hash % (filter.bucket_count as! u64)) as! i64;
    let second = cuckoo_filter_alternate(filter, first, fingerprint);
    if cuckoo_filter_contains_fingerprint(filter, first, fingerprint) { return true; }
    return second != first && cuckoo_filter_contains_fingerprint(filter, second, fingerprint);
}

// Delete only values known to have been inserted; deleting a false positive can remove another item's fingerprint.
fn cuckoo_filter_delete<T, H: fn(T) -> u64>(filter: CuckooFilter&, value: T) -> bool {
    if filter.bucket_count <= 0 || filter.fingerprint_bits <= 0 { return false; }
    let hash = H(value);
    let fingerprint = cuckoo_filter_fingerprint(filter, hash);
    let first = (hash % (filter.bucket_count as! u64)) as! i64;
    let second = cuckoo_filter_alternate(filter, first, fingerprint);
    let start1 = first * CUCKOO_FILTER_BUCKET_SIZE;
    for slot in CUCKOO_FILTER_BUCKET_SIZE {
        if filter.buckets[start1 + slot] == fingerprint {
            filter.buckets[start1 + slot] = 0;
            filter.length -= 1;
            return true;
        }
    }
    if second != first {
        let start2 = second * CUCKOO_FILTER_BUCKET_SIZE;
        for slot in CUCKOO_FILTER_BUCKET_SIZE {
            if filter.buckets[start2 + slot] == fingerprint {
                filter.buckets[start2 + slot] = 0;
                filter.length -= 1;
                return true;
            }
        }
    }
    return false;
}

fn cuckoo_filter_clear(filter: CuckooFilter&) {
    for index in filter.buckets.len { filter.buckets[index] = 0; }
    filter.length = 0;
}

fn cuckoo_filter_hash_i64(value: i64) -> u64 {
    var hash = (value as! u64) ^ 0x9e3779b97f4a7c15;
    hash ^= hash >> 30;
    hash ^= hash << 27;
    hash ^= hash >> 31;
    return hash;
}

fn cuckoo_filter_constant(_: i64) -> u64 { return 7; }

fn main() {
    var empty = CuckooFilter {};
    assert(!cuckoo_filter_insert(empty, 1, cuckoo_filter_hash_i64));
    assert(!cuckoo_filter_may_contain(empty, 1, cuckoo_filter_hash_i64));
    assert(!cuckoo_filter_delete(empty, 1, cuckoo_filter_hash_i64));

    var filter = CuckooFilter {};
    assert(cuckoo_filter_init(filter, 1000, 0.01));
    assert(cuckoo_filter_bits(filter) == 10 && cuckoo_filter_capacity(filter) >= 1000);
    assert(cuckoo_filter_max_false_positive(filter) <= 0.01);
    for value in 1000 { assert(cuckoo_filter_insert(filter, value, cuckoo_filter_hash_i64)); }
    for value in 1000 { assert(cuckoo_filter_may_contain(filter, value, cuckoo_filter_hash_i64)); }
    var false_positives = 0;
    for value in 10000 {
        if cuckoo_filter_may_contain(filter, 4294967296 + value, cuckoo_filter_hash_i64) { false_positives += 1; }
    }
    assert(false_positives < 250 && cuckoo_filter_len(filter) == 1000);

    var duplicates = CuckooFilter {};
    assert(cuckoo_filter_init(duplicates, 1, 0.5));
    assert(cuckoo_filter_insert(duplicates, 42, cuckoo_filter_constant));
    assert(cuckoo_filter_insert(duplicates, 42, cuckoo_filter_constant));
    assert(cuckoo_filter_delete(duplicates, 42, cuckoo_filter_constant));
    assert(cuckoo_filter_len(duplicates) == 1 && cuckoo_filter_may_contain(duplicates, 42, cuckoo_filter_constant));
    assert(cuckoo_filter_delete(duplicates, 42, cuckoo_filter_constant));
    assert(cuckoo_filter_len(duplicates) == 0 && !cuckoo_filter_may_contain(duplicates, 42, cuckoo_filter_constant));
    let capacity = cuckoo_filter_capacity(duplicates);
    assert(cuckoo_filter_insert(duplicates, 9, cuckoo_filter_constant));
    cuckoo_filter_clear(duplicates);
    assert(cuckoo_filter_len(duplicates) == 0 && cuckoo_filter_capacity(duplicates) == capacity);

    var full = CuckooFilter {};
    assert(cuckoo_filter_init(full, 1, 0.5));
    for value in 8 { assert(cuckoo_filter_insert(full, value, cuckoo_filter_constant)); }
    let previous = copy(full.buckets);
    assert(!cuckoo_filter_insert(full, 100, cuckoo_filter_constant));
    assert(cuckoo_filter_len(full) == 8 && full.buckets.len == previous.len);
    for index in previous.len { assert(full.buckets[index] == previous[index]); }
    for value in 8 { assert(cuckoo_filter_may_contain(full, value, cuckoo_filter_constant)); }

    assert(!cuckoo_filter_init(full, 0, 0.01));
    assert(!cuckoo_filter_init(full, 10, 0.0));
    assert(!cuckoo_filter_init(full, 10, 1.0));
    assert(!cuckoo_filter_init(full, 10, 0.00000000000000000001));
    assert(!cuckoo_filter_init(full, 9223372036854775807, 0.01));
    assert(cuckoo_filter_len(full) == 8);
    print("Goose cuckoo filter with rollback-safe insertion: ok");
}
