import std;

const PAIRING_HEAP_MAX_GENERATION: u64 = 18446744073709551615;

struct PairingHeapHandle { index: i64, generation: u64 }
struct PairingHeapNode<T> {
    value: T,
    parent: i64,
    first_child: i64,
    previous_sibling: i64,
    next_sibling: i64,
    generation: u64,
    active: bool,
}
struct PairingTestItem { priority: i64, id: i64 }
root struct PairingHeap<T> {
    heap_root: i64 = -1,
    length: i64 = 0,
    nodes: PairingHeapNode<T>[>..] = [],
    free_nodes: i64[>..] = [],
    pair_roots: i64[>..] = [],
}

fn pairing_heap_init<T>(heap: PairingHeap<T>&) {
    heap.heap_root = -1;
    heap.length = 0;
    heap.nodes = [];
    heap.free_nodes = [];
    heap.pair_roots = [];
}

fn pairing_heap_len<T>(heap: PairingHeap<T>&) -> i64 { return heap.length; }

fn pairing_heap_allocate<T>(heap: PairingHeap<T>&, value: T) -> i64 {
    if heap.free_nodes.len > 0 {
        let last = heap.free_nodes.len - 1;
        let index = heap.free_nodes[last];
        heap.free_nodes.pop();
        let generation = heap.nodes[index].generation;
        heap.nodes[index] = PairingHeapNode<T> {
            value: value, parent: -1, first_child: -1,
            previous_sibling: -1, next_sibling: -1,
            generation: generation, active: true,
        };
        return index;
    }
    heap.nodes.push(PairingHeapNode<T> {
        value: value, parent: -1, first_child: -1,
        previous_sibling: -1, next_sibling: -1,
        generation: 1, active: true,
    });
    return heap.nodes.len - 1;
}

fn pairing_heap_release<T>(heap: PairingHeap<T>&, index: i64) {
    let generation = heap.nodes[index].generation;
    heap.nodes[index] = PairingHeapNode<T> {
        value: default<T>(), parent: -1, first_child: -1,
        previous_sibling: -1, next_sibling: -1,
        generation: generation, active: false,
    };
    if generation < PAIRING_HEAP_MAX_GENERATION {
        heap.nodes[index].generation += 1;
        heap.free_nodes.push(index);
    }
}

fn pairing_heap_handle_index<T>(heap: PairingHeap<T>&, handle: PairingHeapHandle, index_out: i64&) -> bool {
    if handle.index < 0 || handle.index >= heap.nodes.len { return false; }
    if !heap.nodes[handle.index].active || heap.nodes[handle.index].generation != handle.generation { return false; }
    index_out = handle.index;
    return true;
}

fn pairing_heap_link<T, F: fn(T, T) -> bool>(heap: PairingHeap<T>&, left_start: i64, right_start: i64) -> i64 {
    if left_start < 0 { return right_start; }
    if right_start < 0 { return left_start; }
    var left = left_start;
    var right = right_start;
    if F(heap.nodes[right].value, heap.nodes[left].value) { swap(left, right); }
    heap.nodes[right].parent = left;
    heap.nodes[right].previous_sibling = -1;
    heap.nodes[right].next_sibling = heap.nodes[left].first_child;
    if heap.nodes[left].first_child >= 0 {
        heap.nodes[heap.nodes[left].first_child].previous_sibling = right;
    }
    heap.nodes[left].first_child = right;
    return left;
}

fn pairing_heap_cut<T>(heap: PairingHeap<T>&, index: i64) {
    let parent = heap.nodes[index].parent;
    let previous = heap.nodes[index].previous_sibling;
    let next = heap.nodes[index].next_sibling;
    if previous >= 0 { heap.nodes[previous].next_sibling = next; }
    else { heap.nodes[parent].first_child = next; }
    if next >= 0 { heap.nodes[next].previous_sibling = previous; }
    heap.nodes[index].parent = -1;
    heap.nodes[index].previous_sibling = -1;
    heap.nodes[index].next_sibling = -1;
}

fn pairing_heap_detach_root<T>(heap: PairingHeap<T>&, index: i64) {
    heap.nodes[index].parent = -1;
    heap.nodes[index].previous_sibling = -1;
    heap.nodes[index].next_sibling = -1;
}

