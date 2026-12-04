import std;

const FIBONACCI_HEAP_MAX_GENERATION: u64 = 18446744073709551615;

struct FibonacciHeapHandle { index: i64, generation: u64 }
struct FibonacciHeapNode<T> {
    value: T,
    parent: i64,
    child: i64,
    left: i64,
    right: i64,
    degree: i64,
    generation: u64,
    mark: bool,
    active: bool,
}
struct FibonacciTestItem { priority: i64, id: i64 }
root struct FibonacciHeap<T> {
    heap_root: i64 = -1,
    length: i64 = 0,
    nodes: FibonacciHeapNode<T>[>..] = [],
    free_nodes: i64[>..] = [],
    degrees: i64[>..] = [],
}

fn fibonacci_heap_init<T>(heap: FibonacciHeap<T>&) {
    heap.heap_root = -1;
    heap.length = 0;
    heap.nodes = [];
    heap.free_nodes = [];
    heap.degrees = [];
}

fn fibonacci_heap_len<T>(heap: FibonacciHeap<T>&) -> i64 { return heap.length; }

fn fibonacci_heap_allocate<T>(heap: FibonacciHeap<T>&, value: T) -> i64 {
    if heap.free_nodes.len > 0 {
        let last = heap.free_nodes.len - 1;
        let index = heap.free_nodes[last];
        heap.free_nodes.pop();
        let generation = heap.nodes[index].generation;
        heap.nodes[index] = FibonacciHeapNode<T> {
            value: value, parent: -1, child: -1, left: index, right: index,
            degree: 0, generation: generation, mark: false, active: true,
        };
        return index;
    }
    let index = heap.nodes.len;
    heap.nodes.push(FibonacciHeapNode<T> {
        value: value, parent: -1, child: -1, left: index, right: index,
        degree: 0, generation: 1, mark: false, active: true,
    });
    return index;
}

fn fibonacci_heap_release<T>(heap: FibonacciHeap<T>&, index: i64) {
    let generation = heap.nodes[index].generation;
    heap.nodes[index] = FibonacciHeapNode<T> {
        value: default<T>(), parent: -1, child: -1, left: index, right: index,
        degree: 0, generation: generation, mark: false, active: false,
    };
    if generation < FIBONACCI_HEAP_MAX_GENERATION {
        heap.nodes[index].generation += 1;
        heap.free_nodes.push(index);
    }
}

fn fibonacci_heap_handle_index<T>(heap: FibonacciHeap<T>&, handle: FibonacciHeapHandle, index_out: i64&) -> bool {
    if handle.index < 0 || handle.index >= heap.nodes.len { return false; }
    if !heap.nodes[handle.index].active || heap.nodes[handle.index].generation != handle.generation { return false; }
    index_out = handle.index;
    return true;
}

fn fibonacci_heap_add_root<T, F: fn(T, T) -> bool>(heap: FibonacciHeap<T>&, index: i64) {
    heap.nodes[index].parent = -1;
    heap.nodes[index].mark = false;
    if heap.heap_root < 0 {
        heap.nodes[index].left = index;
        heap.nodes[index].right = index;
        heap.heap_root = index;
        return;
    }
    let minimum = heap.heap_root;
    let next = heap.nodes[minimum].right;
    heap.nodes[index].left = minimum;
    heap.nodes[index].right = next;
    heap.nodes[next].left = index;
    heap.nodes[minimum].right = index;
    if F(heap.nodes[index].value, heap.nodes[minimum].value) { heap.heap_root = index; }
}

fn fibonacci_heap_remove_from_list<T>(heap: FibonacciHeap<T>&, index: i64) {
    let left = heap.nodes[index].left;
    let right = heap.nodes[index].right;
    if left != index {
        heap.nodes[left].right = right;
        heap.nodes[right].left = left;
    }
    heap.nodes[index].left = index;
    heap.nodes[index].right = index;
}

