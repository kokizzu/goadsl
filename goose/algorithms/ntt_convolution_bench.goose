import std;
import os;
import .ntt;

const POLYNOMIAL_BENCH_SAMPLE_NS: i64 = 200000000;
const POLYNOMIAL_BENCH_CHECKSUM_MOD: u64 = 1000000007;

fn polynomial_bench_splitmix64(state: u64&) -> u64 {
    state += 0x9e3779b97f4a7c15;
    var value = state;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn polynomial_bench_inputs(size: i64, left: u32[>..]&, right: u32[>..]&) {
    var state: u64 = 20261207;
    for _ in size {
        left.push((polynomial_bench_splitmix64(state) % NTT998244353_MOD) as! u32);
        right.push((polynomial_bench_splitmix64(state) % NTT998244353_MOD) as! u32);
    }
}

fn polynomial_bench_checksum(values: u32[:]) -> u64 {
    var checksum: u64 = 0;
    for index in values.len {
        checksum = (checksum + ((index + 1) as! u64) * values[index]) % POLYNOMIAL_BENCH_CHECKSUM_MOD;
    }
    return checksum;
}

fn polynomial_bench_expected_checksum(size: i64) -> u64 {
    if size == 256 { return 530882615; }
    if size == 2048 { return 412736664; }
    if size == 32768 { return 600465638; }
    return 0;
}

fn polynomial_bench_expected_probe(size: i64) -> u32 {
    if size == 256 { return 495562287; }
    if size == 2048 { return 167628344; }
    if size == 32768 { return 166411440; }
    return 0;
}

fn polynomial_bench_evaluate(values: u32[:], point: u64) -> u64 {
    var result: u64 = 0;
    for index in 0..values.len {
        let degree = values.len - index - 1;
        result = (result * point + values[degree]) % NTT998244353_MOD;
    }
    return result;
}

fn polynomial_bench_validate(size: i64, left: u32[:], right: u32[:], result: u32[:]) -> u32 {
    assert(result.len == 2 * size - 1);
    if size <= 2048 {
        let expected = ntt998244353_schoolbook(left, right);
        assert(expected.len == result.len);
        for index in result.len { assert(result[index] == expected[index]); }
    } else {
        for point_value in [1, 2, 17, 99991] {
            let point = point_value as! u64;
            let left_value = polynomial_bench_evaluate(left, point);
            let right_value = polynomial_bench_evaluate(right, point);
            let result_value = polynomial_bench_evaluate(result, point);
            assert(result_value == left_value * right_value % NTT998244353_MOD);
        }
    }
    return result[result.len / 2];
}

fn polynomial_bench_measure(size: i64, schoolbook: bool, left: u32[:], right: u32[:], expected_probe: u32) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        var checksum: u64 = 0;
        while elapsed < POLYNOMIAL_BENCH_SAMPLE_NS {
            let start = clock_ns();
            var result: u32[>..] = [];
            if schoolbook { result = ntt998244353_schoolbook(left, right); }
            else { assert(ntt998244353_convolution(left, right, result)); }
            let duration = clock_ns() - start;
            assert(result.len == 2 * size - 1);
            checksum += result[result.len / 2];
            elapsed += duration;
            operations += 1;
        }
        assert(checksum == expected_probe * (operations as! u64));
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn polynomial_bench_median(values: i64[3]) -> i64 {
    return values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2]));
}

fn polynomial_bench_emit(size: i64, algorithm: u8[:], values: i64[3], checksum: u64) {
    var output: u8[>..] = [];
    format(output, size); output.push('\t');
    for character in algorithm { output.push(character); }
    output.push('\t');
    format(output, polynomial_bench_median(values)); output.push('\t');
    format(output, min(values[0], min(values[1], values[2]))); output.push('\t');
    format(output, max(values[0], max(values[1], values[2]))); output.push('\t');
    format(output, checksum); output.push('\n');
    write_stdout(output);
}

fn main() {
    print("n\talgorithm\tmedian_ns_op\tmin_ns_op\tmax_ns_op\tchecksum");
    for size in [256, 2048, 32768] {
        var left: u32[>..] = [];
        var right: u32[>..] = [];
        polynomial_bench_inputs(size, left, right);
        var expected: u32[>..] = [];
        assert(ntt998244353_convolution(left, right, expected));
        let probe = polynomial_bench_validate(size, left, right, expected);
        let checksum = polynomial_bench_checksum(expected);
        assert(checksum == polynomial_bench_expected_checksum(size));
        assert(probe == polynomial_bench_expected_probe(size));
        if size <= 2048 {
            let schoolbook = polynomial_bench_measure(size, true, left, right, probe);
            polynomial_bench_emit(size, "Schoolbook", schoolbook, checksum);
        }
        let ntt = polynomial_bench_measure(size, false, left, right, probe);
        polynomial_bench_emit(size, "NTT", ntt, checksum);
    }
}
