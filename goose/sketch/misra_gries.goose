import std;

const MISRA_GRIES_MAX_CANDIDATES: i64 = 1048576;
const MISRA_GRIES_MAX_U64: u64 = 18446744073709551615;

struct MisraGriesEntry<T> { value: T, count: u64 }
root struct MisraGries<T> {
    capacity: i64 = 0,
    total: u64 = 0,
    error_bound: u64 = 0,
    candidates: MisraGriesEntry<T>[>..] = [],
}

fn misra_gries_init<T>(sketch: MisraGries<T>&, capacity: i64) -> bool {
    if capacity < 1 || capacity > MISRA_GRIES_MAX_CANDIDATES { return false; }
    sketch.capacity = capacity;
    sketch.total = 0;
    sketch.error_bound = 0;
    sketch.candidates = [];
    return true;
}

fn misra_gries_find<T, E: fn(T, T) -> bool>(sketch: MisraGries<T>&, value: T) -> i64 {
    for index in sketch.candidates.len {
        if E(sketch.candidates[index].value, value) { return index; }
    }
    return -1;
}

// Weighted updates use one decrement round regardless of the inserted weight.
fn misra_gries_add_n<T, E: fn(T, T) -> bool>(sketch: MisraGries<T>&, value: T, count: u64) -> bool {
    if sketch.capacity <= 0 { return false; }
    if count == 0 { return true; }
    if MISRA_GRIES_MAX_U64 - sketch.total < count { return false; }
    let next_total = sketch.total + count;
    let found = misra_gries_find(sketch, value, E);
    if found >= 0 {
        sketch.candidates[found].count += count;
        sketch.total = next_total;
        return true;
    }
    if sketch.candidates.len < sketch.capacity {
        sketch.candidates.push(MisraGriesEntry<T> { value: value, count: count });
        sketch.total = next_total;
        return true;
    }

    var minimum = sketch.candidates[0].count;
    for index in 1 .. sketch.candidates.len {
        if sketch.candidates[index].count < minimum { minimum = sketch.candidates[index].count; }
    }
    var decrement = count;
    if minimum < decrement { decrement = minimum; }
    for index in sketch.candidates.len { sketch.candidates[index].count -= decrement; }
    sketch.error_bound += decrement;
    var index = 0;
    while index < sketch.candidates.len {
        if sketch.candidates[index].count == 0 {
            let last = sketch.candidates.len - 1;
            sketch.candidates[index] .= sketch.candidates[last];
            sketch.candidates.pop();
        } else { index += 1; }
    }
    let remaining = count - decrement;
    if remaining > 0 {
        sketch.candidates.push(MisraGriesEntry<T> { value: value, count: remaining });
    }
    sketch.total = next_total;
    return true;
}

fn misra_gries_add<T, E: fn(T, T) -> bool>(sketch: MisraGries<T>&, value: T) -> bool {
    return misra_gries_add_n(sketch, value, 1, E);
}

// Estimate returns the candidate's lower-bound frequency, or zero if absent.
fn misra_gries_estimate<T, E: fn(T, T) -> bool>(sketch: MisraGries<T>&, value: T) -> u64 {
    let index = misra_gries_find(sketch, value, E);
    if index < 0 { return 0; }
    return sketch.candidates[index].count;
}

// Merging preserves the undercount bound while pruning the union back to capacity.
fn misra_gries_merge<T, E: fn(T, T) -> bool>(destination: MisraGries<T>&, source: MisraGries<T>&) -> bool {
    if destination.capacity <= 0 || destination.capacity != source.capacity { return false; }
    if MISRA_GRIES_MAX_U64 - destination.total < source.total { return false; }
    if MISRA_GRIES_MAX_U64 - destination.error_bound < source.error_bound { return false; }

    var merged = MisraGries<T> {};
    merged.capacity = destination.capacity;
    merged.total = destination.total + source.total;
    merged.error_bound = destination.error_bound + source.error_bound;
    merged.candidates = copy(destination.candidates);
    for incoming in source.candidates {
        let index = misra_gries_find(merged, incoming.value, E);
        if index >= 0 {
            if MISRA_GRIES_MAX_U64 - merged.candidates[index].count < incoming.count { return false; }
            merged.candidates[index].count += incoming.count;
        } else { merged.candidates.push(incoming); }
    }
    while merged.candidates.len > merged.capacity {
        var minimum = merged.candidates[0].count;
        for index in 1 .. merged.candidates.len {
            if merged.candidates[index].count < minimum { minimum = merged.candidates[index].count; }
        }
        if MISRA_GRIES_MAX_U64 - merged.error_bound < minimum { return false; }
        merged.error_bound += minimum;
        var retained: MisraGriesEntry<T>[>..] = [];
        for candidate in merged.candidates {
            let remaining = candidate.count - minimum;
            if remaining > 0 { retained.push(MisraGriesEntry<T> { value: candidate.value, count: remaining }); }
        }
        merged.candidates = copy(retained);
    }
    destination.total = merged.total;
    destination.error_bound = merged.error_bound;
    destination.candidates = copy(merged.candidates);
    return true;
}

fn misra_gries_clear<T>(sketch: MisraGries<T>&) {
    sketch.candidates = [];
    sketch.total = 0;
    sketch.error_bound = 0;
}

fn misra_gries_capacity<T>(sketch: MisraGries<T>&) -> i64 { return sketch.capacity; }
fn misra_gries_candidate_count<T>(sketch: MisraGries<T>&) -> i64 { return sketch.candidates.len; }
fn misra_gries_candidate<T>(sketch: MisraGries<T>&, index: i64) -> MisraGriesEntry<T> {
    if index < 0 || index >= sketch.candidates.len { return default<MisraGriesEntry<T>>(); }
    return sketch.candidates[index];
}
fn misra_gries_total<T>(sketch: MisraGries<T>&) -> u64 { return sketch.total; }
fn misra_gries_error_bound<T>(sketch: MisraGries<T>&) -> u64 { return sketch.error_bound; }