fn fibonacci_heap_cut<T, F: fn(T, T) -> bool>(heap: FibonacciHeap<T>&, index: i64, parent: i64) {
    if heap.nodes[parent].child == index {
        if heap.nodes[index].right == index { heap.nodes[parent].child = -1; }
        else { heap.nodes[parent].child = heap.nodes[index].right; }
    }
    fibonacci_heap_remove_from_list(heap, index);
    heap.nodes[parent].degree -= 1;
    fibonacci_heap_add_root(heap, index, F);
}

fn fibonacci_heap_cascading_cut<T, F: fn(T, T) -> bool>(heap: FibonacciHeap<T>&, start: i64) {
    var index = start;
    loop {
        let parent = heap.nodes[index].parent;
        if parent < 0 { return; }
        if !heap.nodes[index].mark {
            heap.nodes[index].mark = true;
            return;
        }
        fibonacci_heap_cut(heap, index, parent, F);
        index = parent;
    }
}

fn fibonacci_heap_link<T>(heap: FibonacciHeap<T>&, child: i64, parent: i64) {
    fibonacci_heap_remove_from_list(heap, child);
    heap.nodes[child].parent = parent;
    heap.nodes[child].mark = false;
    if heap.nodes[parent].child < 0 {
        heap.nodes[parent].child = child;
    } else {
        let first = heap.nodes[parent].child;
        let next = heap.nodes[first].right;
        heap.nodes[child].left = first;
        heap.nodes[child].right = next;
        heap.nodes[next].left = child;
        heap.nodes[first].right = child;
    }
    heap.nodes[parent].degree += 1;
}

fn fibonacci_heap_consolidate<T, F: fn(T, T) -> bool>(heap: FibonacciHeap<T>&) {
    var levels = 0;
    var span: i64 = 1;
    while span < heap.length {
        span *= 2;
        levels += 1;
    }
    heap.degrees.resize(levels * 2 + 2, -1);
    for index in heap.degrees.len { heap.degrees[index] = -1; }
    var root = heap.heap_root;
    heap.heap_root = -1;
    while root >= 0 {
        let next_root = heap.nodes[root].right;
        let last_root = next_root == root;
        fibonacci_heap_remove_from_list(heap, root);
        var current = root;
        var degree = heap.nodes[current].degree;
        while heap.degrees[degree] >= 0 {
            var other = heap.degrees[degree];
            if F(heap.nodes[other].value, heap.nodes[current].value) { swap(current, other); }
            fibonacci_heap_link(heap, other, current);
            heap.degrees[degree] = -1;
            degree = heap.nodes[current].degree;
        }
        heap.degrees[degree] = current;
        if last_root { break; }
        root = next_root;
    }

    for index in heap.degrees.len {
        let node = heap.degrees[index];
        if node >= 0 {
            heap.nodes[node].left = node;
            heap.nodes[node].right = node;
            fibonacci_heap_add_root(heap, node, F);
        }
    }
}

fn fibonacci_heap_push<T, F: fn(T, T) -> bool>(heap: FibonacciHeap<T>&, value: T) -> FibonacciHeapHandle {
    let index = fibonacci_heap_allocate(heap, value);
    fibonacci_heap_add_root(heap, index, F);
    heap.length += 1;
    return FibonacciHeapHandle { index: index, generation: heap.nodes[index].generation };
}

fn fibonacci_heap_peek<T>(heap: FibonacciHeap<T>&, value_out: T&) -> bool {
    if heap.heap_root < 0 { return false; }
    value_out = heap.nodes[heap.heap_root].value;
    return true;
}

fn fibonacci_heap_decrease_key<T, F: fn(T, T) -> bool>(heap: FibonacciHeap<T>&, handle: FibonacciHeapHandle, value: T) -> bool {
    var index = -1;
    if !fibonacci_heap_handle_index(heap, handle, index) { return false; }
    let old = heap.nodes[index].value;
    if F(old, value) { return false; }
    heap.nodes[index].value = value;
    let parent = heap.nodes[index].parent;
    if parent >= 0 && F(value, heap.nodes[parent].value) {
        fibonacci_heap_cut(heap, index, parent, F);
        fibonacci_heap_cascading_cut(heap, parent, F);
    }
    if heap.heap_root < 0 || F(value, heap.nodes[heap.heap_root].value) { heap.heap_root = index; }
    return true;
}

