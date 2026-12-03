import std;

struct Deque<T> { values: T[>..<] }
struct Queue<T> { values: T[>..<] }
struct Heap<T> { values: T[>..<] }

struct VChunk<T> { values: T[64], used: i64 }
struct VList<T> { length: i64, chunks: VChunk<T>[>..] }

struct UBlock<T> { values: T[32], used: i64 }
struct UnrolledList<T> { length: i64, blocks: UBlock<T>[>..] }

struct ListNode<T> { value: T, prev: i64, next: i64 }
struct LinkedList<T> { head: i64, tail: i64, length: i64, free_head: i64, nodes: ListNode<T>[>..] }
struct CircularList<T> { head: i64, length: i64, free_head: i64, nodes: ListNode<T>[>..] }
struct SinglyList<T> { head: i64, tail: i64, length: i64, free_head: i64, nodes: ListNode<T>[>..] }
struct CircularSinglyList<T> { head: i64, tail: i64, length: i64, free_head: i64, nodes: ListNode<T>[>..] }

fn deque_push_back<T>(deque: Deque<T>&, value: T) { deque.values.push(value); }
fn deque_push_front<T>(deque: Deque<T>&, value: T) { deque.values.insert_at(0, value); }
fn deque_pop_front<T>(deque: Deque<T>&) -> T {
    assert(deque.values.len > 0);
    return deque.values.remove_at(0);
}
fn deque_pop_back<T>(deque: Deque<T>&) -> T {
    assert(deque.values.len > 0);
    return deque.values.pop();
}
fn deque_len<T>(deque: Deque<T>&) -> i64 { return deque.values.len; }

fn queue_push<T>(queue: Queue<T>&, value: T) { queue.values.push(value); }
fn queue_pop<T>(queue: Queue<T>&) -> T {
    assert(queue.values.len > 0);
    return queue.values.remove_at(0);
}

fn binary_heap_push<T, F: fn(T, T) -> bool>(heap: Heap<T>&, value: T) {
    heap.values.push(value);
    var child = heap.values.len - 1;
    while child > 0 {
        let parent = (child - 1) / 2;
        if !F(heap.values[child], heap.values[parent]) { break; }
        swap(heap.values[child], heap.values[parent]);
        child = parent;
    }
}

fn binary_heap_pop<T, F: fn(T, T) -> bool>(heap: Heap<T>&) -> T {
    assert(heap.values.len > 0);
    let result = heap.values[0];
    let last = heap.values.pop();
    if heap.values.len == 0 { return result; }
    heap.values[0] = last;
    var parent = 0;
    loop {
        let left = parent * 2 + 1;
        if left >= heap.values.len { break; }
        var best = left;
        let right = left + 1;
        if right < heap.values.len && F(heap.values[right], heap.values[left]) { best = right; }
        if !F(heap.values[best], heap.values[parent]) { break; }
        swap(heap.values[parent], heap.values[best]);
        parent = best;
    }
    return result;
}

fn vlist_append<T>(list: VList<T>&, value: T) {
    if list.chunks.len == 0 || list.chunks[list.chunks.len - 1].used == 64 {
        list.chunks.push(default<VChunk<T>>());
    }
    let chunk = list.chunks.len - 1;
    let offset = list.chunks[chunk].used;
    list.chunks[chunk].values[offset] = value;
    list.chunks[chunk].used += 1;
    list.length += 1;
}

fn vlist_at<T>(list: VList<T>&, index: i64) -> T {
    assert(index >= 0 && index < list.length);
    return list.chunks[index / 64].values[index % 64];
}

fn vlist_set<T>(list: VList<T>&, index: i64, value: T) -> bool {
    if index < 0 || index >= list.length { return false; }
    list.chunks[index / 64].values[index % 64] = value;
    return true;
}

