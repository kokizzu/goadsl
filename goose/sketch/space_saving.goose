import std;

const SPACE_SAVING_MAX_CANDIDATES: i64 = 65536;
const SPACE_SAVING_MAX_U64: u64 = 18446744073709551615;

struct SpaceSavingEntry<T> { value: T, count: u64, error_bound: u64 }
struct SpaceSavingCounter<T> {
    value: T,
    hash: u64,
    count: u64,
    error_bound: u64,
    heap_position: i64,
}
struct SpaceSavingSlot { hash: u64, index: i64, distance: i64, used: bool }
root struct SpaceSaving<T> {
    capacity: i64 = 0,
    active: i64 = 0,
    total: u64 = 0,
    counters: SpaceSavingCounter<T>[>..] = [],
    heap: i64[>..] = [],
    index: SpaceSavingSlot[>..] = [],
}

fn space_saving_table_capacity(capacity: i64) -> i64 {
    var result = 8;
    while result < capacity * 2 { result *= 2; }
    return result;
}

fn space_saving_init<T>(sketch: SpaceSaving<T>&, capacity: i64) -> bool {
    if capacity < 1 || capacity > SPACE_SAVING_MAX_CANDIDATES { return false; }
    var counters: SpaceSavingCounter<T>[>..] = [];
    for _ in capacity { counters.push(default<SpaceSavingCounter<T>>()); }
    var index: SpaceSavingSlot[>..] = [];
    for _ in space_saving_table_capacity(capacity) { index.push(default<SpaceSavingSlot>()); }
    sketch.capacity = capacity;
    sketch.active = 0;
    sketch.total = 0;
    sketch.counters = copy(counters);
    sketch.heap = [];
    sketch.index = copy(index);
    return true;
}

fn space_saving_find<T, E: fn(T, T) -> bool>(sketch: SpaceSaving<T>&, hash: u64, value: T) -> i64 {
    if sketch.index.len == 0 { return -1; }
    let mask = sketch.index.len - 1;
    var position = (hash % (sketch.index.len as! u64)) as! i64;
    var distance = 0;
    while sketch.index[position].used && sketch.index[position].distance >= distance {
        let slot = sketch.index[position];
        if slot.hash == hash && E(sketch.counters[slot.index].value, value) { return slot.index; }
        position = (position + 1) & mask;
        distance += 1;
    }
    return -1;
}

fn space_saving_find_slot<T, E: fn(T, T) -> bool>(sketch: SpaceSaving<T>&, hash: u64, value: T) -> i64 {
    if sketch.index.len == 0 { return -1; }
    let mask = sketch.index.len - 1;
    var position = (hash % (sketch.index.len as! u64)) as! i64;
    var distance = 0;
    while sketch.index[position].used && sketch.index[position].distance >= distance {
        let slot = sketch.index[position];
        if slot.hash == hash && E(sketch.counters[slot.index].value, value) { return position; }
        position = (position + 1) & mask;
        distance += 1;
    }
    return -1;
}

fn space_saving_index_insert<T>(sketch: SpaceSaving<T>&, hash: u64, index: i64) {
    let mask = sketch.index.len - 1;
    var position = (hash % (sketch.index.len as! u64)) as! i64;
    var candidate = SpaceSavingSlot { hash: hash, index: index, distance: 0, used: true };
    loop {
        if !sketch.index[position].used {
            sketch.index[position] .= candidate;
            return;
        }
        if sketch.index[position].distance < candidate.distance { swap(sketch.index[position], candidate); }
        position = (position + 1) & mask;
        candidate.distance += 1;
    }
}

fn space_saving_index_delete<T, E: fn(T, T) -> bool>(sketch: SpaceSaving<T>&, hash: u64, value: T) {
    var position = space_saving_find_slot(sketch, hash, value, E);
    if position < 0 { return; }
    let mask = sketch.index.len - 1;
    var next = (position + 1) & mask;
    while sketch.index[next].used && sketch.index[next].distance > 0 {
        sketch.index[position] .= sketch.index[next];
        sketch.index[position].distance -= 1;
        position = next;
        next = (next + 1) & mask;
    }
    sketch.index[position] = default<SpaceSavingSlot>();
}

