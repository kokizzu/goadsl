import std;

const COUNT_SKETCH_MAX_CELLS: i64 = 16777216;
const COUNT_SKETCH_MAX_I64: i64 = 9223372036854775807;
const COUNT_SKETCH_MIN_I64: i64 = -9223372036854775807 - 1;

root struct CountSketch {
    width: i64 = 0,
    depth: i64 = 0,
    counters: i64[>..] = [],
}

fn count_sketch_init(sketch: CountSketch&, width: i64, depth: i64) -> bool {
    if width <= 0 || depth <= 0 || depth % 2 == 0 { return false; }
    if width > COUNT_SKETCH_MAX_CELLS / depth { return false; }
    sketch.width = width;
    sketch.depth = depth;
    sketch.counters = [];
    for _ in width * depth { sketch.counters.push(0); }
    return true;
}

fn count_sketch_mix(value: u64) -> u64 {
    var mixed = value;
    mixed ^= mixed >> 30;
    mixed *= 0xbf58476d1ce4e5b9;
    mixed ^= mixed >> 27;
    mixed *= 0x94d049bb133111eb;
    return mixed ^ (mixed >> 31);
}

fn count_sketch_bucket(hash: u64, row: i64, width: i64) -> i64 {
    let seeded = hash ^ ((row as! u64) * 0x9e3779b97f4a7c15);
    return (count_sketch_mix(seeded) % (width as! u64)) as! i64;
}

fn count_sketch_sign(hash: u64, row: i64) -> i64 {
    let seeded = hash ^ ((row as! u64) * 0xd6e8feb86659fd93) ^ 0xa0761d6478bd642f;
    if count_sketch_mix(seeded) & 1 == 0 { return 1; }
    return -1;
}

fn count_sketch_checked_add(current: i64, delta: i64) -> bool {
    if delta > 0 && current > COUNT_SKETCH_MAX_I64 - delta { return false; }
    if delta < 0 && current < COUNT_SKETCH_MIN_I64 - delta { return false; }
    let next = current + delta;
    // Excluding MIN keeps every signed row estimate representable after applying its sign.
    return next != COUNT_SKETCH_MIN_I64;
}

// Update prechecks every row so overflow cannot leave a partially applied item.
fn count_sketch_update<T, H: fn(T) -> u64>(sketch: CountSketch&, value: T, delta: i64) -> bool {
    if sketch.width <= 0 || sketch.depth <= 0 { return false; }
    if delta == 0 { return true; }
    let hash = H(value);
    for row in sketch.depth {
        let index = row * sketch.width + count_sketch_bucket(hash, row, sketch.width);
        let sign = count_sketch_sign(hash, row);
        if sign < 0 && delta == COUNT_SKETCH_MIN_I64 { return false; }
        var adjusted = delta;
        if sign < 0 { adjusted = -delta; }
        if !count_sketch_checked_add(sketch.counters[index], adjusted) { return false; }
    }
    for row in sketch.depth {
        let index = row * sketch.width + count_sketch_bucket(hash, row, sketch.width);
        var adjusted = delta;
        if count_sketch_sign(hash, row) < 0 { adjusted = -delta; }
        sketch.counters[index] += adjusted;
    }
    return true;
}

// Estimate returns the median of the signed row estimates; depth is always odd.
fn count_sketch_estimate<T, H: fn(T) -> u64>(sketch: CountSketch&, value: T) -> i64 {
    if sketch.width <= 0 || sketch.depth <= 0 { return 0; }
    let hash = H(value);
    var estimates: i64[>..] = [];
    for row in sketch.depth {
        let index = row * sketch.width + count_sketch_bucket(hash, row, sketch.width);
        let stored = sketch.counters[index];
        var estimate = stored;
        if count_sketch_sign(hash, row) < 0 { estimate = -stored; }
        var position = estimates.len;
        estimates.push(estimate);
        while position > 0 && estimates[position - 1] > estimate {
            estimates[position] = estimates[position - 1];
            position -= 1;
        }
        estimates[position] = estimate;
    }
    return estimates[sketch.depth / 2];
}

// Merge prechecks all counters; both sketches must use the same hash mapping.
fn count_sketch_merge(destination: CountSketch&, source: CountSketch&) -> bool {
    if destination.width <= 0 || destination.width != source.width || destination.depth != source.depth { return false; }
    for index in destination.counters.len {
        if !count_sketch_checked_add(destination.counters[index], source.counters[index]) { return false; }
    }
    for index in destination.counters.len { destination.counters[index] += source.counters[index]; }
    return true;
}

fn count_sketch_clear(sketch: CountSketch&) {
    for index in sketch.counters.len { sketch.counters[index] = 0; }
}

fn count_sketch_width(sketch: CountSketch&) -> i64 { return sketch.width; }
fn count_sketch_depth(sketch: CountSketch&) -> i64 { return sketch.depth; }
fn count_sketch_storage_bytes(sketch: CountSketch&) -> i64 { return sketch.counters.len * 8; }