fn pairing_heap_pair_children<T, F: fn(T, T) -> bool>(heap: PairingHeap<T>&, first_start: i64) -> i64 {
    while heap.pair_roots.len > 0 { heap.pair_roots.pop(); }
    var first = first_start;
    while first >= 0 {
        let left = first;
        let right = heap.nodes[left].next_sibling;
        var next_pair = -1;
        if right >= 0 { next_pair = heap.nodes[right].next_sibling; }
        pairing_heap_detach_root(heap, left);
        if right >= 0 {
            pairing_heap_detach_root(heap, right);
            heap.pair_roots.push(pairing_heap_link(heap, left, right, F));
        } else { heap.pair_roots.push(left); }
        first = next_pair;
    }
    var result = -1;
    var index = heap.pair_roots.len;
    while index > 0 {
        index -= 1;
        result = pairing_heap_link(heap, heap.pair_roots[index], result, F);
    }
    return result;
}

fn pairing_heap_push<T, F: fn(T, T) -> bool>(heap: PairingHeap<T>&, value: T) -> PairingHeapHandle {
    let index = pairing_heap_allocate(heap, value);
    heap.heap_root = pairing_heap_link(heap, heap.heap_root, index, F);
    heap.length += 1;
    return PairingHeapHandle { index: index, generation: heap.nodes[index].generation };
}

fn pairing_heap_peek<T>(heap: PairingHeap<T>&, value_out: T&) -> bool {
    if heap.heap_root < 0 { return false; }
    value_out = heap.nodes[heap.heap_root].value;
    return true;
}

fn pairing_heap_decrease_key<T, F: fn(T, T) -> bool>(heap: PairingHeap<T>&, handle: PairingHeapHandle, value: T) -> bool {
    var index = -1;
    if !pairing_heap_handle_index(heap, handle, index) { return false; }
    let old = heap.nodes[index].value;
    if F(old, value) { return false; }
    if !F(value, old) {
        heap.nodes[index].value = value;
        return true;
    }
    heap.nodes[index].value = value;
    if index != heap.heap_root {
        pairing_heap_cut(heap, index);
        heap.heap_root = pairing_heap_link(heap, heap.heap_root, index, F);
    }
    return true;
}

fn pairing_heap_pop<T, F: fn(T, T) -> bool>(heap: PairingHeap<T>&, value_out: T&) -> bool {
    if heap.heap_root < 0 { return false; }
    let old_root = heap.heap_root;
    value_out = heap.nodes[old_root].value;
    let children = heap.nodes[old_root].first_child;
    heap.nodes[old_root].first_child = -1;
    heap.heap_root = pairing_heap_pair_children(heap, children, F);
    pairing_heap_release(heap, old_root);
    heap.length -= 1;
    return true;
}

fn pairing_heap_clear<T>(heap: PairingHeap<T>&) {
    heap.heap_root = -1;
    heap.length = 0;
    while heap.pair_roots.len > 0 { heap.pair_roots.pop(); }
    for index in heap.nodes.len {
        if heap.nodes[index].active { pairing_heap_release(heap, index); }
    }
}

fn pairing_test_less(left: PairingTestItem, right: PairingTestItem) -> bool {
    if left.priority != right.priority { return left.priority < right.priority; }
    return left.id < right.id;
}
fn pairing_less_i64(left: i64, right: i64) -> bool { return left < right; }

