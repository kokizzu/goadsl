import std;

struct MinMaxHeap<T> { items: T[>..] = [] }
struct MinMaxDescendant { index: i64, grandchild: bool }

fn minmax_heap_init<T>(heap: MinMaxHeap<T>&) { heap.items = []; }

fn minmax_heap_level(index: i64) -> bool {
    var value = (index + 1) as! u64;
    var level = 0;
    if value >= 0x100000000 { value >>= 32; level += 32; }
    if value >= 0x10000 { value >>= 16; level += 16; }
    if value >= 0x100 { value >>= 8; level += 8; }
    if value >= 0x10 { value >>= 4; level += 4; }
    if value >= 0x4 { value >>= 2; level += 2; }
    if value >= 0x2 { level += 1; }
    return level % 2 == 0;
}

fn minmax_heap_bubble_min<T, F: fn(T, T) -> bool>(heap: MinMaxHeap<T>&, start: i64) {
    var index = start;
    while index >= 3 {
        let grandparent = (index - 3) / 4;
        if !F(heap.items[index], heap.items[grandparent]) { return; }
        swap(heap.items[index], heap.items[grandparent]);
        index = grandparent;
    }
}

fn minmax_heap_bubble_max<T, F: fn(T, T) -> bool>(heap: MinMaxHeap<T>&, start: i64) {
    var index = start;
    while index >= 3 {
        let grandparent = (index - 3) / 4;
        if !F(heap.items[grandparent], heap.items[index]) { return; }
        swap(heap.items[index], heap.items[grandparent]);
        index = grandparent;
    }
}

fn minmax_heap_push<T, F: fn(T, T) -> bool>(heap: MinMaxHeap<T>&, value: T) -> bool {
    let index = heap.items.len;
    heap.items.push(value);
    if index == 0 { return true; }
    let parent = (index - 1) / 2;
    if minmax_heap_level(index) {
        if F(heap.items[parent], heap.items[index]) {
            swap(heap.items[parent], heap.items[index]);
            minmax_heap_bubble_max(heap, parent, F);
        } else { minmax_heap_bubble_min(heap, index, F); }
    } else if F(heap.items[index], heap.items[parent]) {
        swap(heap.items[parent], heap.items[index]);
        minmax_heap_bubble_min(heap, parent, F);
    } else { minmax_heap_bubble_max(heap, index, F); }
    return true;
}

fn minmax_heap_build<T, F: fn(T, T) -> bool>(heap: MinMaxHeap<T>&, values: T[:]) -> bool {
    heap.items = [];
    for value in values { heap.items.push(value); }
    var index = heap.items.len / 2;
    while index > 0 {
        index -= 1;
        if minmax_heap_level(index) { minmax_heap_trickle_min(heap, index, F); }
        else { minmax_heap_trickle_max(heap, index, F); }
    }
    return true;
}

fn minmax_heap_max_index<T, F: fn(T, T) -> bool>(heap: MinMaxHeap<T>&) -> i64 {
    if heap.items.len == 1 { return 0; }
    if heap.items.len == 2 || !F(heap.items[1], heap.items[2]) { return 1; }
    return 2;
}

fn minmax_heap_peek_min<T>(heap: MinMaxHeap<T>&, result: T&) -> bool {
    if heap.items.len == 0 { return false; }
    result = heap.items[0];
    return true;
}

fn minmax_heap_peek_max<T, F: fn(T, T) -> bool>(heap: MinMaxHeap<T>&, result: T&) -> bool {
    if heap.items.len == 0 { return false; }
    result = heap.items[minmax_heap_max_index(heap, F)];
    return true;
}

fn minmax_heap_pop_min<T, F: fn(T, T) -> bool>(heap: MinMaxHeap<T>&, result: T&) -> bool {
    if heap.items.len == 0 { return false; }
    result = heap.items[0];
    let last = heap.items.len - 1;
    if last == 0 { heap.items.pop(); return true; }
    heap.items[0] = heap.items[last];
    heap.items[last] = default<T>();
    heap.items.pop();
    minmax_heap_trickle_min(heap, 0, F);
    return true;
}

