import std;
import os;

const ORDERED_MAP_N: i64 = 4096;
const ORDERED_MAP_SAMPLE_NS: i64 = 500000000;
const ORDERED_MAP_EXPECTED: i64 = 58740736;

fn ordered_map_bench_input() -> i64[>..] {
    var keys: i64[>..] = [];
    for index in ORDERED_MAP_N { keys.push((index * 2654435761) % (ORDERED_MAP_N * 2)); }
    return keys;
}

fn ordered_map_bench_measure<F: fn(i64[:]) -> i64>(keys: i64[:], expected: i64) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < ORDERED_MAP_SAMPLE_NS {
            let start = clock_ns();
            let actual = F(keys);
            elapsed += clock_ns() - start;
            assert(actual == expected && actual == ORDERED_MAP_EXPECTED);
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn ordered_map_bench_median(values: i64[3]) -> i64 {
    return values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2]));
}

fn ordered_map_bench_emit(name: u8[:], values: i64[3], print_header: bool) {
    if print_header { print("language\tmap\tmedian_ns_batch\tmin_ns_batch\tmax_ns_batch"); }
    var out: u8[>..] = [];
    for character in "Goose" { out.push(character); }
    out.push('\t');
    for character in name { out.push(character); }
    out.push('\t');
    format(out, ordered_map_bench_median(values)); out.push('\t');
    format(out, min(values[0], min(values[1], values[2]))); out.push('\t');
    format(out, max(values[0], max(values[1], values[2]))); out.push('\n');
    write_stdout(out);
}
