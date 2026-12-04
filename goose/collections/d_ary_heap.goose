import std;

root struct DAryHeap<T> {
    values: T[>..] = [],
    arity: i64 = 4,
}

fn dary_heap_init<T>(heap: DAryHeap<T>&, arity: i64) -> bool {
    if arity < 2 { return false; }
    heap.values = [];
    heap.arity = arity;
    return true;
}

fn dary_heap_len<T>(heap: DAryHeap<T>&) -> i64 { return heap.values.len; }

fn dary_heap_build<T, F: fn(T, T) -> bool>(heap: DAryHeap<T>&, values: T[:]) -> bool {
    if heap.arity < 2 { return false; }
    heap.values = [];
    for value in values { heap.values.push(value); }
    if heap.values.len < 2 { return true; }
    var parent = (heap.values.len - 2) / heap.arity;
    while parent >= 0 {
        dary_heap_sift_down(heap, parent, F);
        parent -= 1;
    }
    return true;
}

fn dary_heap_push<T, F: fn(T, T) -> bool>(heap: DAryHeap<T>&, value: T) -> bool {
    if heap.arity < 2 { return false; }
    heap.values.push(value);
    var child = heap.values.len - 1;
    while child > 0 {
        let parent = (child - 1) / heap.arity;
        if !F(heap.values[child], heap.values[parent]) { break; }
        swap(heap.values[parent], heap.values[child]);
        child = parent;
    }
    return true;
}

fn dary_heap_peek<T>(heap: DAryHeap<T>&, value_out: T&) -> bool {
    if heap.values.len == 0 { return false; }
    value_out = heap.values[0];
    return true;
}

fn dary_heap_pop<T, F: fn(T, T) -> bool>(heap: DAryHeap<T>&, value_out: T&) -> bool {
    if heap.values.len == 0 { return false; }
    value_out = heap.values[0];
    let last = heap.values.pop();
    if heap.values.len > 0 {
        heap.values[0] = last;
        dary_heap_sift_down(heap, 0, F);
    }
    return true;
}

fn dary_heap_clear<T>(heap: DAryHeap<T>&) {
    heap.values = [];
}

fn dary_heap_sift_down<T, F: fn(T, T) -> bool>(heap: DAryHeap<T>&, start: i64) {
    var parent = start;
    loop {
        let length = heap.values.len;
        if length < 2 || parent > (length - 2) / heap.arity { return; }
        let first_child = parent * heap.arity + 1;
        let child_count = min(heap.arity, length - first_child);
        var best = first_child;
        for offset in 1..child_count {
            let child = first_child + offset;
            if F(heap.values[child], heap.values[best]) { best = child; }
        }
        if !F(heap.values[best], heap.values[parent]) { return; }
        swap(heap.values[parent], heap.values[best]);
        parent = best;
    }
}

fn dary_heap_valid<T, F: fn(T, T) -> bool>(heap: DAryHeap<T>&) -> bool {
    if heap.arity < 2 { return false; }
    for child in 1..heap.values.len {
        let parent = (child - 1) / heap.arity;
        if F(heap.values[child], heap.values[parent]) { return false; }
    }
    return true;
}

fn dary_test_less(left: i64, right: i64) -> bool { return left < right; }
fn dary_test_greater(left: i64, right: i64) -> bool { return left > right; }

fn dary_test_sort(values: i64[>..]&) {
    for index in 1..values.len {
        let value = values[index];
        var insertion = index;
        while insertion > 0 && value < values[insertion - 1] {
            values[insertion] = values[insertion - 1];
            insertion -= 1;
        }
        values[insertion] = value;
    }
}

fn dary_test_input() -> i64[>..] {
    var values: i64[>..] = [];
    for index in 0..513 { values.push(((index * 137) % 257) - 128); }
    values[0] = -128;
    values[1] = -128;
    values[2] = 127;
    return values;
}

fn dary_test_arity(arity: i64, input: i64[:]) {
    var heap = DAryHeap<i64> {};
    assert(dary_heap_init(heap, arity));
    assert(dary_heap_build(heap, input, dary_test_less));
    assert(dary_heap_valid(heap, dary_test_less));
    var minimum: i64 = 0;
    assert(dary_heap_peek(heap, minimum) && minimum == -128);
    assert(dary_heap_push(heap, -129, dary_test_less));
    assert(dary_heap_valid(heap, dary_test_less));

    var expected: i64[>..] = [];
    for value in input { expected.push(value); }
    expected.push(-129);
    dary_test_sort(expected);
    for value in expected {
        var actual: i64 = 0;
        assert(dary_heap_pop(heap, actual, dary_test_less) && actual == value);
    }
    var actual: i64 = 0;
    assert(!dary_heap_pop(heap, actual, dary_test_less));
    assert(dary_heap_len(heap) == 0);
}

fn main() {
    var invalid = DAryHeap<i64> {};
    assert(!dary_heap_init(invalid, 1));
    invalid.arity = 1;
    assert(!dary_heap_build(invalid, [1, 2], dary_test_less));

    let input = dary_test_input();
    for arity in [2, 3, 4, 8, 64] { dary_test_arity(arity, input); }

    var maximum = DAryHeap<i64> {};
    assert(dary_heap_init(maximum, 3));
    for value in [2, 9, 4, 9, -1] { assert(dary_heap_push(maximum, value, dary_test_greater)); }
    for expected in [9, 9, 4, 2, -1] {
        var actual: i64 = 0;
        assert(dary_heap_pop(maximum, actual, dary_test_greater) && actual == expected);
    }

    var cleared = DAryHeap<i64> {};
    assert(dary_heap_init(cleared, 4));
    assert(dary_heap_push(cleared, 1, dary_test_less));
    dary_heap_clear(cleared);
    assert(dary_heap_len(cleared) == 0);
    print("Goose generic d-ary heap build and operations: ok");
}
