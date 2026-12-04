import std;
import os;
import .x_fast_core;
import .y_fast_trie;
import .van_emde_boas;

const ORDERED_SET_BITS: i64 = 12;
const ORDERED_SET_N: i64 = 2048;
const ORDERED_SET_UNIVERSE: i64 = 4096;
const SAMPLE_NS: i64 = 500000000;

fn append_text(out: u8[>..]&, text: u8[:]) {
    for index in text.len { out.push(text[index]); }
}

fn append_tenth(out: u8[>..]&, value: i64) {
    format(out, value / 10);
    out.push('.');
    format(out, value % 10);
}

fn median3(a: i64, b: i64, c: i64) -> i64 {
    return a + b + c - min(a, min(b, c)) - max(a, max(b, c));
}

fn emit_row(set_name: u8[:], metric: u8[:], a: i64, b: i64, c: i64, check: u64) {
    var out: u8[>..] = [];
    append_text(out, "Goose");
    out.push('\t');
    append_text(out, set_name);
    out.push('\t');
    append_text(out, metric);
    out.push('\t');
    append_tenth(out, median3(a, b, c));
    out.push('\t');
    append_tenth(out, min(a, min(b, c)));
    out.push('\t');
    append_tenth(out, max(a, max(b, c)));
    out.push('\t');
    format(out, check);
    out.push('\n');
    write_stdout(out);
}

fn lower_bound(sorted: u64[:], key: u64) -> i64 {
    var low = 0;
    var high = sorted.len;
    while low < high {
        let middle = low + (high - low) / 2;
        if sorted[middle] < key { low = middle + 1; }
        else { high = middle; }
    }
    return low;
}

fn validate_xfast(trie: XFastTrie&, present: bool[:], pred_values: u64[:], pred_exists: bool[:], succ_values: u64[:], succ_exists: bool[:], minimum: u64, maximum: u64) {
    assert(xfast_verify(trie));
    assert(xfast_len(trie) == ORDERED_SET_N as! u64);
    var value: u64 = 0;
    assert(xfast_min(trie, value) && value == minimum);
    assert(xfast_max(trie, value) && value == maximum);
    for query in present.len {
        let key = query as! u64;
        assert(xfast_contains(trie, key) == present[query]);
        var found = xfast_predecessor(trie, key, value);
        assert(found == pred_exists[query]);
        if found { assert(value == pred_values[query]); }
        found = xfast_successor(trie, key, value);
        assert(found == succ_exists[query]);
        if found { assert(value == succ_values[query]); }
    }
    assert(!xfast_contains(trie, ORDERED_SET_UNIVERSE as! u64));
    assert(xfast_predecessor(trie, ORDERED_SET_UNIVERSE as! u64, value) && value == maximum);
    assert(!xfast_successor(trie, ORDERED_SET_UNIVERSE as! u64, value));
}

fn validate_yfast(trie: YFastTrie&, present: bool[:], pred_values: u64[:], pred_exists: bool[:], succ_values: u64[:], succ_exists: bool[:], minimum: u64, maximum: u64) {
    assert(yfast_verify(trie));
    assert(yfast_len(trie) == ORDERED_SET_N as! u64);
    var value: u64 = 0;
    assert(yfast_min(trie, value) && value == minimum);
    assert(yfast_max(trie, value) && value == maximum);
    for query in present.len {
        let key = query as! u64;
        assert(yfast_contains(trie, key) == present[query]);
        var found = yfast_predecessor(trie, key, value);
        assert(found == pred_exists[query]);
        if found { assert(value == pred_values[query]); }
        found = yfast_successor(trie, key, value);
        assert(found == succ_exists[query]);
        if found { assert(value == succ_values[query]); }
    }
    assert(!yfast_contains(trie, ORDERED_SET_UNIVERSE as! u64));
    assert(yfast_predecessor(trie, ORDERED_SET_UNIVERSE as! u64, value) && value == maximum);
    assert(!yfast_successor(trie, ORDERED_SET_UNIVERSE as! u64, value));
}

