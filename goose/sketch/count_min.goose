import std;
import math;

const COUNT_MIN_MAX_CELLS: i64 = 16777216;

root struct CountMinSketch {
    width: i64 = 0,
    depth: i64 = 0,
    total: u64 = 0,
    epsilon: f64 = 0.0,
    delta: f64 = 0.0,
    counters: u64[>..] = [],
}

fn count_min_init(sketch: CountMinSketch&, epsilon: f64, delta: f64) -> bool {
    if !(epsilon > 0.0 && epsilon < 1.0) || !(delta > 0.0 && delta < 1.0) { return false; }
    let width_float = ceil(2.71828182845904523536 / epsilon);
    let depth_float = ceil(log(1.0 / delta));
    if width_float < 1.0 || width_float > COUNT_MIN_MAX_CELLS { return false; }
    if depth_float < 1.0 || depth_float > COUNT_MIN_MAX_CELLS { return false; }
    let width = width_float as! i64;
    let depth = depth_float as! i64;
    if width > COUNT_MIN_MAX_CELLS / depth { return false; }
    sketch.width = width;
    sketch.depth = depth;
    sketch.total = 0;
    sketch.epsilon = epsilon;
    sketch.delta = delta;
    sketch.counters = [];
    for _ in width * depth { sketch.counters.push(0); }
    return true;
}

fn count_min_mix(value: u64) -> u64 {
    var mixed = value;
    mixed ^= mixed >> 30;
    mixed *= 0xbf58476d1ce4e5b9;
    mixed ^= mixed >> 27;
    mixed *= 0x94d049bb133111eb;
    return mixed ^ (mixed >> 31);
}

fn count_min_cell(hash: u64, row: i64, width: i64) -> i64 {
    let seeded = hash ^ ((row as! u64) * 0x9e3779b97f4a7c15);
    return (count_min_mix(seeded) % (width as! u64)) as! i64;
}

fn count_min_add<T, H: fn(T) -> u64>(sketch: CountMinSketch&, value: T) -> bool {
    return count_min_add_n(sketch, value, 1, H);
}

// Prechecks every row so an overflowing weighted update leaves all counters intact.
fn count_min_add_n<T, H: fn(T) -> u64>(sketch: CountMinSketch&, value: T, count: u64) -> bool {
    if sketch.width <= 0 || sketch.depth <= 0 { return false; }
    if count == 0 { return true; }
    if sketch.total + count < sketch.total { return false; }
    let hash = H(value);
    for row in sketch.depth {
        let index = row * sketch.width + count_min_cell(hash, row, sketch.width);
        if sketch.counters[index] + count < sketch.counters[index] { return false; }
    }
    for row in sketch.depth {
        let index = row * sketch.width + count_min_cell(hash, row, sketch.width);
        sketch.counters[index] += count;
    }
    sketch.total += count;
    return true;
}

// Count-Min queries use the minimum of the row counters and never undercount nonnegative updates.
fn count_min_estimate<T, H: fn(T) -> u64>(sketch: CountMinSketch&, value: T) -> u64 {
    if sketch.width <= 0 || sketch.depth <= 0 { return 0; }
    let hash = H(value);
    let first = count_min_cell(hash, 0, sketch.width);
    var estimate = sketch.counters[first];
    for row in 1 .. sketch.depth {
        let index = row * sketch.width + count_min_cell(hash, row, sketch.width);
        if sketch.counters[index] < estimate { estimate = sketch.counters[index]; }
    }
    return estimate;
}

// Merge checks all additions before applying any of them.
fn count_min_merge(destination: CountMinSketch&, source: CountMinSketch&) -> bool {
    if destination.width <= 0 || destination.width != source.width || destination.depth != source.depth { return false; }
    if destination.total + source.total < destination.total { return false; }
    for index in destination.counters.len {
        if destination.counters[index] + source.counters[index] < destination.counters[index] { return false; }
    }
    for index in destination.counters.len { destination.counters[index] += source.counters[index]; }
    destination.total += source.total;
    return true;
}

fn count_min_clear(sketch: CountMinSketch&) {
    for index in sketch.counters.len { sketch.counters[index] = 0; }
    sketch.total = 0;
}