fn unrolled_insert<T>(list: UnrolledList<T>&, index: i64, value: T) -> bool {
    if index < 0 || index > list.length { return false; }
    if list.blocks.len == 0 { list.blocks.push(default<UBlock<T>>()); }
    var block_index = 0;
    var base = 0;
    while block_index + 1 < list.blocks.len && index > base + list.blocks[block_index].used {
        base += list.blocks[block_index].used;
        block_index += 1;
    }
    var offset = index - base;
    if list.blocks[block_index].used == 32 {
        var right = default<UBlock<T>>();
        for i in 16..32 { right.values[i - 16] = list.blocks[block_index].values[i]; }
        right.used = 16;
        list.blocks[block_index].used = 16;
        list.blocks.insert_at(block_index + 1, right);
        if offset >= 16 { block_index += 1; offset -= 16; }
    }
    var move = list.blocks[block_index].used;
    while move > offset {
        list.blocks[block_index].values[move] = list.blocks[block_index].values[move - 1];
        move -= 1;
    }
    list.blocks[block_index].values[offset] = value;
    list.blocks[block_index].used += 1;
    list.length += 1;
    return true;
}

fn unrolled_at<T>(list: UnrolledList<T>&, index: i64) -> T {
    assert(index >= 0 && index < list.length);
    var base = 0;
    for block_index in list.blocks.len {
        let count = list.blocks[block_index].used;
        if index < base + count { return list.blocks[block_index].values[index - base]; }
        base += count;
    }
    abort("unrolled list index invariant failed");
}

fn unrolled_remove<T>(list: UnrolledList<T>&, index: i64) -> T {
    assert(index >= 0 && index < list.length);
    var base = 0;
    var block_index = 0;
    while block_index < list.blocks.len && index >= base + list.blocks[block_index].used {
        base += list.blocks[block_index].used;
        block_index += 1;
    }
    let offset = index - base;
    let result = list.blocks[block_index].values[offset];
    var move = offset;
    while move + 1 < list.blocks[block_index].used {
        list.blocks[block_index].values[move] = list.blocks[block_index].values[move + 1];
        move += 1;
    }
    list.blocks[block_index].used -= 1;
    list.length -= 1;
    if list.blocks[block_index].used == 0 && list.blocks.len > 1 { list.blocks.remove_at(block_index); }
    return result;
}

fn linked_alloc<T>(list: LinkedList<T>&, value: T, prev: i64, next: i64) -> i64 {
    if list.free_head >= 0 {
        let index = list.free_head;
        list.free_head = list.nodes[index].next;
        list.nodes[index] = ListNode<T> { value: value, prev: prev, next: next };
        return index;
    }
    list.nodes.push(ListNode<T> { value: value, prev: prev, next: next });
    return list.nodes.len - 1;
}

fn linked_free<T>(list: LinkedList<T>&, index: i64) {
    list.nodes[index].prev = -1;
    list.nodes[index].next = list.free_head;
    list.free_head = index;
}

fn linked_push_front<T>(list: LinkedList<T>&, value: T) {
    let index = linked_alloc(list, value, -1, list.head);
    if list.head >= 0 { list.nodes[list.head].prev = index; }
    else { list.tail = index; }
    list.head = index;
    list.length += 1;
}

fn linked_push_back<T>(list: LinkedList<T>&, value: T) {
    let index = linked_alloc(list, value, list.tail, -1);
    if list.tail >= 0 { list.nodes[list.tail].next = index; }
    else { list.head = index; }
    list.tail = index;
    list.length += 1;
}

fn linked_at<T>(list: LinkedList<T>&, index: i64) -> T {
    assert(index >= 0 && index < list.length);
    var node = list.head;
    for _ in index { node = list.nodes[node].next; }
    return list.nodes[node].value;
}

fn linked_insert<T>(list: LinkedList<T>&, index: i64, value: T) -> bool {
    if index < 0 || index > list.length { return false; }
    if index == 0 { linked_push_front(list, value); return true; }
    if index == list.length { linked_push_back(list, value); return true; }
    var next = list.head;
    for _ in index { next = list.nodes[next].next; }
    let prev = list.nodes[next].prev;
    let added = linked_alloc(list, value, prev, next);
    list.nodes[prev].next = added;
    list.nodes[next].prev = added;
    list.length += 1;
    return true;
}