fn validate_veb(set: VanEmdeBoasSet&, present: bool[:], pred_values: u64[:], pred_exists: bool[:], succ_values: u64[:], succ_exists: bool[:], minimum: u64, maximum: u64) {
    assert(veb_verify_node(set, set.root));
    assert(veb_len(set) == ORDERED_SET_N as! u64);
    var value: u64 = 0;
    assert(veb_min(set, value) && value == minimum);
    assert(veb_max(set, value) && value == maximum);
    for query in present.len {
        let key = query as! u64;
        assert(veb_contains(set, key) == present[query]);
        var found = veb_predecessor(set, key, value);
        assert(found == pred_exists[query]);
        if found { assert(value == pred_values[query]); }
        found = veb_successor(set, key, value);
        assert(found == succ_exists[query]);
        if found { assert(value == succ_values[query]); }
    }
    assert(!veb_contains(set, ORDERED_SET_UNIVERSE as! u64));
    assert(veb_predecessor(set, ORDERED_SET_UNIVERSE as! u64, value) && value == maximum);
    assert(!veb_successor(set, ORDERED_SET_UNIVERSE as! u64, value));
}

fn xfast_batch(trie: XFastTrie&, mode: i64, values: u64[:]) -> u64 {
    var checksum: u64 = 0;
    if mode < 2 {
        for index in values.len { if xfast_contains(trie, values[index]) { checksum += 1; } }
    } else if mode == 2 {
        for index in values.len {
            var value: u64 = 0;
            if xfast_predecessor(trie, values[index], value) { checksum += value + 1; }
        }
    } else {
        for index in values.len {
            var value: u64 = 0;
            if xfast_successor(trie, values[index], value) { checksum += value + 1; }
        }
    }
    return checksum;
}

fn yfast_batch(trie: YFastTrie&, mode: i64, values: u64[:]) -> u64 {
    var checksum: u64 = 0;
    if mode < 2 {
        for index in values.len { if yfast_contains(trie, values[index]) { checksum += 1; } }
    } else if mode == 2 {
        for index in values.len {
            var value: u64 = 0;
            if yfast_predecessor(trie, values[index], value) { checksum += value + 1; }
        }
    } else {
        for index in values.len {
            var value: u64 = 0;
            if yfast_successor(trie, values[index], value) { checksum += value + 1; }
        }
    }
    return checksum;
}

fn veb_batch(set: VanEmdeBoasSet&, mode: i64, values: u64[:]) -> u64 {
    var checksum: u64 = 0;
    if mode < 2 {
        for index in values.len { if veb_contains(set, values[index]) { checksum += 1; } }
    } else if mode == 2 {
        for index in values.len {
            var value: u64 = 0;
            if veb_predecessor(set, values[index], value) { checksum += value + 1; }
        }
    } else {
        for index in values.len {
            var value: u64 = 0;
            if veb_successor(set, values[index], value) { checksum += value + 1; }
        }
    }
    return checksum;
}

fn measure_xfast(trie: XFastTrie&, mode: i64, values: u64[:], checksum_out: u64&, operations_out: i64&) -> i64 {
    let start = clock_ns();
    var operations = 0;
    var checksum: u64 = 0;
    while clock_ns() - start < SAMPLE_NS {
        checksum += xfast_batch(trie, mode, values);
        operations += values.len;
    }
    let elapsed = clock_ns() - start;
    checksum_out = checksum;
    operations_out = operations;
    return (elapsed * 10) / operations;
}

fn measure_yfast(trie: YFastTrie&, mode: i64, values: u64[:], checksum_out: u64&, operations_out: i64&) -> i64 {
    let start = clock_ns();
    var operations = 0;
    var checksum: u64 = 0;
    while clock_ns() - start < SAMPLE_NS {
        checksum += yfast_batch(trie, mode, values);
        operations += values.len;
    }
    let elapsed = clock_ns() - start;
    checksum_out = checksum;
    operations_out = operations;
    return (elapsed * 10) / operations;
}

fn measure_veb(set: VanEmdeBoasSet&, mode: i64, values: u64[:], checksum_out: u64&, operations_out: i64&) -> i64 {
    let start = clock_ns();
    var operations = 0;
    var checksum: u64 = 0;
    while clock_ns() - start < SAMPLE_NS {
        checksum += veb_batch(set, mode, values);
        operations += values.len;
    }
    let elapsed = clock_ns() - start;
    checksum_out = checksum;
    operations_out = operations;
    return (elapsed * 10) / operations;
}

fn measure_xfast_build(keys: u64[:], builds_out: i64&) -> i64 {
    let start = clock_ns();
    var builds = 0;
    while clock_ns() - start < SAMPLE_NS {
        var trie = XFastTrie {};
        assert(xfast_init(trie, ORDERED_SET_BITS));
        for index in keys.len { assert(xfast_insert(trie, keys[index])); }
        assert(xfast_len(trie) == ORDERED_SET_N as! u64);
        builds += 1;
    }
    let elapsed = clock_ns() - start;
    builds_out = builds;
    return (elapsed * 10) / builds;
}