fn space_saving_less<T>(sketch: SpaceSaving<T>&, left: i64, right: i64) -> bool {
    let left_count = sketch.counters[left].count;
    let right_count = sketch.counters[right].count;
    if left_count != right_count { return left_count < right_count; }
    return left > right;
}

fn space_saving_heap_swap<T>(sketch: SpaceSaving<T>&, left: i64, right: i64) {
    swap(sketch.heap[left], sketch.heap[right]);
    sketch.counters[sketch.heap[left]].heap_position = left;
    sketch.counters[sketch.heap[right]].heap_position = right;
}

fn space_saving_sift_up<T>(sketch: SpaceSaving<T>&, position: i64) {
    var current = position;
    while current > 0 {
        let parent = (current - 1) / 2;
        if !space_saving_less(sketch, sketch.heap[current], sketch.heap[parent]) { return; }
        space_saving_heap_swap(sketch, current, parent);
        current = parent;
    }
}

fn space_saving_sift_down<T>(sketch: SpaceSaving<T>&, position: i64) {
    var current = position;
    loop {
        let left = current * 2 + 1;
        if left >= sketch.heap.len { return; }
        var smallest = left;
        let right = left + 1;
        if right < sketch.heap.len && space_saving_less(sketch, sketch.heap[right], sketch.heap[left]) { smallest = right; }
        if !space_saving_less(sketch, sketch.heap[smallest], sketch.heap[current]) { return; }
        space_saving_heap_swap(sketch, current, smallest);
        current = smallest;
    }
}

fn space_saving_add_n<T, H: fn(T) -> u64, E: fn(T, T) -> bool>(sketch: SpaceSaving<T>&, value: T, count: u64) -> bool {
    if sketch.capacity <= 0 || sketch.index.len == 0 { return false; }
    if count == 0 { return true; }
    if SPACE_SAVING_MAX_U64 - sketch.total < count { return false; }
    let next_total = sketch.total + count;
    let hash = H(value);
    let found = space_saving_find(sketch, hash, value, E);
    if found >= 0 {
        if SPACE_SAVING_MAX_U64 - sketch.counters[found].count < count { return false; }
        sketch.counters[found].count += count;
        space_saving_sift_down(sketch, sketch.counters[found].heap_position);
        sketch.total = next_total;
        return true;
    }

    if sketch.active < sketch.capacity {
        let index = sketch.active;
        sketch.counters[index] = SpaceSavingCounter<T> {
            value: value,
            hash: hash,
            count: count,
            error_bound: 0,
            heap_position: sketch.heap.len,
        };
        sketch.heap.push(index);
        sketch.active += 1;
        space_saving_index_insert(sketch, hash, index);
        space_saving_sift_up(sketch, sketch.heap.len - 1);
        sketch.total = next_total;
        return true;
    }

    let index = sketch.heap[0];
    let minimum = sketch.counters[index].count;
    if SPACE_SAVING_MAX_U64 - minimum < count { return false; }
    let old_hash = sketch.counters[index].hash;
    let old_value = sketch.counters[index].value;
    space_saving_index_delete(sketch, old_hash, old_value, E);
    sketch.counters[index] = SpaceSavingCounter<T> {
        value: value,
        hash: hash,
        count: minimum + count,
        error_bound: minimum,
        heap_position: 0,
    };
    space_saving_index_insert(sketch, hash, index);
    space_saving_sift_down(sketch, 0);
    sketch.total = next_total;
    return true;
}

fn space_saving_add<T, H: fn(T) -> u64, E: fn(T, T) -> bool>(sketch: SpaceSaving<T>&, value: T) -> bool {
    return space_saving_add_n(sketch, value, 1, H, E);
}

fn space_saving_estimate<T, H: fn(T) -> u64, E: fn(T, T) -> bool>(sketch: SpaceSaving<T>&, value: T, result: SpaceSavingEntry<T>&) -> bool {
    if sketch.capacity <= 0 { return false; }
    let index = space_saving_find(sketch, H(value), value, E);
    if index < 0 { return false; }
    result = SpaceSavingEntry<T> {
        value: sketch.counters[index].value,
        count: sketch.counters[index].count,
        error_bound: sketch.counters[index].error_bound,
    };
    return true;
}

