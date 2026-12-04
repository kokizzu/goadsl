import std;
import os;
import .suffix_array;

const SUFFIX_ARRAY_N: i64 = 262144;
const SUFFIX_ARRAY_SAMPLE_NS: i64 = 200000000;

fn suffix_array_bench_input() -> u8[>..] {
    var text: u8[>..] = [];
    var state: u64 = 20261204;
    for _ in SUFFIX_ARRAY_N {
        state += 0x9e3779b97f4a7c15;
        var value = state;
        value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
        value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
        text.push(((value ^ (value >> 31)) >> 56) as! u8);
    }
    return text;
}

fn suffix_array_bench_equal(actual: SuffixArray&, expected: SuffixArray&) -> bool {
    if actual.length != expected.length { return false; }
    for rank in expected.length {
        if actual.suffixes[rank] != expected.suffixes[rank] || actual.lcp[rank] != expected.lcp[rank] { return false; }
    }
    return true;
}

fn suffix_array_bench_measure(input: u8[:], expected: SuffixArray&, use_sais: bool) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < SUFFIX_ARRAY_SAMPLE_NS {
            var index = SuffixArray {};
            let start = clock_ns();
            if use_sais { assert(suffix_array_init(index, input)); }
            else { assert(suffix_array_init_doubling(index, input)); }
            elapsed += clock_ns() - start;
            assert(suffix_array_bench_equal(index, expected));
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn suffix_array_bench_median(values: i64[3]) -> i64 {
    return values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2]));
}

fn suffix_array_bench_emit(method: u8[:], values: i64[3]) {
    var output: u8[>..] = [];
    for character in method { output.push(character); }
    output.push('\t');
    format(output, suffix_array_bench_median(values)); output.push('\t');
    format(output, min(values[0], min(values[1], values[2]))); output.push('\t');
    format(output, max(values[0], max(values[1], values[2]))); output.push('\n');
    write_stdout(output);
}

fn main() {
    let input = suffix_array_bench_input();
    var expected = SuffixArray {};
    assert(suffix_array_init(expected, input));
    var doubling = SuffixArray {};
    assert(suffix_array_init_doubling(doubling, input));
    assert(suffix_array_bench_equal(expected, doubling));
    print("method\tmedian_ns_op\tmin_ns_op\tmax_ns_op");
    suffix_array_bench_emit("Goose SA-IS", suffix_array_bench_measure(input, expected, true));
    suffix_array_bench_emit("Goose prefix doubling", suffix_array_bench_measure(input, expected, false));
}