fn minmax_heap_pop_max<T, F: fn(T, T) -> bool>(heap: MinMaxHeap<T>&, result: T&) -> bool {
    if heap.items.len == 0 { return false; }
    let index = minmax_heap_max_index(heap, F);
    result = heap.items[index];
    let last = heap.items.len - 1;
    if index == last {
        heap.items[last] = default<T>();
        heap.items.pop();
        return true;
    }
    heap.items[index] = heap.items[last];
    heap.items[last] = default<T>();
    heap.items.pop();
    if F(heap.items[index], heap.items[0]) { swap(heap.items[index], heap.items[0]); }
    minmax_heap_trickle_max(heap, index, F);
    return true;
}

fn minmax_heap_len<T>(heap: MinMaxHeap<T>&) -> i64 { return heap.items.len; }

fn minmax_heap_clear<T>(heap: MinMaxHeap<T>&) {
    for index in heap.items.len { heap.items[index] = default<T>(); }
    while heap.items.len > 0 { heap.items.pop(); }
}

fn minmax_heap_valid<T, F: fn(T, T) -> bool>(heap: MinMaxHeap<T>&) -> bool {
    for index in heap.items.len {
        let minimum_level = minmax_heap_level(index);
        let first_child = index * 2 + 1;
        for candidate in first_child .. first_child + 2 {
            if candidate < heap.items.len {
                if minimum_level && F(heap.items[candidate], heap.items[index]) { return false; }
                if !minimum_level && F(heap.items[index], heap.items[candidate]) { return false; }
            }
        }
        let first_grandchild = index * 4 + 3;
        for candidate in first_grandchild .. first_grandchild + 4 {
            if candidate < heap.items.len {
                if minimum_level && F(heap.items[candidate], heap.items[index]) { return false; }
                if !minimum_level && F(heap.items[index], heap.items[candidate]) { return false; }
            }
        }
    }
    return true;
}

fn minmax_heap_better<T, F: fn(T, T) -> bool>(heap: MinMaxHeap<T>&, left: i64, right: i64, minimum: bool) -> bool {
    if minimum { return F(heap.items[left], heap.items[right]); }
    return F(heap.items[right], heap.items[left]);
}

fn minmax_heap_extreme_descendant<T, F: fn(T, T) -> bool>(heap: MinMaxHeap<T>&, index: i64, minimum: bool, result: MinMaxDescendant&) {
    result = MinMaxDescendant { index: -1, grandchild: false };
    let first_child = index * 2 + 1;
    for candidate in first_child .. first_child + 2 {
        if candidate < heap.items.len && (result.index < 0 || minmax_heap_better(heap, candidate, result.index, minimum, F)) {
            result.index = candidate;
            result.grandchild = false;
        }
    }
    let first_grandchild = index * 4 + 3;
    for candidate in first_grandchild .. first_grandchild + 4 {
        if candidate < heap.items.len && (result.index < 0 || minmax_heap_better(heap, candidate, result.index, minimum, F)) {
            result.index = candidate;
            result.grandchild = true;
        }
    }
}

fn minmax_heap_trickle_min<T, F: fn(T, T) -> bool>(heap: MinMaxHeap<T>&, start: i64) {
    var index = start;
    loop {
        var descendant = MinMaxDescendant { index: -1, grandchild: false };
        minmax_heap_extreme_descendant(heap, index, true, descendant, F);
        let candidate = descendant.index;
        if candidate < 0 || !F(heap.items[candidate], heap.items[index]) { return; }
        swap(heap.items[candidate], heap.items[index]);
        if !descendant.grandchild { return; }
        let parent = (candidate - 1) / 2;
        if F(heap.items[parent], heap.items[candidate]) { swap(heap.items[parent], heap.items[candidate]); }
        index = candidate;
    }
}