fn fibonacci_heap_delete<T, F: fn(T, T) -> bool>(heap: FibonacciHeap<T>&, handle: FibonacciHeapHandle, value_out: T&) -> bool {
    var index = -1;
    if !fibonacci_heap_handle_index(heap, handle, index) { return false; }
    let parent = heap.nodes[index].parent;
    if parent >= 0 {
        fibonacci_heap_cut(heap, index, parent, F);
        fibonacci_heap_cascading_cut(heap, parent, F);
    }
    heap.heap_root = index;
    return fibonacci_heap_pop(heap, value_out, F);
}

fn fibonacci_heap_pop<T, F: fn(T, T) -> bool>(heap: FibonacciHeap<T>&, value_out: T&) -> bool {
    if heap.heap_root < 0 { return false; }
    let minimum = heap.heap_root;
    value_out = heap.nodes[minimum].value;
    var child = heap.nodes[minimum].child;
    let child_count = heap.nodes[minimum].degree;
    for _ in child_count {
        let next = heap.nodes[child].right;
        fibonacci_heap_remove_from_list(heap, child);
        fibonacci_heap_add_root(heap, child, F);
        child = next;
    }
    heap.nodes[minimum].child = -1;
    heap.nodes[minimum].degree = 0;
    if heap.nodes[minimum].right == minimum { heap.heap_root = -1; }
    else {
        heap.heap_root = heap.nodes[minimum].right;
        fibonacci_heap_remove_from_list(heap, minimum);
        fibonacci_heap_consolidate(heap, F);
    }
    fibonacci_heap_release(heap, minimum);
    heap.length -= 1;
    return true;
}

fn fibonacci_heap_clear<T>(heap: FibonacciHeap<T>&) {
    heap.heap_root = -1;
    heap.length = 0;
    for index in heap.nodes.len {
        if heap.nodes[index].active { fibonacci_heap_release(heap, index); }
    }
}

fn fibonacci_test_less(left: FibonacciTestItem, right: FibonacciTestItem) -> bool {
    if left.priority != right.priority { return left.priority < right.priority; }
    return left.id < right.id;
}
fn fibonacci_less_i64(left: i64, right: i64) -> bool { return left > right; }