fn count_sketch_test_hash(value: i64) -> u64 {
    var hash = (value as! u64) + 0x9e3779b97f4a7c15;
    hash = (hash ^ (hash >> 30)) * 0xbf58476d1ce4e5b9;
    hash = (hash ^ (hash >> 27)) * 0x94d049bb133111eb;
    return hash ^ (hash >> 31);
}

fn main() {
    var sketch = CountSketch {};
    assert(count_sketch_init(sketch, 2048, 9));
    assert(count_sketch_width(sketch) == 2048 && count_sketch_depth(sketch) == 9);
    assert(count_sketch_storage_bytes(sketch) == 2048 * 9 * 8);
    for value in 2 .. 1002 { assert(count_sketch_update(sketch, value, 1, count_sketch_test_hash)); }
    assert(count_sketch_update(sketch, 0, 5000, count_sketch_test_hash));
    assert(count_sketch_update(sketch, 1, -2000, count_sketch_test_hash));
    let positive = count_sketch_estimate(sketch, 0, count_sketch_test_hash);
    let negative = count_sketch_estimate(sketch, 1, count_sketch_test_hash);
    assert(positive >= 4600 && positive <= 5400);
    assert(negative >= -2400 && negative <= -1600);
    assert(count_sketch_update(sketch, 42, -1, count_sketch_test_hash));
    assert(count_sketch_update(sketch, 42, 1, count_sketch_test_hash));
    let cancelled = count_sketch_estimate(sketch, 42, count_sketch_test_hash);
    assert(cancelled >= -400 && cancelled <= 401);

    var left = CountSketch {};
    var right = CountSketch {};
    assert(count_sketch_init(left, 4096, 9) && count_sketch_init(right, 4096, 9));
    assert(count_sketch_update(left, 7, 200, count_sketch_test_hash));
    assert(count_sketch_update(right, 7, 300, count_sketch_test_hash));
    assert(count_sketch_merge(left, right) && count_sketch_estimate(left, 7, count_sketch_test_hash) == 500);
    count_sketch_clear(left);
    assert(count_sketch_estimate(left, 7, count_sketch_test_hash) == 0 && count_sketch_width(left) == 4096);

    var mismatch = CountSketch {};
    assert(count_sketch_init(mismatch, 2048, 9));
    assert(!count_sketch_merge(left, mismatch));
    var invalid = CountSketch {};
    assert(!count_sketch_init(invalid, 0, 3));
    assert(!count_sketch_init(invalid, 10, 0));
    assert(!count_sketch_init(invalid, 10, 2));
    assert(!count_sketch_init(invalid, 16777216, 3));

    var overflow = CountSketch {};
    assert(count_sketch_init(overflow, 8, 3));
    let hash = count_sketch_test_hash(7);
    let last_row = count_sketch_depth(overflow) - 1;
    let last_index = last_row * count_sketch_width(overflow) + count_sketch_bucket(hash, last_row, count_sketch_width(overflow));
    assert(!count_sketch_update(overflow, 7, COUNT_SKETCH_MIN_I64, count_sketch_test_hash));
    for index in overflow.counters.len { assert(overflow.counters[index] == 0); }
    if count_sketch_sign(hash, last_row) > 0 { overflow.counters[last_index] = COUNT_SKETCH_MAX_I64; }
    else { overflow.counters[last_index] = -COUNT_SKETCH_MAX_I64; }
    let first_index = count_sketch_bucket(hash, 0, count_sketch_width(overflow));
    assert(!count_sketch_update(overflow, 7, 1, count_sketch_test_hash));
    assert(overflow.counters[first_index] == 0);
    if count_sketch_sign(hash, last_row) > 0 { assert(overflow.counters[last_index] == COUNT_SKETCH_MAX_I64); }
    else { assert(overflow.counters[last_index] == -COUNT_SKETCH_MAX_I64); }

    var merge_target = CountSketch {};
    var merge_source = CountSketch {};
    assert(count_sketch_init(merge_target, 8, 3) && count_sketch_init(merge_source, 8, 3));
    assert(count_sketch_update(merge_source, 7, 1, count_sketch_test_hash));
    if count_sketch_sign(hash, last_row) > 0 { merge_target.counters[last_index] = COUNT_SKETCH_MAX_I64; }
    else { merge_target.counters[last_index] = -COUNT_SKETCH_MAX_I64; }
    assert(!count_sketch_merge(merge_target, merge_source));
    assert(merge_target.counters[first_index] == 0);
    if count_sketch_sign(hash, last_row) > 0 { assert(merge_target.counters[last_index] == COUNT_SKETCH_MAX_I64); }
    else { assert(merge_target.counters[last_index] == -COUNT_SKETCH_MAX_I64); }
    print("Goose CountSketch signed frequency and merge: ok");
}
