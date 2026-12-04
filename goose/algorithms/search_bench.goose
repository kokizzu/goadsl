import std;
import os;
import .sort_search;

const SEARCH_N: i64 = 1048576;
const SEARCH_QUERY_COUNT: i64 = 4096;
const SEARCH_SAMPLE_NS: i64 = 200000000;

fn append_text(out: u8[>..]&, text: u8[:]) {
    for index in text.len { out.push(text[index]); }
}

fn append_i64(out: u8[>..]&, value: i64) { format(out, value); }

fn median3(a: i64, b: i64, c: i64) -> i64 {
    return a + b + c - min(a, min(b, c)) - max(a, max(b, c));
}

fn make_data(duplicates: bool) -> i64[>..] {
    var data: i64[>..] = [];
    for index in SEARCH_N {
        if duplicates { data.push((index / 4) * 3); }
        else { data.push(index * 3); }
    }
    return data;
}

fn make_queries(data: i64[:], hits: i64[>..]&, misses: i64[>..]&) {
    var state: u64 = 0x534541524348;
    for _ in SEARCH_QUERY_COUNT {
        state += 0x9e3779b97f4a7c15;
        var mixed = state;
        mixed = (mixed ^ (mixed >> 30)) * 0xbf58476d1ce4e5b9;
        mixed = (mixed ^ (mixed >> 27)) * 0x94d049bb133111eb;
        mixed = mixed ^ (mixed >> 31);
        let value = data[(mixed % (SEARCH_N as! u64)) as! i64];
        hits.push(value);
        misses.push(value + 1);
    }
}

fn lower_bound_search(data: i64[:], value: i64) -> i64 {
    let at = lower_bound(data, value, less_i64);
    if at < data.len && data[at] == value { return at; }
    return -1;
}

fn search_by(algorithm: i64, data: i64[:], value: i64) -> i64 {
    if algorithm == 0 { return binary_search(data, value, less_i64); }
    if algorithm == 1 { return lower_bound_search(data, value); }
    if algorithm == 2 { return jump_search(data, value, less_i64); }
    return interpolation_search(data, value);
}

fn validate(algorithm: i64, data: i64[:], queries: i64[:], hit: bool) {
    for value in queries {
        let at = search_by(algorithm, data, value);
        if hit { assert(at >= 0 && at < data.len && data[at] == value); }
        else { assert(at == -1); }
    }
}

fn measure(algorithm: i64, data: i64[:], queries: i64[:], hit: bool, checksum_out: i64&) -> i64 {
    let start = clock_ns();
    var operations: i64 = 0;
    var checksum: i64 = 0;
    while clock_ns() - start < SEARCH_SAMPLE_NS {
        for value in queries {
            checksum += search_by(algorithm, data, value);
            operations += 1;
        }
    }
    let elapsed = clock_ns() - start;
    if hit { assert(checksum >= 0); }
    else { assert(checksum == -operations); }
    checksum_out = checksum;
    return elapsed / operations;
}

fn emit_row(algorithm: u8[:], workload: u8[:], queries: u8[:], a: i64, b: i64, c: i64) {
    var out: u8[>..] = [];
    append_text(out, algorithm);
    out.push('\t');
    append_text(out, workload);
    out.push('\t');
    append_text(out, queries);
    out.push('\t');
    append_i64(out, median3(a, b, c));
    out.push('\t');
    append_i64(out, min(a, min(b, c)));
    out.push('\t');
    append_i64(out, max(a, max(b, c)));
    out.push('\n');
    write_stdout(out);
}

fn benchmark_query_set(algorithm: i64, algorithm_name: u8[:], workload_name: u8[:], data: i64[:], queries: i64[:], query_name: u8[:], hit: bool) {
    validate(algorithm, data, queries, hit);
    var samples: i64[3] = [0, 0, 0];
    var checksum: i64 = 0;
    for sample in 3 { samples[sample] = measure(algorithm, data, queries, hit, checksum); }
    emit_row(algorithm_name, workload_name, query_name, samples[0], samples[1], samples[2]);
}

fn main() {
    print("algorithm\tworkload\tqueries\tmedian_ns_op\tmin_ns_op\tmax_ns_op");
    let algorithms = ["BinarySearch", "LowerBound", "JumpSearch", "InterpolationSearch"];
    let workload_names = ["uniform", "duplicates"];
    for workload in 2 {
        let data = make_data(workload == 1);
        var hits: i64[>..] = [];
        var misses: i64[>..] = [];
        make_queries(data, hits, misses);
        for algorithm in algorithms.len {
            benchmark_query_set(algorithm, algorithms[algorithm], workload_names[workload], data, hits, "hits", true);
            benchmark_query_set(algorithm, algorithms[algorithm], workload_names[workload], data, misses, "misses", false);
        }
    }
}