fn linked_remove<T>(list: LinkedList<T>&, index: i64) -> T {
    assert(index >= 0 && index < list.length);
    var node = list.head;
    for _ in index { node = list.nodes[node].next; }
    let value = list.nodes[node].value;
    let prev = list.nodes[node].prev;
    let next = list.nodes[node].next;
    if prev >= 0 { list.nodes[prev].next = next; } else { list.head = next; }
    if next >= 0 { list.nodes[next].prev = prev; } else { list.tail = prev; }
    list.length -= 1;
    linked_free(list, node);
    return value;
}

fn circular_alloc<T>(list: CircularList<T>&, value: T, prev: i64, next: i64) -> i64 {
    if list.free_head >= 0 {
        let index = list.free_head;
        list.free_head = list.nodes[index].next;
        list.nodes[index] = ListNode<T> { value: value, prev: prev, next: next };
        return index;
    }
    list.nodes.push(ListNode<T> { value: value, prev: prev, next: next });
    return list.nodes.len - 1;
}

fn circular_free<T>(list: CircularList<T>&, index: i64) {
    list.nodes[index].prev = -1;
    list.nodes[index].next = list.free_head;
    list.free_head = index;
}

fn circular_push_front<T>(list: CircularList<T>&, value: T) {
    if list.length == 0 {
        let index = circular_alloc(list, value, 0, 0);
        list.nodes[index].prev = index;
        list.nodes[index].next = index;
        list.head = index;
    } else {
        let tail = list.nodes[list.head].prev;
        let index = circular_alloc(list, value, tail, list.head);
        list.nodes[tail].next = index;
        list.nodes[list.head].prev = index;
        list.head = index;
    }
    list.length += 1;
}

fn circular_push_back<T>(list: CircularList<T>&, value: T) {
    if list.length == 0 {
        let index = circular_alloc(list, value, 0, 0);
        list.nodes[index].prev = index;
        list.nodes[index].next = index;
        list.head = index;
    } else {
        let tail = list.nodes[list.head].prev;
        let index = circular_alloc(list, value, tail, list.head);
        list.nodes[tail].next = index;
        list.nodes[list.head].prev = index;
    }
    list.length += 1;
}

fn circular_at<T>(list: CircularList<T>&, index: i64) -> T {
    assert(index >= 0 && index < list.length);
    var node = list.head;
    for _ in index { node = list.nodes[node].next; }
    return list.nodes[node].value;
}

fn circular_rotate_forward<T>(list: CircularList<T>&) -> bool {
    if list.length == 0 { return false; }
    list.head = list.nodes[list.head].next;
    return true;
}

fn circular_rotate_backward<T>(list: CircularList<T>&) -> bool {
    if list.length == 0 { return false; }
    list.head = list.nodes[list.head].prev;
    return true;
}

fn circular_remove<T>(list: CircularList<T>&, index: i64) -> T {
    assert(index >= 0 && index < list.length);
    var node = list.head;
    for _ in index { node = list.nodes[node].next; }
    let value = list.nodes[node].value;
    if list.length == 1 {
        list.head = -1;
    } else {
        let prev = list.nodes[node].prev;
        let next = list.nodes[node].next;
        list.nodes[prev].next = next;
        list.nodes[next].prev = prev;
        if node == list.head { list.head = next; }
    }
    list.length -= 1;
    circular_free(list, node);
    return value;
}

fn singly_alloc<T>(list: SinglyList<T>&, value: T, next: i64) -> i64 {
    if list.free_head >= 0 {
        let index = list.free_head;
        list.free_head = list.nodes[index].next;
        list.nodes[index] = ListNode<T> { value: value, prev: -1, next: next };
        return index;
    }
    list.nodes.push(ListNode<T> { value: value, prev: -1, next: next });
    return list.nodes.len - 1;
}

fn singly_free<T>(list: SinglyList<T>&, index: i64) {
    list.nodes[index].next = list.free_head;
    list.free_head = index;
}

fn singly_push_front<T>(list: SinglyList<T>&, value: T) {
    let index = singly_alloc(list, value, list.head);
    list.head = index;
    if list.length == 0 { list.tail = index; }
    list.length += 1;
}

fn singly_push_back<T>(list: SinglyList<T>&, value: T) {
    let index = singly_alloc(list, value, -1);
    if list.length == 0 { list.head = index; }
    else { list.nodes[list.tail].next = index; }
    list.tail = index;
    list.length += 1;
}

