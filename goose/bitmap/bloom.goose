import std;
import math;

const BLOOM_LN2: f64 = 0.693147180559945309417232121458176568;

root struct BloomFilter {
    bit_count: i64 = 0,
    hash_count: i64 = 0,
    set_bit_count: i64 = 0,
    words: u64[>..] = [],
}

struct BloomKey { group: i64, id: i64 }

fn bloom_init(filter: BloomFilter&, expected_items: i64, target_rate: f64) -> bool {
    if expected_items <= 0 || !(target_rate > 0.0 && target_rate < 1.0) { return false; }
    let expected_f64: f64 = expected_items;
    var requested_bits = ceil(-(expected_f64 * log(target_rate)) / (BLOOM_LN2 * BLOOM_LN2));
    if requested_bits < 64.0 { requested_bits = 64.0; }
    if requested_bits >= 9223372036854775744.0 { return false; }
    var requested_hashes = round((requested_bits / expected_f64) * BLOOM_LN2);
    if requested_hashes < 1.0 { requested_hashes = 1.0; }
    let bit_count = requested_bits as! i64;
    let hash_count = requested_hashes as! i64;
    filter.bit_count = bit_count;
    filter.hash_count = hash_count;
    filter.set_bit_count = 0;
    filter.words = [];
    for _ in ((bit_count + 63) / 64) { filter.words.push(0); }
    return true;
}

fn bloom_mix(hash: u64) -> u64 {
    var mixed = hash ^ 0x9e3779b97f4a7c15;
    mixed ^= mixed >> 30;
    mixed ^= mixed << 27;
    mixed ^= mixed >> 31;
    return mixed;
}

fn bloom_next_index(index: i64, step: i64, bit_count: i64) -> i64 {
    let until_wrap = bit_count - index;
    if step >= until_wrap { return step - until_wrap; }
    return index + step;
}

// H is a compile-time function argument; use the same stable hash for queries.
fn bloom_add<T, H: fn(T) -> u64>(filter: BloomFilter&, value: T) {
    assert(filter.bit_count > 0 && filter.hash_count > 0);
    let bit_count = filter.bit_count as! u64;
    let first = H(value);
    var index = (first % bit_count) as! i64;
    var step = (bloom_mix(first) % bit_count) as! i64;
    if step == 0 { step = 1; }
    for _ in filter.hash_count {
        let word_index = index / 64;
        let mask = (1 as! u64) << (index % 64);
        if filter.words[word_index] & mask == 0 {
            filter.words[word_index] |= mask;
            filter.set_bit_count += 1;
        }
        index = bloom_next_index(index, step, filter.bit_count);
    }
}

// A false result proves absence; a true result may be a false positive.
fn bloom_may_contain<T, H: fn(T) -> u64>(filter: BloomFilter&, value: T) -> bool {
    if filter.bit_count <= 0 || filter.hash_count <= 0 { return false; }
    let bit_count = filter.bit_count as! u64;
    let first = H(value);
    var index = (first % bit_count) as! i64;
    var step = (bloom_mix(first) % bit_count) as! i64;
    if step == 0 { step = 1; }
    for _ in filter.hash_count {
        let word_index = index / 64;
        let mask = (1 as! u64) << (index % 64);
        if filter.words[word_index] & mask == 0 { return false; }
        index = bloom_next_index(index, step, filter.bit_count);
    }
    return true;
}

fn bloom_clear(filter: BloomFilter&) {
    for i in filter.words.len { filter.words[i] = 0; }
    filter.set_bit_count = 0;
}

fn bloom_estimated_false_positive(filter: BloomFilter&, inserted_items: i64) -> f64 {
    if filter.bit_count <= 0 || inserted_items <= 0 { return 0.0; }
    let hashes: f64 = filter.hash_count;
    let inserted: f64 = inserted_items;
    let bit_count: f64 = filter.bit_count;
    let occupied = 1.0 - exp(-(hashes * inserted / bit_count));
    return pow(occupied, hashes);
}

fn bloom_hash_i64(value: i64) -> u64 { return value as! u64; }
fn bloom_hash_key(value: BloomKey) -> u64 { return (value.id as! u64) ^ ((value.group as! u64) << 32); }

fn main() {
    var filter = BloomFilter {};
    assert(bloom_init(filter, 1000, 0.01));
    assert(filter.bit_count >= 9500 && filter.bit_count <= 9700 && filter.hash_count == 7);
    for value in 1000 { bloom_add(filter, value, bloom_hash_i64); }
    for value in 1000 { assert(bloom_may_contain(filter, value, bloom_hash_i64)); }
    let rate = bloom_estimated_false_positive(filter, 1000);
    assert(abs(rate - 0.01) < 0.002);
    var false_positives = 0;
    for value in 10000 { if bloom_may_contain(filter, 4294967296 + value, bloom_hash_i64) { false_positives += 1; } }
    assert(false_positives < 300 && filter.set_bit_count > 0);
    bloom_clear(filter);
    assert(filter.set_bit_count == 0 && !bloom_may_contain(filter, 0, bloom_hash_i64));
    assert(filter.bit_count > 0 && filter.hash_count == 7);
    assert(!bloom_init(filter, 0, 0.01));
    assert(!bloom_init(filter, 10, 0.0));
    assert(!bloom_init(filter, 10, 1.0));

    var generic_filter = BloomFilter {};
    assert(bloom_init(generic_filter, 20, 0.05));
    let key = BloomKey { group: 5, id: 42 };
    bloom_add(generic_filter, key, bloom_hash_key);
    assert(bloom_may_contain(generic_filter, key, bloom_hash_key));
    print("Goose generic Bloom filter: ok");
}
