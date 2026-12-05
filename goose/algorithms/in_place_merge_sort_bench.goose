import std;
import os;
import .sort_search;

const MERGE_BENCH_SAMPLE_NS: i64 = 10000000;

fn merge_bench_append_text(output: u8[>..]&, text: u8[:]) {
    for index in text.len { output.push(text[index]); }
}

fn merge_bench_append_i64(output: u8[>..]&, value: i64) {
    format(output, value);
}

fn merge_bench_next(state: u64&) -> u64 {
    state += 0x9e3779b97f4a7c15;
    var value = state;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn merge_bench_input(size: i64, pattern: i64) -> i64[>..] {
    var state: u64 = 20261205;
    var values: i64[>..] = [];
    if pattern == 1 || pattern == 2 || pattern == 3 {
        for index in size {
            if pattern == 2 { values.push(size - index); }
            else { values.push(index); }
        }
        if pattern == 3 {
            var swaps = size / 100;
            if swaps == 0 { swaps = 1; }
            for _ in swaps {
                let left = (merge_bench_next(state) % (size as! u64)) as! i64;
                let right = (merge_bench_next(state) % (size as! u64)) as! i64;
                swap(values[left], values[right]);
            }
        }
    } else if pattern == 6 {
        let first_run = (size + 1) / 2;
        for index in size {
            if index < first_run { values.push(index * 2); }
            else { values.push((index - first_run) * 2 + 1); }
        }
    } else {
        for _ in size {
            let mixed = merge_bench_next(state);
            if pattern == 4 { values.push((mixed % 32) as! i64); }
            else if pattern == 5 { values.push(7); }
            else { values.push((mixed >> 1) as! i64); }
        }
    }
    return values;
}

fn merge_bench_threshold(method: i64) -> i64 {
    if method == 0 { return 0; }
    if method == 1 { return 8; }
    if method == 2 { return 16; }
    if method == 3 { return 32; }
    if method == 4 { return 64; }
    if method == 5 { return 128; }
    if method == 6 { return 256; }
    if method == 7 { return 512; }
    return 2147483647;
}

fn merge_bench_symmetric_threshold(method: i64) -> i64 {
    if method == 10 { return 0; }
    if method == 11 { return 8; }
    if method == 12 { return 16; }
    if method == 13 { return 32; }
    if method == 14 { return 64; }
    if method == 15 { return 128; }
    if method == 16 { return 256; }
    return 512;
}

fn merge_bench_sort(method: i64, values: i64[>..]&) {
    if method == 9 { stable_merge_sort(values, less_i64); }
    else if method >= 10 { in_place_merge_symmetric_sort_with_threshold(values, merge_bench_symmetric_threshold(method), less_i64); }
    else { in_place_merge_sort_with_threshold(values, merge_bench_threshold(method), less_i64); }
}

fn merge_bench_measure(method: i64, input: i64[:], expected: i64[:]) -> i64[3] {
    var values: i64[>..] = [];
    values.resize(input.len, 0);
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < MERGE_BENCH_SAMPLE_NS {
            for index in input.len { values[index] = input[index]; }
            let start = clock_ns();
            merge_bench_sort(method, values);
            elapsed += clock_ns() - start;
            operations += 1;
        }
        assert(operations > 0);
        assert(values.len == expected.len);
        for index in expected.len { assert(values[index] == expected[index]); }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn merge_bench_median3(values: i64[3]) -> i64 {
    return values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2]));
}

fn merge_bench_emit(method: u8[:], pattern: u8[:], size: i64, samples: i64[3]) {
    var output: u8[>..] = [];
    merge_bench_append_text(output, method); output.push('\t');
    merge_bench_append_i64(output, size); output.push('\t');
    merge_bench_append_text(output, pattern); output.push('\t');
    merge_bench_append_i64(output, merge_bench_median3(samples)); output.push('\t');
    merge_bench_append_i64(output, min(samples[0], min(samples[1], samples[2]))); output.push('\t');
    merge_bench_append_i64(output, max(samples[0], max(samples[1], samples[2]))); output.push('\n');
    write_stdout(output);
}

fn main() {
    let sizes: i64[7] = [16, 32, 128, 1024, 10000, 100000, 1000000];
    let pattern_names = ["random", "ascending", "descending", "nearly-sorted", "duplicate-heavy", "all-identical", "two-interleaved-runs"];
    let method_names = ["OriginalRotation", "Hybrid8", "Hybrid16", "Hybrid32", "Hybrid64", "Hybrid128", "Hybrid256", "Hybrid512", "PureInsertion", "StableMergeSort", "SymMerge0", "SymMerge8", "SymMerge16", "SymMerge32", "SymMerge64", "SymMerge128", "SymMerge256", "SymMerge512"];
    print("algorithm\tN\tdistribution\tmedian_ns_op\tmin_ns_op\tmax_ns_op");
    for size_index in sizes.len {
        let size = sizes[size_index];
        for pattern in pattern_names.len {
            let input = merge_bench_input(size, pattern);
            var expected = copy(input);
            stable_merge_sort(expected, less_i64);
            for method in method_names.len {
                if method == 8 && size > 128 { continue; }
                let samples = merge_bench_measure(method, input, expected);
                merge_bench_emit(method_names[method], pattern_names[pattern], size, samples);
            }
        }
    }
}