fn pairing_test_random(state: u64&) -> u64 {
    state += 0x9e3779b97f4a7c15;
    var value = state;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn pairing_heap_valid<T, F: fn(T, T) -> bool>(heap: PairingHeap<T>&) -> bool {
    var seen: bool[>..] = [];
    seen.resize(heap.nodes.len, false);
    var stack: i64[>..] = [];
    if heap.heap_root >= 0 {
        if heap.heap_root >= heap.nodes.len || heap.nodes[heap.heap_root].parent != -1 ||
            heap.nodes[heap.heap_root].previous_sibling != -1 || heap.nodes[heap.heap_root].next_sibling != -1 { return false; }
        stack.push(heap.heap_root);
    }
    while stack.len > 0 {
        let last = stack.len - 1;
        let index = stack[last];
        stack.pop();
        if index < 0 || index >= heap.nodes.len || seen[index] || !heap.nodes[index].active { return false; }
        seen[index] = true;
        var previous = -1;
        var child = heap.nodes[index].first_child;
        while child >= 0 {
            if child >= heap.nodes.len || heap.nodes[child].parent != index ||
                heap.nodes[child].previous_sibling != previous || F(heap.nodes[child].value, heap.nodes[index].value) { return false; }
            stack.push(child);
            previous = child;
            child = heap.nodes[child].next_sibling;
        }
    }
    var active = 0;
    for index in heap.nodes.len {
        if heap.nodes[index].active {
            active += 1;
            if !seen[index] { return false; }
        }
    }
    return active == heap.length && ((heap.heap_root < 0) == (heap.length == 0));
}

fn main() {
    var heap = PairingHeap<PairingTestItem> {};
    var priorities: i64[>..] = [];
    var active: bool[>..] = [];
    var handles: PairingHeapHandle[>..] = [];
    var active_count = 0;
    var random: u64 = 20261204;
    for step in 6000 {
        let choice = pairing_test_random(random) % 100;
        if active_count == 0 || choice < 45 {
            let priority = ((pairing_test_random(random) % 201) as! i64) - 100;
            let id = priorities.len;
            let handle = pairing_heap_push(heap, PairingTestItem { priority: priority, id: id }, pairing_test_less);
            priorities.push(priority);
            active.push(true);
            handles.push(handle);
            active_count += 1;
        } else if choice < 75 {
            let start = (pairing_test_random(random) % (active.len as! u64)) as! i64;
            var id = start;
            while !active[id] { id = (id + 1) % active.len; }
            if pairing_test_random(random) % 4 == 0 {
                let increased = PairingTestItem { priority: priorities[id] + 1, id: id };
                assert(!pairing_heap_decrease_key(heap, handles[id], increased, pairing_test_less));
            } else {
                let decrease = ((pairing_test_random(random) % 31) as! i64) + 1;
                let next = priorities[id] - decrease;
                assert(pairing_heap_decrease_key(heap, handles[id], PairingTestItem { priority: next, id: id }, pairing_test_less));
                priorities[id] = next;
            }
        } else {
            var expected_priority = 0;
            var expected_id = -1;
            for id in active.len {
                if active[id] && (expected_id < 0 || priorities[id] < expected_priority || (priorities[id] == expected_priority && id < expected_id)) {
                    expected_priority = priorities[id];
                    expected_id = id;
                }
            }
            var removed = PairingTestItem { priority: 0, id: -1 };
            assert(pairing_heap_pop(heap, removed, pairing_test_less));
            assert(removed.priority == expected_priority && removed.id == expected_id);
            active[removed.id] = false;
            active_count -= 1;
            let stale = PairingTestItem { priority: removed.priority - 1, id: removed.id };
            assert(!pairing_heap_decrease_key(heap, handles[removed.id], stale, pairing_test_less));
        }
        assert(pairing_heap_len(heap) == active_count);
        assert(pairing_heap_valid(heap, pairing_test_less));
        if active_count > 0 {
            var minimum = PairingTestItem { priority: 0, id: -1 };
            for id in active.len {
                if active[id] && (minimum.id < 0 || priorities[id] < minimum.priority || (priorities[id] == minimum.priority && id < minimum.id)) {
                    minimum = PairingTestItem { priority: priorities[id], id: id };
                }
            }
            var peeked = PairingTestItem { priority: 0, id: -1 };
            assert(pairing_heap_peek(heap, peeked));
            assert(peeked.id == minimum.id && peeked.priority == minimum.priority);
        }
    }
    while active_count > 0 {
        var expected_priority = 0;
        var expected_id = -1;
        for id in active.len {
            if active[id] && (expected_id < 0 || priorities[id] < expected_priority || (priorities[id] == expected_priority && id < expected_id)) {
                expected_priority = priorities[id];
                expected_id = id;
            }
        }
        var removed = PairingTestItem { priority: 0, id: -1 };
        assert(pairing_heap_pop(heap, removed, pairing_test_less));
        assert(removed.priority == expected_priority && removed.id == expected_id);
        active[removed.id] = false;
        active_count -= 1;
        assert(pairing_heap_valid(heap, pairing_test_less));
    }
    assert(pairing_heap_len(heap) == 0 && pairing_heap_valid(heap, pairing_test_less));

    var reuse = PairingHeap<i64> {};
    var old = pairing_heap_push(reuse, 10, pairing_less_i64);
    var popped: i64 = 0;
    assert(pairing_heap_pop(reuse, popped, pairing_less_i64) && popped == 10);
    let fresh = pairing_heap_push(reuse, 20, pairing_less_i64);
    assert(old.index == fresh.index && old.generation != fresh.generation);
    assert(!pairing_heap_decrease_key(reuse, old, 1, pairing_less_i64));
    pairing_heap_clear(reuse);
    assert(pairing_heap_len(reuse) == 0);
    assert(!pairing_heap_decrease_key(reuse, fresh, 1, pairing_less_i64));
    print("Goose generic pairing heap decrease-key and two-pass pop: ok");
}