fn space_saving_heap_pop<T>(sketch: SpaceSaving<T>&, heap: i64[>..]&) -> i64 {
    let result = heap[0];
    let last = heap.len - 1;
    if last == 0 { heap.pop(); return result; }
    heap[0] = heap[last];
    heap.pop();
    var current = 0;
    loop {
        let left = current * 2 + 1;
        if left >= heap.len { return result; }
        var smallest = left;
        let right = left + 1;
        if right < heap.len && space_saving_less(sketch, heap[right], heap[left]) { smallest = right; }
        if !space_saving_less(sketch, heap[smallest], heap[current]) { return result; }
        swap(heap[current], heap[smallest]);
        current = smallest;
    }
}

// Top returns up to limit candidates ordered by descending estimated count.
fn space_saving_top<T>(sketch: SpaceSaving<T>&, limit: i64) -> SpaceSavingEntry<T>[>..] {
    var result: SpaceSavingEntry<T>[>..] = [];
    if limit <= 0 || sketch.active == 0 { return result; }
    var count = limit;
    if count > sketch.active { count = sketch.active; }
    var heap = copy(sketch.heap);
    let discard = sketch.active - count;
    for _ in discard { space_saving_heap_pop(sketch, heap); }
    for _ in count {
        let index = space_saving_heap_pop(sketch, heap);
        result.push(SpaceSavingEntry<T> {
            value: sketch.counters[index].value,
            count: sketch.counters[index].count,
            error_bound: sketch.counters[index].error_bound,
        });
    }
    var left: i64 = 0;
    var right = result.len - 1;
    while left < right {
        swap(result[left], result[right]);
        left += 1;
        right -= 1;
    }
    return result;
}

fn space_saving_clear<T>(sketch: SpaceSaving<T>&) {
    for index in sketch.active { sketch.counters[index] = default<SpaceSavingCounter<T>>(); }
    for index in sketch.index.len { sketch.index[index] = default<SpaceSavingSlot>(); }
    while sketch.heap.len > 0 { sketch.heap.pop(); }
    sketch.active = 0;
    sketch.total = 0;
}

fn space_saving_capacity<T>(sketch: SpaceSaving<T>&) -> i64 { return sketch.capacity; }
fn space_saving_candidate_count<T>(sketch: SpaceSaving<T>&) -> i64 { return sketch.active; }
fn space_saving_total<T>(sketch: SpaceSaving<T>&) -> u64 { return sketch.total; }

fn space_saving_test_hash(value: i64) -> u64 {
    var hash = (value as! u64) + 0x9e3779b97f4a7c15;
    hash = (hash ^ (hash >> 30)) * 0xbf58476d1ce4e5b9;
    hash = (hash ^ (hash >> 27)) * 0x94d049bb133111eb;
    return hash ^ (hash >> 31);
}
fn space_saving_collision_hash(_: i64) -> u64 { return 7; }
fn space_saving_test_equal(left: i64, right: i64) -> bool { return left == right; }