fn singly_at<T>(list: SinglyList<T>&, index: i64) -> T {
    assert(index >= 0 && index < list.length);
    var node = list.head;
    for _ in index { node = list.nodes[node].next; }
    return list.nodes[node].value;
}

fn singly_insert<T>(list: SinglyList<T>&, index: i64, value: T) -> bool {
    if index < 0 || index > list.length { return false; }
    if index == 0 { singly_push_front(list, value); return true; }
    if index == list.length { singly_push_back(list, value); return true; }
    var prev = list.head;
    for _ in 1..index { prev = list.nodes[prev].next; }
    let added = singly_alloc(list, value, list.nodes[prev].next);
    list.nodes[prev].next = added;
    list.length += 1;
    return true;
}

fn singly_remove<T>(list: SinglyList<T>&, index: i64) -> T {
    assert(index >= 0 && index < list.length);
    var node = list.head;
    var prev = -1;
    for _ in index { prev = node; node = list.nodes[node].next; }
    let value = list.nodes[node].value;
    let next = list.nodes[node].next;
    if prev >= 0 { list.nodes[prev].next = next; } else { list.head = next; }
    if node == list.tail { list.tail = prev; }
    list.length -= 1;
    singly_free(list, node);
    return value;
}

fn circular_singly_alloc<T>(list: CircularSinglyList<T>&, value: T, next: i64) -> i64 {
    if list.free_head >= 0 {
        let index = list.free_head;
        list.free_head = list.nodes[index].next;
        list.nodes[index] = ListNode<T> { value: value, prev: -1, next: next };
        return index;
    }
    list.nodes.push(ListNode<T> { value: value, prev: -1, next: next });
    return list.nodes.len - 1;
}

fn circular_singly_free<T>(list: CircularSinglyList<T>&, index: i64) {
    list.nodes[index].next = list.free_head;
    list.free_head = index;
}

fn circular_singly_push_front<T>(list: CircularSinglyList<T>&, value: T) {
    if list.length == 0 {
        let index = circular_singly_alloc(list, value, 0);
        list.nodes[index].next = index;
        list.head = index;
        list.tail = index;
    } else {
        let index = circular_singly_alloc(list, value, list.head);
        list.nodes[list.tail].next = index;
        list.head = index;
    }
    list.length += 1;
}

fn circular_singly_push_back<T>(list: CircularSinglyList<T>&, value: T) {
    if list.length == 0 {
        let index = circular_singly_alloc(list, value, 0);
        list.nodes[index].next = index;
        list.head = index;
        list.tail = index;
    } else {
        let index = circular_singly_alloc(list, value, list.head);
        list.nodes[list.tail].next = index;
        list.tail = index;
    }
    list.length += 1;
}

fn circular_singly_at<T>(list: CircularSinglyList<T>&, index: i64) -> T {
    assert(index >= 0 && index < list.length);
    var node = list.head;
    for _ in index { node = list.nodes[node].next; }
    return list.nodes[node].value;
}

fn circular_singly_pop_front<T>(list: CircularSinglyList<T>&) -> T {
    assert(list.length > 0);
    let node = list.head;
    let value = list.nodes[node].value;
    if list.length == 1 { list.head = -1; list.tail = -1; }
    else { list.head = list.nodes[node].next; list.nodes[list.tail].next = list.head; }
    list.length -= 1;
    circular_singly_free(list, node);
    return value;
}

fn circular_singly_pop_back<T>(list: CircularSinglyList<T>&) -> T {
    assert(list.length > 0);
    if list.length == 1 { return circular_singly_pop_front(list); }
    var prev = list.head;
    while list.nodes[prev].next != list.tail { prev = list.nodes[prev].next; }
    let node = list.tail;
    let value = list.nodes[node].value;
    list.tail = prev;
    list.nodes[prev].next = list.head;
    list.length -= 1;
    circular_singly_free(list, node);
    return value;
}

fn circular_singly_rotate_forward<T>(list: CircularSinglyList<T>&) -> bool {
    if list.length == 0 { return false; }
    list.head = list.nodes[list.head].next;
    list.tail = list.nodes[list.tail].next;
    return true;
}