fn measure_yfast_build(keys: u64[:], builds_out: i64&) -> i64 {
    let start = clock_ns();
    var builds = 0;
    while clock_ns() - start < SAMPLE_NS {
        var trie = YFastTrie {};
        assert(yfast_init(trie, ORDERED_SET_BITS, 305419896));
        for index in keys.len { assert(yfast_insert(trie, keys[index])); }
        assert(yfast_len(trie) == ORDERED_SET_N as! u64);
        builds += 1;
    }
    let elapsed = clock_ns() - start;
    builds_out = builds;
    return (elapsed * 10) / builds;
}

fn measure_veb_build(keys: u64[:], builds_out: i64&) -> i64 {
    let start = clock_ns();
    var builds = 0;
    while clock_ns() - start < SAMPLE_NS {
        var set = VanEmdeBoasSet {};
        assert(veb_init(set, ORDERED_SET_BITS));
        for index in keys.len { assert(veb_insert(set, keys[index])); }
        assert(veb_len(set) == ORDERED_SET_N as! u64);
        builds += 1;
    }
    let elapsed = clock_ns() - start;
    builds_out = builds;
    return (elapsed * 10) / builds;
}

fn check_sample(checksum: u64, operations: i64, batch_size: i64, expected: u64) {
    assert(batch_size > 0 && operations >= batch_size);
    assert(checksum == expected * ((operations / batch_size) as! u64));
}

fn report_xfast_metric(trie: XFastTrie&, set_name: u8[:], metric: u8[:], mode: i64, values: u64[:], expected: u64) {
    var checksum: u64 = 0;
    var operations = 0;
    let first = measure_xfast(trie, mode, values, checksum, operations);
    check_sample(checksum, operations, values.len, expected);
    let second = measure_xfast(trie, mode, values, checksum, operations);
    check_sample(checksum, operations, values.len, expected);
    let third = measure_xfast(trie, mode, values, checksum, operations);
    check_sample(checksum, operations, values.len, expected);
    emit_row(set_name, metric, first, second, third, expected);
}

fn report_yfast_metric(trie: YFastTrie&, set_name: u8[:], metric: u8[:], mode: i64, values: u64[:], expected: u64) {
    var checksum: u64 = 0;
    var operations = 0;
    let first = measure_yfast(trie, mode, values, checksum, operations);
    check_sample(checksum, operations, values.len, expected);
    let second = measure_yfast(trie, mode, values, checksum, operations);
    check_sample(checksum, operations, values.len, expected);
    let third = measure_yfast(trie, mode, values, checksum, operations);
    check_sample(checksum, operations, values.len, expected);
    emit_row(set_name, metric, first, second, third, expected);
}

fn report_veb_metric(set: VanEmdeBoasSet&, set_name: u8[:], metric: u8[:], mode: i64, values: u64[:], expected: u64) {
    var checksum: u64 = 0;
    var operations = 0;
    let first = measure_veb(set, mode, values, checksum, operations);
    check_sample(checksum, operations, values.len, expected);
    let second = measure_veb(set, mode, values, checksum, operations);
    check_sample(checksum, operations, values.len, expected);
    let third = measure_veb(set, mode, values, checksum, operations);
    check_sample(checksum, operations, values.len, expected);
    emit_row(set_name, metric, first, second, third, expected);
}

