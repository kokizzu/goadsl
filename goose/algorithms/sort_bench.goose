import std;
import os;
import .sort_search;

const SORT_N: i64 = 4096;
const SORT_SAMPLE_NS: i64 = 200000000;

fn append_text(out: u8[>..]&, text: u8[:]) {
    for index in text.len { out.push(text[index]); }
}

fn append_i64(out: u8[>..]&, value: i64) {
    format(out, value);
}

fn append_u64(out: u8[>..]&, value: u64) {
    format(out, value);
}

fn median3(a: i64, b: i64, c: i64) -> i64 {
    return a + b + c - min(a, min(b, c)) - max(a, max(b, c));
}

fn sort_input(pattern: i64) -> i64[>..] {
    var state: u64 = 20261204;
    var data: i64[>..] = [];
    for _ in SORT_N {
        state += 0x9e3779b97f4a7c15;
        var mixed = state;
        mixed = (mixed ^ (mixed >> 30)) * 0xbf58476d1ce4e5b9;
        mixed = (mixed ^ (mixed >> 27)) * 0x94d049bb133111eb;
        mixed = mixed ^ (mixed >> 31);
        if pattern == 3 { data.push((mixed % 32) as! i64 - 16); }
        else { data.push(mixed as! i64); }
    }
    if pattern == 1 || pattern == 2 {
        pdq_sort(data, less_i64);
        if pattern == 2 {
            var left = 0;
            var right = data.len - 1;
            while left < right {
                swap(data[left], data[right]);
                left += 1;
                right -= 1;
            }
        }
    }
    return data;
}

fn sort_identity_i64(value: i64) -> i64 { return value; }

fn sort_by(algorithm: i64, data: i64[>..]&) {
    if algorithm == 0 { insertion_sort(data, less_i64); }
    else if algorithm == 1 { cocktail_sort(data, less_i64); }
    else if algorithm == 2 { comb_sort(data, less_i64); }
    else if algorithm == 3 { shell_sort(data, less_i64); }
    else if algorithm == 4 { heap_sort(data, less_i64); }
    else if algorithm == 5 { quick_sort(data, less_i64); }
    else if algorithm == 6 { pdq_sort(data, less_i64); }
    else if algorithm == 7 { tim_sort(data, less_i64); }
    else if algorithm == 8 { stable_merge_sort(data, less_i64); }
    else if algorithm == 9 { in_place_merge_sort(data, less_i64); }
    else { radix_sort_i64(data, sort_identity_i64); }
}

fn result_checksum(data: i64[:]) -> u64 {
    var checksum: u64 = 0;
    for value in data { checksum += ((value as! u64) % 1000003); }
    return checksum;
}

fn measure(algorithm: i64, input: i64[:], expected: i64[:], checksum: u64&) -> i64 {
    var data: i64[>..] = [];
    data.resize(input.len, 0);
    for index in input.len { data[index] = input[index]; }
    var elapsed: i64 = 0;
    var operations: i64 = 0;
    while elapsed < SORT_SAMPLE_NS {
        for index in input.len { data[index] = input[index]; }
        let start = clock_ns();
        sort_by(algorithm, data);
        elapsed += clock_ns() - start;
        operations += 1;
    }
    assert(data.len == expected.len);
    for index in expected.len { assert(data[index] == expected[index]); }
    checksum = result_checksum(data);
    return elapsed / operations;
}

fn emit_row(algorithm: u8[:], pattern: u8[:], a: i64, b: i64, c: i64, checksum: u64) {
    var out: u8[>..] = [];
    append_text(out, algorithm);
    out.push('\t');
    append_text(out, pattern);
    out.push('\t');
    append_i64(out, median3(a, b, c));
    out.push('\t');
    append_i64(out, min(a, min(b, c)));
    out.push('\t');
    append_i64(out, max(a, max(b, c)));
    out.push('\t');
    append_u64(out, checksum);
    out.push('\n');
    write_stdout(out);
}

fn main() {
    print("algorithm\tpattern\tmedian_ns_op\tmin_ns_op\tmax_ns_op\tchecksum");
    let algorithms = ["InsertionSort", "CocktailSort", "CombSort", "ShellSort", "HeapSort", "QuickSort", "PDQSort", "TimSort", "StableMergeSort", "InPlaceMergeSort", "RadixSortInt64"];
    let patterns = ["random", "sorted", "reverse", "duplicates"];
    for pattern in patterns.len {
        let input = sort_input(pattern as! i64);
        var expected = copy(input);
        pdq_sort(expected, less_i64);
        let expected_checksum = result_checksum(expected);
        for algorithm in algorithms.len {
            var samples: i64[3] = [0, 0, 0];
            var checksum: u64 = 0;
            for sample in 3 {
                samples[sample] = measure(algorithm as! i64, input, expected, checksum);
                assert(checksum == expected_checksum);
            }
            emit_row(algorithms[algorithm], patterns[pattern], samples[0], samples[1], samples[2], checksum);
        }
    }
}
