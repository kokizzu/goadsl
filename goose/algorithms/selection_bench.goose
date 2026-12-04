import std;
import os;
import .selection;
import .sort_search;

const SELECTION_N: i64 = 32768;
const SELECTION_SAMPLE_NS: i64 = 200000000;

fn selection_bench_less(left: i64, right: i64) -> bool { return left < right; }

fn selection_bench_input() -> i64[>..] {
    var values: i64[>..] = [];
    for index in SELECTION_N { values.push((index * 1103515245 + 12345) % 2147483648); }
    return values;
}

fn selection_bench_run(input: i64[:], values: i64[>..]&, nth: i64, use_selection: bool) -> i64 {
    for index in input.len { values[index] = input[index]; }
    if use_selection { assert(select_nth(values, nth, selection_bench_less)); }
    else { pdq_sort(values, selection_bench_less); }
    return values[nth];
}

fn selection_bench_measure(input: i64[:], values: i64[>..]&, nth: i64, expected: i64, use_selection: bool) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < SELECTION_SAMPLE_NS {
            let start = clock_ns();
            let value = selection_bench_run(input, values, nth, use_selection);
            elapsed += clock_ns() - start;
            assert(value == expected);
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn selection_bench_median(values: i64[3]) -> i64 {
    return values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2]));
}

fn selection_bench_emit(method: u8[:], values: i64[3]) {
    var output: u8[>..] = [];
    for character in method { output.push(character); }
    output.push('\t');
    format(output, selection_bench_median(values)); output.push('\t');
    format(output, min(values[0], min(values[1], values[2]))); output.push('\t');
    format(output, max(values[0], max(values[1], values[2]))); output.push('\n');
    write_stdout(output);
}

fn main() {
    let input = selection_bench_input();
    let nth = SELECTION_N / 2;
    var values: i64[>..] = [];
    for _ in SELECTION_N { values.push(0); }
    let expected = selection_bench_run(input, values, nth, true);
    assert(selection_bench_run(input, values, nth, false) == expected);
    print("method\tmedian_ns_op\tmin_ns_op\tmax_ns_op");
    selection_bench_emit("Goose introselect", selection_bench_measure(input, values, nth, expected, true));
    selection_bench_emit("Goose PDQ-sort baseline", selection_bench_measure(input, values, nth, expected, false));
}
