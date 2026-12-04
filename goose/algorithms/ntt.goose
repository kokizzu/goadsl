import std;

const NTT998244353_MOD: u64 = 998244353;
const NTT998244353_MAX_LENGTH: i64 = 8388608;

fn ntt998244353_power(base_start: u64, exponent_start: u64) -> u64 {
    var base = base_start;
    var exponent = exponent_start;
    var result: u64 = 1;
    while exponent > 0 {
        if exponent & 1 != 0 { result = result * base % NTT998244353_MOD; }
        base = base * base % NTT998244353_MOD;
        exponent >>= 1;
    }
    return result;
}

fn ntt998244353_multiply(left: u32, right: u32) -> u32 {
    return ((left as! u64 * right) % NTT998244353_MOD) as! u32;
}

fn ntt998244353_transform(values: u32[>..]&, inverse: bool) {
    let length = values.len;
    var reversed = 0;
    for index in 1..length {
        var bit = length / 2;
        while reversed & bit != 0 {
            reversed ^= bit;
            bit /= 2;
        }
        reversed ^= bit;
        if index < reversed { swap(values[index], values[reversed]); }
    }

    var stage_length = 2;
    while stage_length <= length {
        let stage_root = ntt998244353_power(3, (NTT998244353_MOD - 1) / (stage_length as! u64));
        var root = stage_root;
        if inverse { root = ntt998244353_power(stage_root, NTT998244353_MOD - 2); }
        let half = stage_length / 2;
        var start = 0;
        while start < length {
            var factor: u64 = 1;
            for offset in half {
                let even = values[start + offset] as! u64;
                let odd = ntt998244353_multiply(values[start + offset + half], factor as! u32) as! u64;
                var sum = even + odd;
                if sum >= NTT998244353_MOD { sum -= NTT998244353_MOD; }
                var difference = even;
                if difference < odd { difference += NTT998244353_MOD; }
                difference -= odd;
                values[start + offset] = sum as! u32;
                values[start + offset + half] = difference as! u32;
                factor = factor * root % NTT998244353_MOD;
            }
            start += stage_length;
        }
        stage_length *= 2;
    }
    if inverse {
        let inverse_length = ntt998244353_power(length as! u64, NTT998244353_MOD - 2);
        for index in length {
            values[index] = ntt998244353_multiply(values[index], inverse_length as! u32);
        }
    }
}

fn ntt998244353_convolution_fits(left_length: i64, right_length: i64) -> bool {
    if left_length < 0 || right_length < 0 { return false; }
    if left_length == 0 || right_length == 0 { return true; }
    if left_length > NTT998244353_MAX_LENGTH || right_length > NTT998244353_MAX_LENGTH { return false; }
    return left_length <= NTT998244353_MAX_LENGTH - right_length + 1;
}

// Returns the linear convolution modulo 998244353. Inputs are reduced modulo
// the prime; an empty input produces an empty output. The maximum output length
// is 2^23, the largest radix-2 transform supported by this modulus.
fn ntt998244353_convolution(left: u32[:], right: u32[:], output: u32[>..]&) -> bool {
    output = [];
    if !ntt998244353_convolution_fits(left.len, right.len) { return false; }
    if left.len == 0 || right.len == 0 { return true; }
    let result_length = left.len + right.len - 1;
    var transform_length = 1;
    while transform_length < result_length { transform_length *= 2; }

    var a: u32[>..] = [];
    var b: u32[>..] = [];
    for _ in transform_length { a.push(0); b.push(0); }
    for index in left.len { a[index] = (left[index] % NTT998244353_MOD) as! u32; }
    for index in right.len { b[index] = (right[index] % NTT998244353_MOD) as! u32; }
    ntt998244353_transform(a, false);
    ntt998244353_transform(b, false);
    for index in transform_length { a[index] = ntt998244353_multiply(a[index], b[index]); }
    ntt998244353_transform(a, true);
    for index in result_length { output.push(a[index]); }
    return true;
}

fn ntt998244353_schoolbook(left: u32[:], right: u32[:]) -> u32[>..] {
    var result: u32[>..] = [];
    if left.len == 0 || right.len == 0 { return result; }
    for _ in (left.len + right.len - 1) { result.push(0); }
    for left_index in left.len {
        for right_index in right.len {
            let a = left[left_index] % NTT998244353_MOD;
            let b = right[right_index] % NTT998244353_MOD;
            let position = left_index + right_index;
            result[position] = ((result[position] + a * b) % NTT998244353_MOD) as! u32;
        }
    }
    return result;
}

fn ntt998244353_check(left: u32[:], right: u32[:]) {
    var got: u32[>..] = [];
    assert(ntt998244353_convolution(left, right, got));
    let want = ntt998244353_schoolbook(left, right);
    assert(got.len == want.len);
    for index in want.len { assert(got[index] == want[index]); }
}

fn ntt998244353_test_random(state: u64&) -> u64 {
    state += 0x9e3779b97f4a7c15;
    var value = state;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn main() {
    let left: u32[>..] = [1, 2, 3];
    let right: u32[>..] = [4, 5];
    let expected: u32[>..] = [4, 13, 22, 15];
    var got: u32[>..] = [];
    assert(ntt998244353_convolution(left, right, got) && got.len == expected.len);
    for index in expected.len { assert(got[index] == expected[index]); }
    ntt998244353_check(left, right);

    let edge_left: u32[>..] = [998244352, 998244354, 4294967295];
    let edge_right: u32[>..] = [2, 0, 998244353];
    ntt998244353_check(edge_left, edge_right);
    let empty: u32[>..] = [];
    ntt998244353_check(empty, right);
    assert(ntt998244353_convolution_fits(4194304, 4194304));
    assert(!ntt998244353_convolution_fits(8388608, 2));
    assert(!ntt998244353_convolution_fits(-1, 2));

    var round_trip: u32[>..] = [0, 1, 2, 3, 4, 5, 998244352, 17];
    let original = copy(round_trip);
    ntt998244353_transform(round_trip, false);
    ntt998244353_transform(round_trip, true);
    for index in original.len { assert(round_trip[index] == original[index]); }

    var state: u64 = 20261204;
    for trial in 300 {
        let left_length = (ntt998244353_test_random(state) % 80) as! i64;
        let right_length = (ntt998244353_test_random(state) % 80) as! i64;
        var a: u32[>..] = [];
        var b: u32[>..] = [];
        for _ in left_length { a.push(ntt998244353_test_random(state) as! u32); }
        for _ in right_length { b.push(ntt998244353_test_random(state) as! u32); }
        ntt998244353_check(a, b);
    }
    print("Goose NTT convolution modulo 998244353: ok");
}
