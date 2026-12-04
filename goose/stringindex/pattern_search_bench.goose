import std;
import os;
import .kmp;
import .boyer_moore;

const PATTERN_SEARCH_RANDOM_N: i64 = 262144;
const PATTERN_SEARCH_PERIODIC_N: i64 = 32768;
const PATTERN_SEARCH_SAMPLE_NS: i64 = 200000000;

fn pattern_search_random_text() -> u8[>..] {
    var text: u8[>..] = [];
    var state: u64 = 20261205;
    for _ in PATTERN_SEARCH_RANDOM_N {
        state += 0x9e3779b97f4a7c15;
        var value = state;
        value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
        value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
        text.push(((value ^ (value >> 31)) >> 56) as! u8);
    }
    return text;
}

fn pattern_search_equal(actual: i64[:], expected: i64[:]) -> bool {
    if actual.len != expected.len { return false; }
    for index in actual.len {
        if actual[index] != expected[index] { return false; }
    }
    return true;
}

fn pattern_search_measure_kmp(text: u8[:], pattern: u8[:], expected: i64[:]) -> i64[3] {
    var matcher = KMP {};
    kmp_init(matcher, pattern);
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < PATTERN_SEARCH_SAMPLE_NS {
            let start = clock_ns();
            let actual = kmp_find_all(matcher, text);
            elapsed += clock_ns() - start;
            assert(pattern_search_equal(actual, expected));
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn pattern_search_measure_boyer_moore(text: u8[:], pattern: u8[:], expected: i64[:]) -> i64[3] {
    var matcher = BoyerMoore {};
    boyer_moore_init(matcher, pattern);
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < PATTERN_SEARCH_SAMPLE_NS {
            let start = clock_ns();
            let actual = boyer_moore_find_all(matcher, text);
            elapsed += clock_ns() - start;
            assert(pattern_search_equal(actual, expected));
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn pattern_search_median(values: i64[3]) -> i64 {
    return values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2]));
}

fn pattern_search_emit(fixture: u8[:], method: u8[:], values: i64[3]) {
    var output: u8[>..] = [];
    for character in fixture { output.push(character); }
    output.push('\t');
    for character in method { output.push(character); }
    output.push('\t');
    format(output, pattern_search_median(values)); output.push('\t');
    format(output, min(values[0], min(values[1], values[2]))); output.push('\t');
    format(output, max(values[0], max(values[1], values[2]))); output.push('\n');
    write_stdout(output);
}

fn pattern_search_bench_case(fixture: u8[:], text: u8[:], pattern: u8[:], expected: i64[:]) {
    var kmp = KMP {};
    kmp_init(kmp, pattern);
    assert(pattern_search_equal(kmp_find_all(kmp, text), expected));
    var boyer_moore = BoyerMoore {};
    boyer_moore_init(boyer_moore, pattern);
    assert(pattern_search_equal(boyer_moore_find_all(boyer_moore, text), expected));
    pattern_search_emit(fixture, "KMP", pattern_search_measure_kmp(text, pattern, expected));
    pattern_search_emit(fixture, "Boyer-Moore", pattern_search_measure_boyer_moore(text, pattern, expected));
}

fn main() {
    var random_text = pattern_search_random_text();
    let random_pattern: u8[>..] = [103, 111, 97, 100, 115, 108, 45, 115, 101, 97, 114, 99, 104, 45, 104, 105, 116];
    var random_expected: i64[>..] = [65536, 196608];
    for index in random_pattern.len {
        random_text[65536 + index] = random_pattern[index];
        random_text[196608 + index] = random_pattern[index];
    }

    var periodic_text: u8[>..] = [];
    for _ in PATTERN_SEARCH_PERIODIC_N { periodic_text.push(97); }
    var periodic_pattern: u8[>..] = [];
    for _ in 64 { periodic_pattern.push(97); }
    var periodic_expected: i64[>..] = [];
    for start in PATTERN_SEARCH_PERIODIC_N - periodic_pattern.len + 1 { periodic_expected.push(start); }

    print("fixture\tmethod\tmedian_ns_op\tmin_ns_op\tmax_ns_op");
    pattern_search_bench_case("Random_bytes_N=262144_M=17", random_text, random_pattern, random_expected);
    pattern_search_bench_case("Periodic_overlapping_N=32768_M=64", periodic_text, periodic_pattern, periodic_expected);
}
