import std;
import os;
import .collections;
import .d_ary_heap;
import .min_max_heap;
import .pairing_heap;
import .fibonacci_heap;

const PRIORITY_QUEUE_N: i64 = 16384;
const PRIORITY_QUEUE_SAMPLE_NS: i64 = 200000000;

fn priority_queue_less(left: i64, right: i64) -> bool { return left < right; }

fn priority_queue_splitmix(state: u64&) -> u64 {
    state += 0x9e3779b97f4a7c15;
    var value = state;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn priority_queue_input() -> i64[>..] {
    var values: i64[>..] = [];
    var state: u64 = 20261205;
    for _ in PRIORITY_QUEUE_N {
        values.push((priority_queue_splitmix(state) & 0x7fffffffffffffff) as! i64);
    }
    return values;
}

fn priority_queue_expected(input: i64[:]) -> i64[>..] {
    var heap = Heap<i64> { .. };
    var expected: i64[>..] = [];
    for value in input { binary_heap_push(heap, value, priority_queue_less); }
    while heap.values.len > 0 { expected.push(binary_heap_pop(heap, priority_queue_less)); }
    return expected;
}

fn priority_queue_equal(actual: i64[:], expected: i64[:]) -> bool {
    if actual.len != expected.len { return false; }
    for index in expected.len { if actual[index] != expected[index] { return false; } }
    return true;
}

fn priority_queue_run_binary(input: i64[:], output: i64[>..]&) {
    var heap = Heap<i64> { .. };
    for value in input { binary_heap_push(heap, value, priority_queue_less); }
    for index in output.len { output[index] = binary_heap_pop(heap, priority_queue_less); }
    assert(heap.values.len == 0);
}

fn priority_queue_run_4ary(input: i64[:], output: i64[>..]&) {
    var heap = DAryHeap<i64> {};
    assert(dary_heap_init(heap, 4));
    for value in input { assert(dary_heap_push(heap, value, priority_queue_less)); }
    for index in output.len { assert(dary_heap_pop(heap, output[index], priority_queue_less)); }
    assert(dary_heap_len(heap) == 0);
}

fn priority_queue_run_minmax(input: i64[:], output: i64[>..]&) {
    var heap = MinMaxHeap<i64> {};
    minmax_heap_init(heap);
    for value in input { assert(minmax_heap_push(heap, value, priority_queue_less)); }
    for index in output.len { assert(minmax_heap_pop_min(heap, output[index], priority_queue_less)); }
    assert(minmax_heap_len(heap) == 0);
}

fn priority_queue_run_pairing(input: i64[:], output: i64[>..]&) {
    var heap = PairingHeap<i64> {};
    pairing_heap_init(heap);
    for value in input { pairing_heap_push(heap, value, priority_queue_less); }
    for index in output.len { assert(pairing_heap_pop(heap, output[index], priority_queue_less)); }
    assert(pairing_heap_len(heap) == 0);
}

fn priority_queue_run_fibonacci(input: i64[:], output: i64[>..]&) {
    var heap = FibonacciHeap<i64> {};
    fibonacci_heap_init(heap);
    for value in input { fibonacci_heap_push(heap, value, priority_queue_less); }
    for index in output.len { assert(fibonacci_heap_pop(heap, output[index], priority_queue_less)); }
    assert(fibonacci_heap_len(heap) == 0);
}

fn priority_queue_median(values: i64[3]) -> i64 {
    return values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2]));
}

fn priority_queue_emit(name: u8[:], values: i64[3]) {
    var out: u8[>..] = [];
    append_text(out, "Goose"); out.push('\t');
    append_text(out, name); out.push('\t');
    format(out, priority_queue_median(values)); out.push('\t');
    format(out, min(values[0], min(values[1], values[2]))); out.push('\t');
    format(out, max(values[0], max(values[1], values[2]))); out.push('\n');
    write_stdout(out);
}

fn append_text(out: u8[>..]&, text: u8[:]) {
    for index in text.len { out.push(text[index]); }
}

fn priority_queue_measure_binary(input: i64[:], expected: i64[:]) -> i64[3] {
    var output: i64[>..] = [];
    output.resize(PRIORITY_QUEUE_N, 0);
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < PRIORITY_QUEUE_SAMPLE_NS {
            let start = clock_ns();
            priority_queue_run_binary(input, output);
            elapsed += clock_ns() - start;
            assert(priority_queue_equal(output, expected));
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn priority_queue_measure_minmax(input: i64[:], expected: i64[:]) -> i64[3] {
    var output: i64[>..] = [];
    output.resize(PRIORITY_QUEUE_N, 0);
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < PRIORITY_QUEUE_SAMPLE_NS {
            let start = clock_ns();
            priority_queue_run_minmax(input, output);
            elapsed += clock_ns() - start;
            assert(priority_queue_equal(output, expected));
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn priority_queue_measure_4ary(input: i64[:], expected: i64[:]) -> i64[3] {
    var output: i64[>..] = [];
    output.resize(PRIORITY_QUEUE_N, 0);
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < PRIORITY_QUEUE_SAMPLE_NS {
            let start = clock_ns();
            priority_queue_run_4ary(input, output);
            elapsed += clock_ns() - start;
            assert(priority_queue_equal(output, expected));
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn priority_queue_measure_pairing(input: i64[:], expected: i64[:]) -> i64[3] {
    var output: i64[>..] = [];
    output.resize(PRIORITY_QUEUE_N, 0);
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < PRIORITY_QUEUE_SAMPLE_NS {
            let start = clock_ns();
            priority_queue_run_pairing(input, output);
            elapsed += clock_ns() - start;
            assert(priority_queue_equal(output, expected));
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn priority_queue_measure_fibonacci(input: i64[:], expected: i64[:]) -> i64[3] {
    var output: i64[>..] = [];
    output.resize(PRIORITY_QUEUE_N, 0);
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < PRIORITY_QUEUE_SAMPLE_NS {
            let start = clock_ns();
            priority_queue_run_fibonacci(input, output);
            elapsed += clock_ns() - start;
            assert(priority_queue_equal(output, expected));
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn main() {
    let input = priority_queue_input();
    let expected = priority_queue_expected(input);
    let binary = priority_queue_measure_binary(input, expected);
    let four_ary = priority_queue_measure_4ary(input, expected);
    let minmax = priority_queue_measure_minmax(input, expected);
    let pairing = priority_queue_measure_pairing(input, expected);
    let fibonacci = priority_queue_measure_fibonacci(input, expected);
    print("language\theap\tmedian_ns_insert_drain\tmin_ns_insert_drain\tmax_ns_insert_drain");
    priority_queue_emit("Binary heap", binary);
    priority_queue_emit("4-ary heap", four_ary);
    priority_queue_emit("Min-max heap", minmax);
    priority_queue_emit("Pairing heap", pairing);
    priority_queue_emit("Fibonacci heap", fibonacci);
}
