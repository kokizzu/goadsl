import std;
import math;

const HYPERLOGLOG_MIN_PRECISION: i64 = 4;
const HYPERLOGLOG_MAX_PRECISION: i64 = 18;

root struct HyperLogLog {
    precision: i64 = 0,
    registers: u8[>..] = [],
}

fn hyperloglog_init(sketch: HyperLogLog&, precision: i64) -> bool {
    if precision < HYPERLOGLOG_MIN_PRECISION || precision > HYPERLOGLOG_MAX_PRECISION { return false; }
    let register_count = (1 as! i64) << precision;
    sketch.precision = precision;
    sketch.registers = [];
    for _ in register_count { sketch.registers.push(0); }
    return true;
}

fn hyperloglog_leading_zeros(value: u64) -> i64 {
    if value == 0 { return 64; }
    var mask = (1 as! u64) << 63;
    var count = 0;
    while value & mask == 0 {
        count += 1;
        mask >>= 1;
    }
    return count;
}

// Add uses the same stable, uniformly distributed 64-bit hash for every sketch operation.
fn hyperloglog_add<T, H: fn(T) -> u64>(sketch: HyperLogLog&, value: T) -> bool {
    if sketch.precision < HYPERLOGLOG_MIN_PRECISION || sketch.registers.len == 0 { return false; }
    let hash = H(value);
    let index = (hash >> (64 - sketch.precision)) as! i64;
    let suffix = hash << sketch.precision;
    var rank = 65 - sketch.precision;
    if suffix != 0 { rank = hyperloglog_leading_zeros(suffix) + 1; }
    if rank > (sketch.registers[index] as! i64) { sketch.registers[index] = rank as! u8; }
    return true;
}

fn hyperloglog_alpha(register_count: i64) -> f64 {
    if register_count == 16 { return 0.673; }
    if register_count == 32 { return 0.697; }
    if register_count == 64 { return 0.709; }
    return 0.7213 / (1.0 + 1.079 / register_count);
}

fn hyperloglog_estimate(sketch: HyperLogLog&) -> f64 {
    if sketch.registers.len == 0 { return 0.0; }
    let register_count = sketch.registers.len;
    let m: f64 = register_count;
    var sum = 0.0;
    var zero_registers = 0;
    for index in register_count {
        let register: f64 = sketch.registers[index];
        sum += 1.0 / pow(2.0, register);
        if register == 0.0 { zero_registers += 1; }
    }
    var estimate = hyperloglog_alpha(register_count) * m * m / sum;
    if estimate <= 2.5 * m && zero_registers > 0 {
        estimate = m * log(m / zero_registers);
    }
    let two_to_64 = 18446744073709551616.0;
    if estimate >= two_to_64 { return two_to_64; }
    if estimate > two_to_64 / 30.0 {
        estimate = -two_to_64 * log(1.0 - estimate / two_to_64);
    }
    return estimate;
}

fn hyperloglog_merge(destination: HyperLogLog&, source: HyperLogLog&) -> bool {
    if destination.precision < HYPERLOGLOG_MIN_PRECISION || destination.precision != source.precision { return false; }
    if destination.registers.len != source.registers.len { return false; }
    for index in destination.registers.len {
        if source.registers[index] > destination.registers[index] { destination.registers[index] = source.registers[index]; }
    }
    return true;
}

fn hyperloglog_clear(sketch: HyperLogLog&) {
    for index in sketch.registers.len { sketch.registers[index] = 0; }
}

fn hyperloglog_precision(sketch: HyperLogLog&) -> i64 { return sketch.precision; }
fn hyperloglog_register_count(sketch: HyperLogLog&) -> i64 { return sketch.registers.len; }
fn hyperloglog_storage_bytes(sketch: HyperLogLog&) -> i64 { return sketch.registers.len; }
fn hyperloglog_standard_error(sketch: HyperLogLog&) -> f64 {
    if sketch.registers.len == 0 { return 0.0; }
    return 1.04 / sqrt(sketch.registers.len as! f64);
}

fn hyperloglog_test_hash(value: i64) -> u64 {
    var hash = (value as! u64) + 0x9e3779b97f4a7c15;
    hash = (hash ^ (hash >> 30)) * 0xbf58476d1ce4e5b9;
    hash = (hash ^ (hash >> 27)) * 0x94d049bb133111eb;
    return hash ^ (hash >> 31);
}

fn main() {
    var sketch = HyperLogLog {};
    assert(hyperloglog_init(sketch, 12));
    assert(hyperloglog_estimate(sketch) == 0.0);
    assert(hyperloglog_register_count(sketch) == 4096 && hyperloglog_storage_bytes(sketch) == 4096);
    assert(abs(hyperloglog_standard_error(sketch) - 1.04 / 64.0) < 0.000000000001);
    for value in 100000 { assert(hyperloglog_add(sketch, value, hyperloglog_test_hash)); }
    let estimate = hyperloglog_estimate(sketch);
    assert(abs(estimate - 100000.0) < 8000.0);
    for value in 100000 { assert(hyperloglog_add(sketch, value, hyperloglog_test_hash)); }
    assert(hyperloglog_estimate(sketch) == estimate);
    hyperloglog_clear(sketch);
    assert(hyperloglog_estimate(sketch) == 0.0 && hyperloglog_precision(sketch) == 12);

    var small = HyperLogLog {};
    assert(hyperloglog_init(small, 12));
    for value in 100 { assert(hyperloglog_add(small, value, hyperloglog_test_hash)); }
    assert(abs(hyperloglog_estimate(small) - 100.0) < 10.0);
    var large = HyperLogLog {};
    assert(hyperloglog_init(large, 12));
    for index in hyperloglog_register_count(large) { large.registers[index] = 50; }
    let raw_large_estimate = hyperloglog_alpha(4096) * 4096.0 * pow(2.0, 50.0);
    assert(hyperloglog_estimate(large) > raw_large_estimate);
    assert(hyperloglog_estimate(large) < 18446744073709551616.0);
    for index in hyperloglog_register_count(large) { large.registers[index] = 53; }
    assert(hyperloglog_estimate(large) == 18446744073709551616.0);

    var left = HyperLogLog {};
    var right = HyperLogLog {};
    assert(hyperloglog_init(left, 12) && hyperloglog_init(right, 12));
    for value in 50000 {
        assert(hyperloglog_add(left, value, hyperloglog_test_hash));
        assert(hyperloglog_add(right, value + 50000, hyperloglog_test_hash));
    }
    assert(hyperloglog_merge(left, right));
    assert(abs(hyperloglog_estimate(left) - 100000.0) < 8000.0);
    var different_precision = HyperLogLog {};
    assert(hyperloglog_init(different_precision, 11));
    assert(!hyperloglog_merge(left, different_precision));
    assert(!hyperloglog_init(sketch, 3) && hyperloglog_precision(sketch) == 12);
    assert(!hyperloglog_init(sketch, 19) && hyperloglog_precision(sketch) == 12);

    var zero = HyperLogLog {};
    assert(!hyperloglog_add(zero, 1, hyperloglog_test_hash));
    assert(hyperloglog_estimate(zero) == 0.0 && hyperloglog_standard_error(zero) == 0.0);
    print("Goose HyperLogLog estimate and merge: ok");
}