fn fibonacci_test_random(state: u64&) -> u64 {
    state += 0x9e3779b97f4a7c15;
    var value = state;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn fibonacci_heap_valid<T, F: fn(T, T) -> bool>(heap: FibonacciHeap<T>&) -> bool {
    var seen: bool[>..] = [];
    seen.resize(heap.nodes.len, false);
    if (heap.heap_root < 0) != (heap.length == 0) { return false; }
    var stack: i64[>..] = [];
    if heap.heap_root >= 0 {
        if heap.heap_root >= heap.nodes.len || heap.nodes[heap.heap_root].parent != -1 || heap.nodes[heap.heap_root].mark { return false; }
        let start = heap.heap_root;
        var root = start;
        loop {
            if root < 0 || root >= heap.nodes.len || seen[root] || !heap.nodes[root].active || heap.nodes[root].parent != -1 ||
                heap.nodes[root].left < 0 || heap.nodes[root].right < 0 || heap.nodes[heap.nodes[root].left].right != root ||
                heap.nodes[heap.nodes[root].right].left != root || F(heap.nodes[root].value, heap.nodes[heap.heap_root].value) { return false; }
            seen[root] = true;
            stack.push(root);
            root = heap.nodes[root].right;
            if root == start { break; }
        }
    }
    while stack.len > 0 {
        let last = stack.len - 1;
        let parent = stack[last];
        stack.pop();
        let start = heap.nodes[parent].child;
        if start < 0 {
            if heap.nodes[parent].degree != 0 { return false; }
            continue;
        }
        var count = 0;
        var child = start;
        loop {
            if child < 0 || child >= heap.nodes.len || seen[child] || !heap.nodes[child].active || heap.nodes[child].parent != parent ||
                heap.nodes[child].left < 0 || heap.nodes[child].right < 0 || heap.nodes[heap.nodes[child].left].right != child ||
                heap.nodes[heap.nodes[child].right].left != child || F(heap.nodes[child].value, heap.nodes[parent].value) { return false; }
            seen[child] = true;
            stack.push(child);
            count += 1;
            child = heap.nodes[child].right;
            if child == start { break; }
            if count > heap.length { return false; }
        }
        if count != heap.nodes[parent].degree { return false; }
    }
    var active = 0;
    for index in heap.nodes.len {
        if heap.nodes[index].active {
            active += 1;
            if !seen[index] { return false; }
        }
    }
    return active == heap.length;
}

fn main() {
    var heap = FibonacciHeap<FibonacciTestItem> {};
    fibonacci_heap_init(heap);
    var priorities: i64[>..] = [];
    var active: bool[>..] = [];
    var handles: FibonacciHeapHandle[>..] = [];
    var active_count = 0;
    var random: u64 = 20261205;
    for step in 7000 {
        let choice = fibonacci_test_random(random) % 100;
        if active_count == 0 || choice < 45 {
            let priority = ((fibonacci_test_random(random) % 301) as! i64) - 150;
            let id = priorities.len;
            let handle = fibonacci_heap_push(heap, FibonacciTestItem { priority: priority, id: id }, fibonacci_test_less);
            priorities.push(priority);
            active.push(true);
            handles.push(handle);
            active_count += 1;
        } else if choice < 76 {
            let start = (fibonacci_test_random(random) % (active.len as! u64)) as! i64;
            var id = start;
            while !active[id] { id = (id + 1) % active.len; }
            if fibonacci_test_random(random) % 4 == 0 {
                let increased = FibonacciTestItem { priority: priorities[id] + 1, id: id };
                assert(!fibonacci_heap_decrease_key(heap, handles[id], increased, fibonacci_test_less));
            } else {
                let decrease = ((fibonacci_test_random(random) % 41) as! i64) + 1;
                let next = priorities[id] - decrease;
                assert(fibonacci_heap_decrease_key(heap, handles[id], FibonacciTestItem { priority: next, id: id }, fibonacci_test_less));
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
            var removed = FibonacciTestItem { priority: 0, id: -1 };
            assert(fibonacci_heap_pop(heap, removed, fibonacci_test_less));
            assert(removed.priority == expected_priority && removed.id == expected_id);
            active[removed.id] = false;
            active_count -= 1;
            assert(!fibonacci_heap_decrease_key(heap, handles[removed.id], FibonacciTestItem { priority: removed.priority - 1, id: removed.id }, fibonacci_test_less));
        }
        assert(fibonacci_heap_len(heap) == active_count && fibonacci_heap_valid(heap, fibonacci_test_less));
        var peek = FibonacciTestItem { priority: 0, id: -1 };
        if active_count == 0 { assert(!fibonacci_heap_peek(heap, peek)); }
        else {
            var expected_priority = 0;
            var expected_id = -1;
            for id in active.len {
                if active[id] && (expected_id < 0 || priorities[id] < expected_priority || (priorities[id] == expected_priority && id < expected_id)) {
                    expected_priority = priorities[id];
                    expected_id = id;
                }
            }
            assert(fibonacci_heap_peek(heap, peek));
            assert(peek.priority == expected_priority && peek.id == expected_id);
        }
    }
    fibonacci_heap_clear(heap);
    assert(fibonacci_heap_len(heap) == 0 && fibonacci_heap_valid(heap, fibonacci_test_less));

    var cuts = FibonacciHeap<FibonacciTestItem> {};
    fibonacci_heap_init(cuts);
    var cut_handles: FibonacciHeapHandle[>..] = [];
    for id in 256 { cut_handles.push(fibonacci_heap_push(cuts, FibonacciTestItem { priority: id, id: id }, fibonacci_test_less)); }
    var removed = FibonacciTestItem { priority: 0, id: -1 };
    assert(fibonacci_heap_pop(cuts, removed, fibonacci_test_less) && removed.id == 0);
    var target = -1;
    var parent = -1;
    var sibling = -1;
    for index in cuts.nodes.len {
        if !cuts.nodes[index].active || cuts.nodes[index].parent < 0 || cuts.nodes[cuts.nodes[index].parent].parent < 0 || cuts.nodes[cuts.nodes[index].parent].degree < 2 { continue; }
        parent = cuts.nodes[index].parent;
        target = index;
        sibling = cuts.nodes[parent].child;
        for _ in cuts.nodes[parent].degree {
            if sibling != target { break; }
            sibling = cuts.nodes[sibling].right;
        }
        if sibling != target { break; }
    }
    assert(target >= 0 && sibling >= 0 && sibling != target);
    let first_id = cuts.nodes[target].value.id;
    let first_value = FibonacciTestItem { priority: -1000, id: first_id };
    assert(fibonacci_heap_decrease_key(cuts, cut_handles[first_id], first_value, fibonacci_test_less));
    assert(cuts.nodes[parent].mark);
    let second_id = cuts.nodes[sibling].value.id;
    assert(fibonacci_heap_decrease_key(cuts, cut_handles[second_id], FibonacciTestItem { priority: -2000, id: second_id }, fibonacci_test_less));
    assert(cuts.nodes[parent].parent == -1 && !cuts.nodes[parent].mark);
    assert(fibonacci_heap_valid(cuts, fibonacci_test_less));

    var delete_heap = FibonacciHeap<FibonacciTestItem> {};
    fibonacci_heap_init(delete_heap);
    var delete_handles: FibonacciHeapHandle[>..] = [];
    for id in 64 { delete_handles.push(fibonacci_heap_push(delete_heap, FibonacciTestItem { priority: id, id: id }, fibonacci_test_less)); }
    assert(fibonacci_heap_pop(delete_heap, removed, fibonacci_test_less) && removed.id == 0);
    var delete_target = -1;
    for index in delete_heap.nodes.len {
        if delete_heap.nodes[index].active && delete_heap.nodes[index].parent >= 0 { delete_target = index; break; }
    }
    assert(delete_target >= 0);
    let delete_item = delete_heap.nodes[delete_target].value;
    var deleted = FibonacciTestItem { priority: 0, id: -1 };
    assert(fibonacci_heap_delete(delete_heap, delete_handles[delete_item.id], deleted, fibonacci_test_less));
    assert(deleted.priority == delete_item.priority && deleted.id == delete_item.id);
    assert(!fibonacci_heap_decrease_key(delete_heap, delete_handles[delete_item.id], delete_item, fibonacci_test_less));
    assert(fibonacci_heap_valid(delete_heap, fibonacci_test_less));
    var expected_after_delete = 1;
    if delete_item.id == 1 { expected_after_delete = 2; }
    var delete_minimum = FibonacciTestItem { priority: 0, id: -1 };
    assert(fibonacci_heap_peek(delete_heap, delete_minimum));
    assert(delete_minimum.id == expected_after_delete && delete_minimum.priority == expected_after_delete);

    var max_heap = FibonacciHeap<i64> {};
    fibonacci_heap_init(max_heap);
    for value in [2, 9, 4, 9, -1] { fibonacci_heap_push(max_heap, value, fibonacci_less_i64); }
    for expected in [9, 9, 4, 2, -1] {
        var actual: i64 = 0;
        assert(fibonacci_heap_pop(max_heap, actual, fibonacci_less_i64) && actual == expected);
    }
    print("Goose generic Fibonacci heap with cascading decrease-key: ok");
}
