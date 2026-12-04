import std;
import os;
import .wavelet_matrix;

const WAVELET_BENCH_SIZE: i64 = 32768;
const WAVELET_BENCH_WINDOW: i64 = 2048;
const WAVELET_BENCH_QUERIES: i64 = 512;
const WAVELET_BENCH_SAMPLE_NS: i64 = 200000000;

struct WaveletBenchQuery {
    start: i64,
    end: i64,
    k: i64,
    lower: i64,
    upper: i64,
}

fn wavelet_bench_splitmix64(state: u64&) -> u64 {
    state += 0x9e3779b97f4a7c15;
    var value = state;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn wavelet_bench_fixture(input: i64[>..]&, queries: WaveletBenchQuery[>..]&) {
    var state: u64 = 20261205;
    for _ in WAVELET_BENCH_SIZE {
        input.push((wavelet_bench_splitmix64(state) & 0xfffff) as! i64);
    }
    for index in WAVELET_BENCH_QUERIES {
        let start = (index * 7919) % (WAVELET_BENCH_SIZE - WAVELET_BENCH_WINDOW + 1);
        let lower = ((index * 104729 + 17) & 0xfffff);
        queries.push(WaveletBenchQuery {
            start: start,
            end: start + WAVELET_BENCH_WINDOW,
            k: (index * 1543) % WAVELET_BENCH_WINDOW,
            lower: lower,
            upper: lower + 1 + (index * 97) % 4096,
        });
    }
}

fn wavelet_bench_measure_kth(matrix: WaveletMatrix<i64>&, queries: WaveletBenchQuery[:], expected_sum: i64) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var batches: i64 = 0;
        while elapsed < WAVELET_BENCH_SAMPLE_NS {
            let start = clock_ns();
            var checksum: i64 = 0;
            for query in queries {
                var value: i64 = 0;
                assert(wavelet_matrix_kth_smallest(matrix, query.start, query.end, query.k, value));
                checksum += value;
            }
            let duration = clock_ns() - start;
            assert(checksum == expected_sum);
            elapsed += duration;
            batches += 1;
        }
        samples[sample] = elapsed / batches / queries.len;
    }
    return samples;
}

fn wavelet_bench_measure_count_less(matrix: WaveletMatrix<i64>&, queries: WaveletBenchQuery[:], expected_sum: i64) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var batches: i64 = 0;
        while elapsed < WAVELET_BENCH_SAMPLE_NS {
            let start = clock_ns();
            var checksum: i64 = 0;
            for query in queries {
                checksum += wavelet_matrix_count_less(matrix, query.start, query.end, query.lower, wavelet_less_i64);
            }
            let duration = clock_ns() - start;
            assert(checksum == expected_sum);
            elapsed += duration;
            batches += 1;
        }
        samples[sample] = elapsed / batches / queries.len;
    }
    return samples;
}

fn wavelet_bench_measure_range_count(matrix: WaveletMatrix<i64>&, queries: WaveletBenchQuery[:], expected_sum: i64) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var batches: i64 = 0;
        while elapsed < WAVELET_BENCH_SAMPLE_NS {
            let start = clock_ns();
            var checksum: i64 = 0;
            for query in queries {
                checksum += wavelet_matrix_range_count(matrix, query.start, query.end, query.lower, query.upper, wavelet_less_i64);
            }
            let duration = clock_ns() - start;
            assert(checksum == expected_sum);
            elapsed += duration;
            batches += 1;
        }
        samples[sample] = elapsed / batches / queries.len;
    }
    return samples;
}

fn wavelet_bench_median(values: i64[3]) -> i64 {
    return values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2]));
}

fn wavelet_bench_emit(name: u8[:], values: i64[3]) {
    var out: u8[>..] = [];
    wavelet_bench_append_text(out, "Goose"); out.push('\t');
    wavelet_bench_append_text(out, name); out.push('\t');
    format(out, wavelet_bench_median(values)); out.push('\t');
    format(out, min(values[0], min(values[1], values[2]))); out.push('\t');
    format(out, max(values[0], max(values[1], values[2]))); out.push('\n');
    write_stdout(out);
}

fn wavelet_bench_append_text(out: u8[>..]&, text: u8[:]) {
    for index in text.len { out.push(text[index]); }
}

fn main() {
    var input: i64[>..] = [];
    var queries: WaveletBenchQuery[>..] = [];
    wavelet_bench_fixture(input, queries);

    var matrix = WaveletMatrix<i64> {};
    assert(wavelet_matrix_init(matrix, input, wavelet_less_i64));

    var kth_sum: i64 = 0;
    var less_sum: i64 = 0;
    var range_sum: i64 = 0;
    for query in queries {
        var values: i64[>..] = [];
        for index in query.start..query.end { values.push(input[index]); }
        let sorted = wavelet_matrix_sort(values, wavelet_less_i64);
        let expected_kth = sorted[query.k];
        var got_kth: i64 = 0;
        assert(wavelet_matrix_kth_smallest(matrix, query.start, query.end, query.k, got_kth));
        assert(got_kth == expected_kth);
        kth_sum += expected_kth;

        var expected_less: i64 = 0;
        var expected_range: i64 = 0;
        for value in values {
            if value < query.lower { expected_less += 1; }
            if value >= query.lower && value < query.upper { expected_range += 1; }
        }
        assert(wavelet_matrix_count_less(matrix, query.start, query.end, query.lower, wavelet_less_i64) == expected_less);
        assert(wavelet_matrix_range_count(matrix, query.start, query.end, query.lower, query.upper, wavelet_less_i64) == expected_range);
        less_sum += expected_less;
        range_sum += expected_range;
    }

    wavelet_bench_emit("KthSmallest", wavelet_bench_measure_kth(matrix, queries, kth_sum));
    wavelet_bench_emit("CountLess", wavelet_bench_measure_count_less(matrix, queries, less_sum));
    wavelet_bench_emit("RangeCount", wavelet_bench_measure_range_count(matrix, queries, range_sum));
}