fn main() {
    var weighted = SpaceSaving<i64> {};
    var repeated = SpaceSaving<i64> {};
    assert(space_saving_init(weighted, 3) && space_saving_init(repeated, 3));
    let values: i64[6] = [1, 2, 3, 4, 5, 1];
    let weights: u64[6] = [8, 6, 4, 10, 1, 5];
    for index in 6 {
        assert(space_saving_add_n(weighted, values[index], weights[index], space_saving_test_hash, space_saving_test_equal));
        for _ in weights[index] { assert(space_saving_add(repeated, values[index], space_saving_test_hash, space_saving_test_equal)); }
    }
    assert(space_saving_total(weighted) == space_saving_total(repeated));
    assert(space_saving_candidate_count(weighted) == space_saving_candidate_count(repeated));
    for value in 0 .. 7 {
        var left = SpaceSavingEntry<i64> { value: 0, count: 0, error_bound: 0 };
        var right = SpaceSavingEntry<i64> { value: 0, count: 0, error_bound: 0 };
        let left_ok = space_saving_estimate(weighted, value, left, space_saving_test_hash, space_saving_test_equal);
        let right_ok = space_saving_estimate(repeated, value, right, space_saving_test_hash, space_saving_test_equal);
        assert(left_ok == right_ok);
        if left_ok { assert(left.count == right.count && left.error_bound == right.error_bound); }
    }

    var sketch = SpaceSaving<i64> {};
    assert(space_saving_init(sketch, 5));
    var actual: u64[16] = [0; 16];
    let frequent_values: i64[10] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9];
    let frequent_weights: u64[10] = [500, 400, 300, 200, 100, 100, 100, 100, 100, 100];
    for index in 10 {
        assert(space_saving_add_n(sketch, frequent_values[index], frequent_weights[index], space_saving_test_hash, space_saving_test_equal));
        actual[frequent_values[index]] += frequent_weights[index];
    }
    assert(space_saving_total(sketch) == 2000 && space_saving_candidate_count(sketch) == 5);
    let top = space_saving_top(sketch, 5);
    assert(top.len == 5 && top[0].count >= top[1].count && top[1].count >= top[2].count);
    for entry in top {
        assert(entry.count >= entry.error_bound);
        assert(actual[entry.value] <= entry.count);
        assert(entry.count - entry.error_bound <= actual[entry.value]);
    }
    for limit in [1, 3, 5, 50] {
        let selected = space_saving_top(sketch, limit);
        var wanted = limit;
        if wanted > 5 { wanted = 5; }
        assert(selected.len == wanted);
        for index in 1 .. selected.len { assert(selected[index - 1].count >= selected[index].count); }
    }
    assert(space_saving_top(sketch, 0).len == 0);

    var collisions = SpaceSaving<i64> {};
    assert(space_saving_init(collisions, 2));
    assert(space_saving_add_n(collisions, 10, 4, space_saving_collision_hash, space_saving_test_equal));
    assert(space_saving_add(collisions, 20, space_saving_collision_hash, space_saving_test_equal));
    assert(space_saving_add(collisions, 10, space_saving_collision_hash, space_saving_test_equal));
    var collision_entry = SpaceSavingEntry<i64> { value: 0, count: 0, error_bound: 0 };
    assert(space_saving_estimate(collisions, 10, collision_entry, space_saving_collision_hash, space_saving_test_equal));
    assert(collision_entry.count == 5 && collision_entry.error_bound == 0);
    assert(!space_saving_estimate(collisions, 30, collision_entry, space_saving_collision_hash, space_saving_test_equal));

    var collision_replacements = SpaceSaving<i64> {};
    assert(space_saving_init(collision_replacements, 4));
    for value in 200 {
        assert(space_saving_add_n(collision_replacements, value, (value % 5 + 1) as! u64, space_saving_collision_hash, space_saving_test_equal));
        if value % 10 == 0 {
            let selected = space_saving_top(collision_replacements, 4);
            for entry in selected {
                var found = SpaceSavingEntry<i64> { value: 0, count: 0, error_bound: 0 };
                assert(space_saving_estimate(collision_replacements, entry.value, found, space_saving_collision_hash, space_saving_test_equal));
                assert(found.count == entry.count && found.error_bound == entry.error_bound);
            }
        }
    }
    assert(space_saving_total(collision_replacements) == 600 && space_saving_candidate_count(collision_replacements) == 4);

    assert(!space_saving_init(sketch, 0));
    assert(!space_saving_init(sketch, SPACE_SAVING_MAX_CANDIDATES + 1));
    var overflow = SpaceSaving<i64> {};
    assert(space_saving_init(overflow, 2));
    assert(space_saving_add(overflow, 1, space_saving_test_hash, space_saving_test_equal));
    assert(space_saving_add(overflow, 2, space_saving_test_hash, space_saving_test_equal));
    overflow.total = SPACE_SAVING_MAX_U64 - 5;
    overflow.counters[0].count = SPACE_SAVING_MAX_U64 - 2;
    assert(!space_saving_add_n(overflow, 1, 4, space_saving_test_hash, space_saving_test_equal));
    assert(space_saving_total(overflow) == SPACE_SAVING_MAX_U64 - 5);
    assert(overflow.counters[0].count == SPACE_SAVING_MAX_U64 - 2);
    space_saving_clear(sketch);
    assert(space_saving_total(sketch) == 0 && space_saving_candidate_count(sketch) == 0 && space_saving_capacity(sketch) == 5);
    assert(space_saving_add(sketch, 9, space_saving_test_hash, space_saving_test_equal));
    print("Goose Space-Saving top-k and weighted bounds: ok");
}
