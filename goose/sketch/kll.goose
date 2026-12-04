import std;
import math;

const KLL_MAX_CAPACITY: i64 = 1048576;
const KLL_MAX_LEVELS: i64 = 64;
const KLL_MAX_U64: u64 = 18446744073709551615;

struct KLLWeighted<T> { value: T, weight: u64 }
root struct KLL<T> {
    values: T[>..] = [],
    item_levels: i64[>..] = [],
    level_count: i64 = 0,
    capacity: i64 = 0,
    count: u64 = 0,
    seed: u64 = 0,
    rng: u64 = 0,
}

fn kll_init<T>(sketch: KLL<T>&, capacity: i64, seed: u64) -> bool {
    if capacity < 2 || capacity > KLL_MAX_CAPACITY { return false; }
    var actual_seed = seed;
    if actual_seed == 0 { actual_seed = 0x6a09e667f3bcc909; }
    sketch.values = [];
    sketch.item_levels = [];
    sketch.level_count = 1;
    sketch.capacity = capacity;
    sketch.count = 0;
    sketch.seed = actual_seed;
    sketch.rng = actual_seed;
    return true;
}

fn kll_next_random<T>(sketch: KLL<T>&) -> u64 {
    sketch.rng += 0x9e3779b97f4a7c15;
    var value = sketch.rng;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn kll_level_capacity(capacity: i64, level: i64, level_count: i64) -> i64 {
    let distance = level_count - level - 1;
    let scaled = capacity * pow(2.0 / 3.0, distance as! f64);
    let result = ceil(scaled) as! i64 + 1;
    if result < 2 { return 2; }
    return result;
}

fn kll_compact_level<T, L: fn(T, T) -> bool>(sketch: KLL<T>&, level: i64) {
    var items: T[>..] = [];
    for index in sketch.values.len {
        if sketch.item_levels[index] == level { items.push(sketch.values[index]); }
    }
    var index = 1;
    while index < items.len {
        let item = items[index];
        var position = index;
        while position > 0 && L(item, items[position - 1]) {
            items[position] = items[position - 1];
            position -= 1;
        }
        items[position] = item;
        index += 1;
    }

    var start = 0;
    var end = items.len;
    var retained: T[>..] = [];
    if end % 2 == 1 {
        if kll_next_random(sketch) & 1 == 0 {
            retained.push(items[0]);
            start = 1;
        } else {
            retained.push(items[end - 1]);
            end -= 1;
        }
    }
    let parity = (kll_next_random(sketch) & 1) as! i64;
    var promoted: T[>..] = [];
    index = start + parity;
    while index < end {
        promoted.push(items[index]);
        index += 2;
    }
    var next_values: T[>..] = [];
    var next_levels: i64[>..] = [];
    for item_index in sketch.values.len {
        if sketch.item_levels[item_index] != level {
            next_values.push(sketch.values[item_index]);
            next_levels.push(sketch.item_levels[item_index]);
        }
    }
    for item in retained { next_values.push(item); next_levels.push(level); }
    for item in promoted { next_values.push(item); next_levels.push(level + 1); }
    sketch.values = copy(next_values);
    sketch.item_levels = copy(next_levels);
    if promoted.len > 0 && level + 2 > sketch.level_count { sketch.level_count = level + 2; }
}

fn kll_compact<T, L: fn(T, T) -> bool>(sketch: KLL<T>&) {
    while true {
        var compacted = false;
        var counts: i64[KLL_MAX_LEVELS] = [0; 64];
        for index in sketch.values.len { counts[sketch.item_levels[index]] += 1; }
        for level in sketch.level_count {
            if level + 1 == KLL_MAX_LEVELS { continue; }
            if counts[level] > kll_level_capacity(sketch.capacity, level, sketch.level_count) {
                kll_compact_level(sketch, level, L);
                compacted = true;
                break;
            }
        }
        if !compacted { return; }
    }
}

fn kll_add<T, L: fn(T, T) -> bool>(sketch: KLL<T>&, value: T) -> bool {
    if sketch.capacity <= 0 || sketch.level_count == 0 || sketch.count == KLL_MAX_U64 { return false; }
    sketch.values.push(value);
    sketch.item_levels.push(0);
    sketch.count += 1;
    kll_compact(sketch, L);
    return true;
}

fn kll_quantile_at<T, L: fn(T, T) -> bool>(sketch: KLL<T>&, rank: u64, value: T&) -> bool {
    if sketch.count == 0 || rank >= sketch.count { return false; }
    var weighted: KLLWeighted<T>[>..] = [];
    for index in sketch.values.len {
        let level = sketch.item_levels[index];
        let weight = (1 as! u64) << level;
        weighted.push(KLLWeighted<T> { value: sketch.values[index], weight: weight });
    }
    var index = 1;
    while index < weighted.len {
        let item = weighted[index];
        var position = index;
        while position > 0 && L(item.value, weighted[position - 1].value) {
            weighted[position] = weighted[position - 1];
            position -= 1;
        }
        weighted[position] = item;
        index += 1;
    }
    var cumulative: u64 = 0;
    for item in weighted {
        if rank - cumulative < item.weight {
            value = item.value;
            return true;
        }
        cumulative += item.weight;
    }
    return false;
}

fn kll_quantile<T, L: fn(T, T) -> bool>(sketch: KLL<T>&, quantile: f64, value: T&) -> bool {
    if sketch.count == 0 || quantile != quantile || quantile < 0.0 || quantile > 1.0 { return false; }
    let scaled = quantile * ((sketch.count - 1) as! f64);
    var rank = scaled as! u64;
    if rank >= sketch.count { rank = sketch.count - 1; }
    return kll_quantile_at(sketch, rank, value, L);
}

fn kll_rank<T, L: fn(T, T) -> bool>(sketch: KLL<T>&, value: T) -> u64 {
    var rank: u64 = 0;
    for index in sketch.values.len {
        let level = sketch.item_levels[index];
        let weight = (1 as! u64) << level;
        if !L(value, sketch.values[index]) { rank += weight; }
    }
    return rank;
}

fn kll_merge<T, L: fn(T, T) -> bool>(destination: KLL<T>&, source: KLL<T>&) -> bool {
    if destination.capacity <= 0 || destination.capacity != source.capacity { return false; }
    if KLL_MAX_U64 - destination.count < source.count { return false; }
    let level_count = max(destination.level_count, source.level_count);
    if level_count > KLL_MAX_LEVELS { return false; }
    var merged = KLL<T> {};
    merged.capacity = destination.capacity;
    merged.count = destination.count + source.count;
    merged.seed = destination.seed;
    merged.rng = destination.rng;
    merged.level_count = level_count;
    for index in destination.values.len { merged.values.push(destination.values[index]); merged.item_levels.push(destination.item_levels[index]); }
    for index in source.values.len { merged.values.push(source.values[index]); merged.item_levels.push(source.item_levels[index]); }
    kll_compact(merged, L);
    destination.count = merged.count;
    destination.rng = merged.rng;
    destination.level_count = merged.level_count;
    destination.values = copy(merged.values);
    destination.item_levels = copy(merged.item_levels);
    return true;
}

fn kll_clear<T>(sketch: KLL<T>&) {
    sketch.values = [];
    sketch.item_levels = [];
    sketch.level_count = 1;
    sketch.count = 0;
    sketch.rng = sketch.seed;
}

fn kll_capacity<T>(sketch: KLL<T>&) -> i64 { return sketch.capacity; }
fn kll_total_count<T>(sketch: KLL<T>&) -> u64 { return sketch.count; }
fn kll_retained_count<T>(sketch: KLL<T>&) -> i64 {
    return sketch.values.len;
}
fn kll_retained_weight<T>(sketch: KLL<T>&) -> u64 {
    var count: u64 = 0;
    for index in sketch.values.len {
        let level = sketch.item_levels[index];
        let weight = (1 as! u64) << level;
        count += weight;
    }
    return count;
}

fn kll_test_less(left: i64, right: i64) -> bool { return left < right; }

fn main() {
    var small = KLL<i64> {};
    assert(kll_init(small, 16, 42));
    for value in [8, 1, 5, 3, 9, 2] { assert(kll_add(small, value, kll_test_less)); }
    assert(kll_total_count(small) == 6 && kll_retained_count(small) == 6 && kll_retained_weight(small) == 6);
    let expected: i64[6] = [1, 2, 3, 5, 8, 9];
    for rank in 6 {
        var value: i64 = 0;
        assert(kll_quantile_at(small, rank as! u64, value, kll_test_less));
        assert(value == expected[rank]);
    }
    assert(kll_rank(small, 5, kll_test_less) == 4);

    for seed in 1 .. 9 {
        var sketch = KLL<i64> {};
        assert(kll_init(sketch, 128, seed as! u64));
        for value in 20000 { assert(kll_add(sketch, value, kll_test_less)); }
        assert(kll_total_count(sketch) == 20000 && kll_retained_count(sketch) <= 128 * 8);
        assert(kll_retained_weight(sketch) == kll_total_count(sketch));
        for rank in [0, 200, 2000, 5000, 10000, 15000, 18000, 19800, 19999] {
            var value: i64 = 0;
            assert(kll_quantile_at(sketch, rank as! u64, value, kll_test_less));
            assert(abs(value - rank) <= 1000);
        }
        for query in [1000, 5000, 10000, 15000, 19000] {
            assert(abs((kll_rank(sketch, query, kll_test_less) as! i64) - (query + 1)) <= 1000);
        }
    }

    var left = KLL<i64> {};
    var right = KLL<i64> {};
    assert(kll_init(left, 128, 11) && kll_init(right, 128, 22));
    for value in 25000 { assert(kll_add(left, value, kll_test_less)); }
    for value in 25000 .. 50000 { assert(kll_add(right, value, kll_test_less)); }
    assert(kll_merge(left, right, kll_test_less));
    assert(kll_total_count(left) == 50000 && kll_retained_weight(left) == 50000);
    for rank in [500, 5000, 12500, 25000, 37500, 49500] {
        var value: i64 = 0;
        assert(kll_quantile_at(left, rank as! u64, value, kll_test_less));
        assert(abs(value - rank) <= 3000);
    }
    kll_clear(left);
    assert(kll_total_count(left) == 0 && kll_retained_count(left) == 0 && kll_capacity(left) == 128);

    var self_merge = KLL<i64> {};
    assert(kll_init(self_merge, 16, 33));
    for value in 100 { assert(kll_add(self_merge, value, kll_test_less)); }
    assert(kll_merge(self_merge, self_merge, kll_test_less));
    assert(kll_total_count(self_merge) == 200 && kll_retained_weight(self_merge) == 200);

    var mismatch = KLL<i64> {};
    assert(kll_init(mismatch, 8, 5));
    assert(!kll_merge(left, mismatch, kll_test_less));
    var invalid = KLL<i64> {};
    assert(!kll_init(invalid, 1, 1));
    assert(!kll_init(invalid, 1048577, 1));
    var zero = KLL<i64> {};
    assert(!kll_add(zero, 1, kll_test_less));
    var overflow = KLL<i64> {};
    assert(kll_init(overflow, 8, 2));
    assert(kll_add(overflow, 7, kll_test_less));
    overflow.count = KLL_MAX_U64;
    assert(!kll_add(overflow, 8, kll_test_less) && kll_retained_count(overflow) == 1);
    assert(!kll_merge(overflow, overflow, kll_test_less) && kll_retained_count(overflow) == 1);
    print("Goose KLL quantiles, merge, and rank: ok");
}