fn minmax_heap_trickle_max<T, F: fn(T, T) -> bool>(heap: MinMaxHeap<T>&, start: i64) {
    var index = start;
    loop {
        var descendant = MinMaxDescendant { index: -1, grandchild: false };
        minmax_heap_extreme_descendant(heap, index, false, descendant, F);
        let candidate = descendant.index;
        if candidate < 0 || !F(heap.items[index], heap.items[candidate]) { return; }
        swap(heap.items[candidate], heap.items[index]);
        if !descendant.grandchild { return; }
        let parent = (candidate - 1) / 2;
        if F(heap.items[candidate], heap.items[parent]) { swap(heap.items[parent], heap.items[candidate]); }
        index = candidate;
    }
}

fn minmax_test_less(left: i64, right: i64) -> bool { return left < right; }

fn minmax_test_random(state: u64&) -> u64 {
    state += 0x9e3779b97f4a7c15;
    var value = state;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn minmax_model_extremes(values: i64[:], minimum: i64&, maximum: i64&) -> bool {
    if values.len == 0 { return false; }
    minimum = values[0];
    maximum = values[0];
    for value in values {
        if value < minimum { minimum = value; }
        if value > maximum { maximum = value; }
    }
    return true;
}

fn minmax_heap_remove_model(values: i64[>..]&, target: i64) -> bool {
    for index in values.len {
        if values[index] == target {
            values[index] = values[values.len - 1];
            values.pop();
            return true;
        }
    }
    return false;
}

fn main() {
    var heap = MinMaxHeap<i64> {};
    minmax_heap_init(heap);
    let input: i64[10] = [7, 1, 9, 2, 8, 2, 5, -4, 100, 0];
    assert(minmax_heap_build(heap, input, minmax_test_less));
    var minimum: i64 = 0;
    var maximum: i64 = 0;
    assert(minmax_heap_peek_min(heap, minimum) && minimum == -4);
    assert(minmax_heap_peek_max(heap, maximum, minmax_test_less) && maximum == 100);
    var last: i64 = 0;
    while minmax_heap_pop_min(heap, last, minmax_test_less) {
        if minmax_heap_peek_min(heap, minimum) { assert(last <= minimum); }
    }
    assert(!minmax_heap_pop_min(heap, last, minmax_test_less));
    assert(minmax_heap_build(heap, input, minmax_test_less));
    while minmax_heap_pop_max(heap, last, minmax_test_less) {
        if minmax_heap_peek_max(heap, maximum, minmax_test_less) { assert(last >= maximum); }
    }

    var model_heap = MinMaxHeap<i64> {};
    minmax_heap_init(model_heap);
    var model: i64[>..] = [];
    var random: u64 = 120425;
    for step in 3000 {
        let action = minmax_test_random(random) % 4;
        if model.len == 0 || action < 2 {
            let value = ((minmax_test_random(random) % 201) as! i64) - 100;
            assert(minmax_heap_push(model_heap, value, minmax_test_less));
            model.push(value);
        } else {
            assert(minmax_model_extremes(model, minimum, maximum));
            if action == 2 {
                assert(minmax_heap_pop_min(model_heap, last, minmax_test_less) && last == minimum);
                assert(minmax_heap_remove_model(model, minimum));
            } else {
                assert(minmax_heap_pop_max(model_heap, last, minmax_test_less) && last == maximum);
                assert(minmax_heap_remove_model(model, maximum));
            }
        }
        if step % 10 == 0 {
            assert(minmax_heap_valid(model_heap, minmax_test_less));
            assert(minmax_heap_len(model_heap) == model.len);
            if minmax_model_extremes(model, minimum, maximum) {
                assert(minmax_heap_peek_min(model_heap, last) && last == minimum);
                assert(minmax_heap_peek_max(model_heap, last, minmax_test_less) && last == maximum);
            }
        }
    }
    minmax_heap_clear(heap);
    assert(minmax_heap_len(heap) == 0);
    print("Goose min-max heap build and double-ended priority queue: ok");
}
