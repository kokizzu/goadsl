import std;

const RADIX_HEAP_BUCKET_COUNT: i64 = 65;

struct RadixHeapEntry<T> { key: u64, value: T, next: i64 }
root struct RadixHeap<T> {
    last_key: u64 = 0,
    length: i64 = 0,
    heads: i64[65] = [-1; 65],
    entries: RadixHeapEntry<T>[>..] = [],
    free_entries: i64[>..<] = [],
}

fn radix_heap_bucket(key: u64, last_key: u64) -> i64 {
    var differing = key ^ last_key;
    var width = 0;
    while differing > 0 {
        differing >>= 1;
        width += 1;
    }
    return width;
}

fn radix_heap_len<T>(heap: RadixHeap<T>&) -> i64 { return heap.length; }

fn radix_heap_push<T>(heap: RadixHeap<T>&, key: u64, value: T) -> bool {
    if key < heap.last_key { return false; }
    let bucket = radix_heap_bucket(key, heap.last_key);
    var index = -1;
    if heap.free_entries.len > 0 {
        index = heap.free_entries.pop();
        heap.entries[index] = RadixHeapEntry<T> { key: key, value: value, next: heap.heads[bucket] };
    } else {
        heap.entries.push(RadixHeapEntry<T> { key: key, value: value, next: heap.heads[bucket] });
        index = heap.entries.len - 1;
    }
    heap.heads[bucket] = index;
    heap.length += 1;
    return true;
}

fn radix_heap_refill<T>(heap: RadixHeap<T>&) {
    var bucket = 1;
    while bucket < RADIX_HEAP_BUCKET_COUNT && heap.heads[bucket] < 0 { bucket += 1; }
    assert(bucket < RADIX_HEAP_BUCKET_COUNT);
    var minimum = 18446744073709551615;
    var index = heap.heads[bucket];
    while index >= 0 {
        if heap.entries[index].key < minimum { minimum = heap.entries[index].key; }
        index = heap.entries[index].next;
    }
    heap.last_key = minimum;

    index = heap.heads[bucket];
    heap.heads[bucket] = -1;
    while index >= 0 {
        let next = heap.entries[index].next;
        let next_bucket = radix_heap_bucket(heap.entries[index].key, heap.last_key);
        heap.entries[index].next = heap.heads[next_bucket];
        heap.heads[next_bucket] = index;
        index = next;
    }
}

fn radix_heap_pop<T>(heap: RadixHeap<T>&, key: u64&, value: T&) -> bool {
    if heap.length == 0 { return false; }
    if heap.heads[0] < 0 { radix_heap_refill(heap); }
    let index = heap.heads[0];
    assert(index >= 0);
    heap.heads[0] = heap.entries[index].next;
    key = heap.entries[index].key;
    value = heap.entries[index].value;
    heap.entries[index] = RadixHeapEntry<T> { key: 0, value: default<T>(), next: -1 };
    heap.free_entries.push(index);
    heap.length -= 1;
    return true;
}

fn main() {
    var heap = RadixHeap<i64> {};
    let input: u64[>..] = [9, 0, 5, 5, 127, 128, 1, 3, 3, 18446744073709551615];
    let expected: u64[10] = [0, 1, 3, 3, 5, 5, 9, 127, 128, 18446744073709551615];
    var seen: bool[10] = [false; 10];
    for i in input.len { assert(radix_heap_push(heap, input[i], i)); }
    assert(radix_heap_len(heap) == input.len);
    for i in expected.len {
        var key: u64 = 0;
        var value: i64 = -1;
        assert(radix_heap_pop(heap, key, value));
        assert(key == expected[i]);
        assert(value >= 0 && value < input.len);
        assert(!seen[value]);
        assert(input[value] == key);
        seen[value] = true;
    }
    assert(radix_heap_len(heap) == 0);
    var empty_key: u64 = 0;
    var empty_value: i64 = 0;
    assert(!radix_heap_pop(heap, empty_key, empty_value));

    var monotone = RadixHeap<i64> {};
    assert(radix_heap_push(monotone, 9, 90));
    var last_key: u64 = 0;
    var last_value: i64 = 0;
    assert(radix_heap_pop(monotone, last_key, last_value) && last_key == 9 && last_value == 90);
    assert(!radix_heap_push(monotone, 8, 80));
    assert(radix_heap_len(monotone) == 0);
    assert(radix_heap_push(monotone, 9, 99));
    assert(radix_heap_pop(monotone, last_key, last_value) && last_key == 9 && last_value == 99);
    print("Goose generic radix heap: ok");
}