fn misra_gries_test_equal(left: i64, right: i64) -> bool { return left == right; }

fn main() {
    var sketch = MisraGries<i64> {};
    assert(misra_gries_init(sketch, 5));
    var actual: u64[32] = [0; 32];
    for _ in 500 { assert(misra_gries_add(sketch, 0, misra_gries_test_equal)); actual[0] += 1; }
    for _ in 400 { assert(misra_gries_add(sketch, 1, misra_gries_test_equal)); actual[1] += 1; }
    for value in 10 .. 21 {
        for _ in 100 { assert(misra_gries_add(sketch, value, misra_gries_test_equal)); actual[value] += 1; }
    }
    assert(misra_gries_total(sketch) == 2000 && misra_gries_candidate_count(sketch) <= 5);
    assert(misra_gries_error_bound(sketch) <= misra_gries_total(sketch) / 6);
    assert(misra_gries_estimate(sketch, 0, misra_gries_test_equal) > 0);
    assert(misra_gries_estimate(sketch, 1, misra_gries_test_equal) > 0);
    for value in 0 .. 21 {
        let estimate = misra_gries_estimate(sketch, value, misra_gries_test_equal);
        assert(estimate <= actual[value]);
        assert(actual[value] - estimate <= misra_gries_error_bound(sketch));
    }

    var weighted = MisraGries<i64> {};
    var repeated = MisraGries<i64> {};
    assert(misra_gries_init(weighted, 3) && misra_gries_init(repeated, 3));
    assert(misra_gries_add_n(weighted, 1, 8, misra_gries_test_equal));
    for _ in 8 { assert(misra_gries_add(repeated, 1, misra_gries_test_equal)); }
    assert(misra_gries_add_n(weighted, 2, 6, misra_gries_test_equal));
    for _ in 6 { assert(misra_gries_add(repeated, 2, misra_gries_test_equal)); }
    assert(misra_gries_add_n(weighted, 3, 4, misra_gries_test_equal));
    for _ in 4 { assert(misra_gries_add(repeated, 3, misra_gries_test_equal)); }
    assert(misra_gries_add_n(weighted, 4, 10, misra_gries_test_equal));
    for _ in 10 { assert(misra_gries_add(repeated, 4, misra_gries_test_equal)); }
    assert(misra_gries_total(weighted) == misra_gries_total(repeated));
    assert(misra_gries_error_bound(weighted) == misra_gries_error_bound(repeated));
    for value in 0 .. 6 { assert(misra_gries_estimate(weighted, value, misra_gries_test_equal) == misra_gries_estimate(repeated, value, misra_gries_test_equal)); }

    var left = MisraGries<i64> {};
    var right = MisraGries<i64> {};
    assert(misra_gries_init(left, 5) && misra_gries_init(right, 5));
    var merged_actual: u64[32] = [0; 32];
    for _ in 250 { assert(misra_gries_add(left, 0, misra_gries_test_equal)); merged_actual[0] += 1; }
    for _ in 200 { assert(misra_gries_add(left, 1, misra_gries_test_equal)); merged_actual[1] += 1; }
    for value in 10 .. 16 { for _ in 100 { assert(misra_gries_add(left, value, misra_gries_test_equal)); merged_actual[value] += 1; } }
    for _ in 250 { assert(misra_gries_add(right, 0, misra_gries_test_equal)); merged_actual[0] += 1; }
    for _ in 200 { assert(misra_gries_add(right, 1, misra_gries_test_equal)); merged_actual[1] += 1; }
    for value in 16 .. 21 { for _ in 100 { assert(misra_gries_add(right, value, misra_gries_test_equal)); merged_actual[value] += 1; } }
    assert(misra_gries_merge(left, right, misra_gries_test_equal));
    assert(misra_gries_total(left) == 2000 && misra_gries_candidate_count(left) <= 5);
    assert(misra_gries_error_bound(left) <= misra_gries_total(left) / 6);
    assert(misra_gries_estimate(left, 0, misra_gries_test_equal) > 0);
    assert(misra_gries_estimate(left, 1, misra_gries_test_equal) > 0);
    for value in 0 .. 21 {
        let estimate = misra_gries_estimate(left, value, misra_gries_test_equal);
        assert(estimate <= merged_actual[value]);
        assert(merged_actual[value] - estimate <= misra_gries_error_bound(left));
    }

    var mismatch = MisraGries<i64> {};
    assert(misra_gries_init(mismatch, 4));
    assert(!misra_gries_merge(left, mismatch, misra_gries_test_equal));
    var invalid = MisraGries<i64> {};
    assert(!misra_gries_init(invalid, 0));
    assert(!misra_gries_init(invalid, 1048577));
    var overflow = MisraGries<i64> {};
    assert(misra_gries_init(overflow, 2));
    overflow.total = MISRA_GRIES_MAX_U64;
    assert(!misra_gries_add_n(overflow, 7, 1, misra_gries_test_equal));
    assert(misra_gries_total(overflow) == MISRA_GRIES_MAX_U64 && misra_gries_candidate_count(overflow) == 0);
    misra_gries_clear(sketch);
    assert(misra_gries_candidate_count(sketch) == 0 && misra_gries_total(sketch) == 0 && misra_gries_capacity(sketch) == 5);
    print("Goose Misra-Gries heavy hitters and merge: ok");
}