fn less_i64(a: i64, b: i64) -> bool { a < b }

fn main() {
    var deque = Deque<i64> { .. };
    deque_push_back(deque, 2);
    deque_push_front(deque, 1);
    deque_push_back(deque, 3);
    assert(deque_len(deque) == 3);
    assert(deque_pop_front(deque) == 1);
    assert(deque_pop_back(deque) == 3);
    assert(deque_pop_front(deque) == 2);

    var queue = Queue<i64> { .. };
    queue_push(queue, 10);
    queue_push(queue, 20);
    assert(queue_pop(queue) == 10);
    assert(queue_pop(queue) == 20);

    var heap = Heap<i64> { .. };
    for value in [7, 2, 9, -1, 2] { binary_heap_push(heap, value, less_i64); }
    for expected in [-1, 2, 2, 7, 9] { assert(binary_heap_pop(heap, less_i64) == expected); }

    var vector = VList<i64> { .. };
    for value in 0..150 { vlist_append(vector, value); }
    assert(vector.length == 150);
    assert(vlist_at(vector, 0) == 0);
    assert(vlist_at(vector, 64) == 64);
    assert(vlist_at(vector, 149) == 149);
    assert(vlist_set(vector, 64, -64));
    assert(vlist_at(vector, 64) == -64);

    var unrolled = UnrolledList<i64> { .. };
    for value in 0..90 { assert(unrolled_insert(unrolled, unrolled.length, value)); }
    assert(unrolled.length == 90);
    assert(unrolled_at(unrolled, 0) == 0);
    assert(unrolled_at(unrolled, 89) == 89);
    assert(unrolled_insert(unrolled, 32, -1));
    assert(unrolled_at(unrolled, 32) == -1);
    assert(unrolled_remove(unrolled, 32) == -1);
    assert(unrolled.length == 90);
    var linked = LinkedList<i64> { head: -1, tail: -1, length: 0, free_head: -1, nodes: [] };
    linked_push_back(linked, 2);
    linked_push_front(linked, 1);
    linked_push_back(linked, 4);
    assert(linked_insert(linked, 2, 3));
    assert(linked.length == 4 && linked_at(linked, 0) == 1 && linked_at(linked, 3) == 4);
    assert(linked_remove(linked, 2) == 3);
    linked_push_back(linked, 5);
    assert(linked_at(linked, 3) == 5);

    var circular = CircularList<i64> { head: -1, length: 0, free_head: -1, nodes: [] };
    circular_push_back(circular, 1);
    circular_push_back(circular, 2);
    circular_push_back(circular, 3);
    assert(circular_rotate_forward(circular));
    assert(circular_at(circular, 0) == 2 && circular_at(circular, 2) == 1);
    assert(circular_remove(circular, 1) == 3);
    assert(circular.length == 2 && circular_at(circular, 1) == 1);

    var singly = SinglyList<i64> { head: -1, tail: -1, length: 0, free_head: -1, nodes: [] };
    singly_push_back(singly, 2);
    singly_push_front(singly, 1);
    singly_push_back(singly, 4);
    assert(singly_insert(singly, 2, 3));
    assert(singly.length == 4 && singly_at(singly, 0) == 1 && singly_at(singly, 3) == 4);
    assert(singly_remove(singly, 2) == 3);
    singly_push_back(singly, 5);
    assert(singly_at(singly, 3) == 5);

    var circular_singly = CircularSinglyList<i64> { head: -1, tail: -1, length: 0, free_head: -1, nodes: [] };
    circular_singly_push_back(circular_singly, 1);
    circular_singly_push_back(circular_singly, 2);
    circular_singly_push_front(circular_singly, 0);
    assert(circular_singly_at(circular_singly, 0) == 0 && circular_singly_at(circular_singly, 2) == 2);
    assert(circular_singly_rotate_forward(circular_singly));
    assert(circular_singly_at(circular_singly, 0) == 1);
    assert(circular_singly_pop_back(circular_singly) == 0);
    assert(circular_singly_pop_front(circular_singly) == 1);
    assert(circular_singly.length == 1 && circular_singly_at(circular_singly, 0) == 2);
    print("Goose generic collections: ok");
}
