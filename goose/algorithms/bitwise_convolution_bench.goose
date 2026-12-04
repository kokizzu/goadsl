import std;
import os;
import .ntt;

const BITWISE_BENCH_SAMPLE_NS: i64 = 200000000;
const BITWISE_BENCH_CHECKSUM_MOD: u64 = 1000000007;

fn bitwise_bench_splitmix64(state: u64&) -> u64 {
    state += 0x9e3779b97f4a7c15;
    var value = state;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn bitwise_bench_inputs(size: i64, left: u32[>..]&, right: u32[>..]&) {
    var state: u64 = 20261208;
    for _ in size {
        left.push((bitwise_bench_splitmix64(state) % NTT998244353_MOD) as! u32);
        right.push((bitwise_bench_splitmix64(state) % NTT998244353_MOD) as! u32);
    }
}

fn bitwise_bench_checksum(values: u32[:]) -> u64 {
    var checksum: u64 = 0;
    for index in values.len {
        checksum = (checksum + ((index + 1) as! u64) * values[index]) % BITWISE_BENCH_CHECKSUM_MOD;
    }
    return checksum;
}

fn bitwise_bench_expected_checksum(size: i64, kind: i64) -> u64 {
    if size == 256 {
        if kind == 0 { return 65629163; }
        if kind == 1 { return 896705339; }
        return 677929412;
    }
    if size == 1024 {
        if kind == 0 { return 406789996; }
        if kind == 1 { return 564429145; }
        return 481093146;
    }
    if kind == 0 { return 56792570; }
    if kind == 1 { return 417886250; }
    return 198763499;
}

fn bitwise_bench_expected_probe(size: i64, kind: i64) -> u32 {
    if size == 256 {
        if kind == 0 { return 197901961; }
        if kind == 1 { return 892101276; }
        return 933669876;
    }
    if size == 1024 {
        if kind == 0 { return 295827621; }
        if kind == 1 { return 242647537; }
        return 188619939;
    }
    if kind == 0 { return 992279831; }
    if kind == 1 { return 737692282; }
    return 506786979;
}

fn bitwise_bench_validate(size: i64, kind: i64, left: u32[:], right: u32[:], result: u32[:]) -> u32 {
    assert(result.len == size);
    if size <= 1024 {
        let expected = bitwise998244353_naive(left, right, kind);
        assert(expected.len == result.len);
        for index in result.len { assert(result[index] == expected[index]); }
    } else {
        var transformed_left: u32[>..] = [];
        var transformed_right: u32[>..] = [];
        var transformed_result: u32[>..] = [];
        for index in size {
            transformed_left.push(left[index]);
            transformed_right.push(right[index]);
            transformed_result.push(result[index]);
        }
        assert(bitwise998244353_transform(transformed_left, kind, false));
        assert(bitwise998244353_transform(transformed_right, kind, false));
        assert(bitwise998244353_transform(transformed_result, kind, false));
        for index in size {
            assert(transformed_result[index] == ntt998244353_multiply(transformed_left[index], transformed_right[index]));
        }
    }
    let checksum = bitwise_bench_checksum(result);
    assert(checksum == bitwise_bench_expected_checksum(size, kind));
    let probe = result[result.len / 2];
    assert(probe == bitwise_bench_expected_probe(size, kind));
    return probe;
}

fn bitwise_bench_measure(size: i64, kind: i64, naive: bool, left: u32[:], right: u32[:], expected_probe: u32) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        var checksum: u64 = 0;
        while elapsed < BITWISE_BENCH_SAMPLE_NS {
            let start = clock_ns();
            var result: u32[>..] = [];
            if naive { result = bitwise998244353_naive(left, right, kind); }
            else { assert(bitwise998244353_convolution(left, right, kind, result)); }
            let duration = clock_ns() - start;
            assert(result.len == size);
            checksum += result[result.len / 2];
            elapsed += duration;
            operations += 1;
        }
        assert(checksum == expected_probe * (operations as! u64));
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn bitwise_bench_median(values: i64[3]) -> i64 {
    return values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2]));
}

fn bitwise_bench_emit(size: i64, kind: u8[:], method: u8[:], values: i64[3], checksum: u64) {
    var output: u8[>..] = [];
    format(output, size); output.push('\t');
    for character in kind { output.push(character); }
    output.push('\t');
    for character in method { output.push(character); }
    output.push('\t');
    format(output, bitwise_bench_median(values)); output.push('\t');
    format(output, min(values[0], min(values[1], values[2]))); output.push('\t');
    format(output, max(values[0], max(values[1], values[2]))); output.push('\t');
    format(output, checksum); output.push('\n');
    write_stdout(output);
}

fn main() {
    print("n\toperation\tmethod\tmedian_ns_op\tmin_ns_op\tmax_ns_op\tchecksum");
    for size in [256, 1024, 32768] {
        var left: u32[>..] = [];
        var right: u32[>..] = [];
        bitwise_bench_inputs(size, left, right);
        for kind in 3 {
            var fast_result: u32[>..] = [];
            assert(bitwise998244353_convolution(left, right, kind, fast_result));
            let probe = bitwise_bench_validate(size, kind, left, right, fast_result);
            let checksum = bitwise_bench_checksum(fast_result);
            if size <= 1024 {
                let naive_result = bitwise998244353_naive(left, right, kind);
                let naive_probe = bitwise_bench_validate(size, kind, left, right, naive_result);
                assert(naive_probe == probe);
                let naive = bitwise_bench_measure(size, kind, true, left, right, probe);
                if kind == 0 { bitwise_bench_emit(size, "XOR", "Naive", naive, checksum); }
                else if kind == 1 { bitwise_bench_emit(size, "OR", "Naive", naive, checksum); }
                else { bitwise_bench_emit(size, "AND", "Naive", naive, checksum); }
            }
            let fast = bitwise_bench_measure(size, kind, false, left, right, probe);
            if kind == 0 { bitwise_bench_emit(size, "XOR", "Fast", fast, checksum); }
            else if kind == 1 { bitwise_bench_emit(size, "OR", "Fast", fast, checksum); }
            else { bitwise_bench_emit(size, "AND", "Fast", fast, checksum); }
        }
    }
}