fn main() {
    var keys: u64[2048] = [0; 2048];
    var misses: u64[2048] = [0; 2048];
    var queries: u64[4096] = [0; 4096];
    var present: bool[4096] = [false; 4096];
    var sorted: u64[>..] = [];
    for index in ORDERED_SET_N {
        let key = ((index * 4051) % ORDERED_SET_UNIVERSE) as! u64;
        let slot = key as! i64;
        assert(!present[slot]);
        present[slot] = true;
        keys[index] = key;
    }
    var miss_count = 0;
    for key in ORDERED_SET_UNIVERSE {
        if present[key] { sorted.push(key as! u64); }
        else if miss_count < ORDERED_SET_N { misses[miss_count] = key as! u64; miss_count += 1; }
    }
    assert(sorted.len == ORDERED_SET_N && miss_count == ORDERED_SET_N);
    var pred_values: u64[4096] = [0; 4096];
    var pred_exists: bool[4096] = [false; 4096];
    var succ_values: u64[4096] = [0; 4096];
    var succ_exists: bool[4096] = [false; 4096];
    var pred_sum: u64 = 0;
    var succ_sum: u64 = 0;
    for index in ORDERED_SET_UNIVERSE {
        let key = ((index * 2099 + 37) % ORDERED_SET_UNIVERSE) as! u64;
        queries[index] = key;
        let found = lower_bound(sorted, index as! u64);
        if found > 0 {
            pred_exists[index] = true;
            pred_values[index] = sorted[found - 1];
            pred_sum += pred_values[index] + 1;
        }
        var next = found;
        if found < sorted.len && sorted[found] == (index as! u64) { next += 1; }
        if next < sorted.len {
            succ_exists[index] = true;
            succ_values[index] = sorted[next];
            succ_sum += succ_values[index] + 1;
        }
    }

    var xfast = XFastTrie {};
    assert(xfast_init(xfast, ORDERED_SET_BITS));
    for index in keys.len { assert(xfast_insert(xfast, keys[index])); }
    validate_xfast(xfast, present, pred_values, pred_exists, succ_values, succ_exists, sorted[0], sorted[sorted.len - 1]);

    var yfast = YFastTrie {};
    assert(yfast_init(yfast, ORDERED_SET_BITS, 305419896));
    for index in keys.len { assert(yfast_insert(yfast, keys[index])); }
    validate_yfast(yfast, present, pred_values, pred_exists, succ_values, succ_exists, sorted[0], sorted[sorted.len - 1]);

    var veb = VanEmdeBoasSet {};
    assert(veb_init(veb, ORDERED_SET_BITS));
    for index in keys.len { assert(veb_insert(veb, keys[index])); }
    validate_veb(veb, present, pred_values, pred_exists, succ_values, succ_exists, sorted[0], sorted[sorted.len - 1]);

    var builds = 0;
    var xbuild1 = measure_xfast_build(keys, builds); assert(builds > 0);
    var xbuild2 = measure_xfast_build(keys, builds); assert(builds > 0);
    var xbuild3 = measure_xfast_build(keys, builds); assert(builds > 0);
    emit_row("X-fast", "Build 2,048 (ns/set)", xbuild1, xbuild2, xbuild3, ORDERED_SET_N as! u64);
    var ybuild1 = measure_yfast_build(keys, builds); assert(builds > 0);
    var ybuild2 = measure_yfast_build(keys, builds); assert(builds > 0);
    var ybuild3 = measure_yfast_build(keys, builds); assert(builds > 0);
    emit_row("Y-fast", "Build 2,048 (ns/set)", ybuild1, ybuild2, ybuild3, ORDERED_SET_N as! u64);
    var vbuild1 = measure_veb_build(keys, builds); assert(builds > 0);
    var vbuild2 = measure_veb_build(keys, builds); assert(builds > 0);
    var vbuild3 = measure_veb_build(keys, builds); assert(builds > 0);
    emit_row("van Emde Boas", "Build 2,048 (ns/set)", vbuild1, vbuild2, vbuild3, ORDERED_SET_N as! u64);

    report_xfast_metric(xfast, "X-fast", "Contains hit (ns/op)", 0, keys, ORDERED_SET_N as! u64);
    report_yfast_metric(yfast, "Y-fast", "Contains hit (ns/op)", 0, keys, ORDERED_SET_N as! u64);
    report_veb_metric(veb, "van Emde Boas", "Contains hit (ns/op)", 0, keys, ORDERED_SET_N as! u64);
    report_xfast_metric(xfast, "X-fast", "Contains miss (ns/op)", 1, misses, 0);
    report_yfast_metric(yfast, "Y-fast", "Contains miss (ns/op)", 1, misses, 0);
    report_veb_metric(veb, "van Emde Boas", "Contains miss (ns/op)", 1, misses, 0);
    report_xfast_metric(xfast, "X-fast", "Predecessor (ns/op)", 2, queries, pred_sum);
    report_yfast_metric(yfast, "Y-fast", "Predecessor (ns/op)", 2, queries, pred_sum);
    report_veb_metric(veb, "van Emde Boas", "Predecessor (ns/op)", 2, queries, pred_sum);
    report_xfast_metric(xfast, "X-fast", "Successor (ns/op)", 3, queries, succ_sum);
    report_yfast_metric(yfast, "Y-fast", "Successor (ns/op)", 3, queries, succ_sum);
    report_veb_metric(veb, "van Emde Boas", "Successor (ns/op)", 3, queries, succ_sum);
}