fn count_min_total(sketch: CountMinSketch&) -> u64 { return sketch.total; }
fn count_min_width(sketch: CountMinSketch&) -> i64 { return sketch.width; }
fn count_min_depth(sketch: CountMinSketch&) -> i64 { return sketch.depth; }
fn count_min_storage_bytes(sketch: CountMinSketch&) -> i64 { return sketch.counters.len * 8; }
fn count_min_error_bound(sketch: CountMinSketch&) -> f64 { return sketch.epsilon * sketch.total; }

fn count_min_test_hash(value: i64) -> u64 {
    var hash = (value as! u64) + 0x9e3779b97f4a7c15;
    hash = (hash ^ (hash >> 30)) * 0xbf58476d1ce4e5b9;
    hash = (hash ^ (hash >> 27)) * 0x94d049bb133111eb;
    return hash ^ (hash >> 31);
}

fn main() {
    var sketch = CountMinSketch {};
    assert(count_min_init(sketch, 0.01, 0.001));
    assert(count_min_width(sketch) == 272 && count_min_depth(sketch) == 7);
    assert(count_min_storage_bytes(sketch) == 272 * 7 * 8);
    for value in 10000 { assert(count_min_add(sketch, value, count_min_test_hash)); }
    assert(count_min_add_n(sketch, 0, 90000, count_min_test_hash));
    assert(count_min_total(sketch) == 100000);
    let heavy_estimate = count_min_estimate(sketch, 0, count_min_test_hash);
    assert(heavy_estimate >= 90001 && heavy_estimate - 90001 <= count_min_error_bound(sketch));
    for value in 10000 {
        let estimate = count_min_estimate(sketch, value, count_min_test_hash);
        var actual: u64 = 1;
        if value == 0 { actual = 90001; }
        assert(estimate >= actual && estimate - actual <= count_min_error_bound(sketch));
    }

    var left = CountMinSketch {};
    var right = CountMinSketch {};
    assert(count_min_init(left, 0.01, 0.001) && count_min_init(right, 0.01, 0.001));
    for value in 5000 {
        assert(count_min_add(left, value, count_min_test_hash));
        assert(count_min_add(right, value + 5000, count_min_test_hash));
    }
    assert(count_min_merge(left, right) && count_min_total(left) == 10000);
    for value in 10000 { assert(count_min_estimate(left, value, count_min_test_hash) >= 1); }
    count_min_clear(left);
    assert(count_min_total(left) == 0 && count_min_estimate(left, 1, count_min_test_hash) == 0);

    var mismatch = CountMinSketch {};
    assert(count_min_init(mismatch, 0.1, 0.1));
    assert(!count_min_merge(left, mismatch));

    assert(!count_min_init(sketch, 0.0, 0.1) && count_min_total(sketch) == 100000);
    assert(!count_min_init(sketch, 0.01, 1.0) && count_min_total(sketch) == 100000);
    assert(!count_min_init(sketch, 0.000000000001, 0.1) && count_min_total(sketch) == 100000);

    var overflow = CountMinSketch {};
    assert(count_min_init(overflow, 0.1, 0.1));
    let hash = count_min_test_hash(7);
    let last_row = count_min_depth(overflow) - 1;
    let last_index = last_row * count_min_width(overflow) + count_min_cell(hash, last_row, count_min_width(overflow));
    overflow.counters[last_index] = 18446744073709551615;
    assert(!count_min_add(overflow, 7, count_min_test_hash));
    assert(overflow.counters[last_index] == 18446744073709551615);
    assert(overflow.counters[count_min_cell(hash, 0, count_min_width(overflow))] == 0);

    var merge_target = CountMinSketch {};
    var merge_source = CountMinSketch {};
    assert(count_min_init(merge_target, 0.1, 0.1) && count_min_init(merge_source, 0.1, 0.1));
    assert(count_min_add(merge_source, 7, count_min_test_hash));
    merge_target.counters[last_index] = 18446744073709551615;
    assert(!count_min_merge(merge_target, merge_source));
    assert(merge_target.counters[count_min_cell(hash, 0, count_min_width(merge_target))] == 0);
    assert(merge_target.counters[last_index] == 18446744073709551615 && count_min_total(merge_target) == 0);
    print("Goose Count-Min Sketch frequency and merge: ok");
}
