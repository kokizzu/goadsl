import std;

const IMPLICIT_TREAP_DEFAULT_SEED: u64 = 11400714819323198485;

struct ImplicitTreapNode<T> {
    left: i64,
    right: i64,
    priority: u64,
    value: T,
    forward: T,
    backward: T,
    size: i64,
    reversed: bool,
}

root struct ImplicitTreap<T> {
    root: i64 = -1,
    state: u64 = 0,
    identity: T = default<T>(),
    nodes: ImplicitTreapNode<T>[>..] = [],
    free: i64[>..<] = [],
}

fn implicit_treap_next_priority<T>(tree: ImplicitTreap<T>&) -> u64 {
    if tree.state == 0 { tree.state = IMPLICIT_TREAP_DEFAULT_SEED; }
    var state = tree.state;
    state = state ^ (state << 13);
    state = state ^ (state >> 7);
    state = state ^ (state << 17);
    tree.state = state;
    return state;
}

fn implicit_treap_size<T>(tree: ImplicitTreap<T>&, node: i64) -> i64 {
    if node < 0 { return 0; }
    return tree.nodes[node].size;
}

fn implicit_treap_aggregate<T>(tree: ImplicitTreap<T>&, node: i64) -> T {
    if node < 0 { return tree.identity; }
    return tree.nodes[node].forward;
}

fn implicit_treap_allocate<T>(tree: ImplicitTreap<T>&, value: T, priority: u64) -> i64 {
    let node = ImplicitTreapNode<T> {
        left: -1, right: -1, priority: priority, value: value,
        forward: value, backward: value, size: 1, reversed: false,
    };
    if tree.free.len > 0 {
        let index = tree.free.pop();
        tree.nodes[index] = node;
        return index;
    }
    tree.nodes.push(node);
    return tree.nodes.len - 1;
}

fn implicit_treap_release<T>(tree: ImplicitTreap<T>&, node: i64) {
    tree.nodes[node] = ImplicitTreapNode<T> {
        left: -1, right: -1, priority: 0, value: default<T>(),
        forward: tree.identity, backward: tree.identity, size: 0, reversed: false,
    };
    tree.free.push(node);
}

fn implicit_treap_apply_reverse<T>(tree: ImplicitTreap<T>&, node: i64) {
    if node < 0 { return; }
    let left = tree.nodes[node].left;
    tree.nodes[node].left = tree.nodes[node].right;
    tree.nodes[node].right = left;
    let forward = tree.nodes[node].forward;
    tree.nodes[node].forward = tree.nodes[node].backward;
    tree.nodes[node].backward = forward;
    tree.nodes[node].reversed = !tree.nodes[node].reversed;
}

fn implicit_treap_push<T>(tree: ImplicitTreap<T>&, node: i64) {
    if node < 0 || !tree.nodes[node].reversed { return; }
    implicit_treap_apply_reverse(tree, tree.nodes[node].left);
    implicit_treap_apply_reverse(tree, tree.nodes[node].right);
    tree.nodes[node].reversed = false;
}

fn implicit_treap_update<T, Combine: fn(T, T) -> T>(tree: ImplicitTreap<T>&, node: i64) {
    if node < 0 { return; }
    let left = tree.nodes[node].left;
    let right = tree.nodes[node].right;
    tree.nodes[node].size = 1 + implicit_treap_size(tree, left) + implicit_treap_size(tree, right);
    let left_forward = implicit_treap_aggregate(tree, left);
    let right_forward = implicit_treap_aggregate(tree, right);
    let value = tree.nodes[node].value;
    tree.nodes[node].forward = Combine(Combine(left_forward, value), right_forward);
    var left_backward = tree.identity;
    var right_backward = tree.identity;
    if left >= 0 { left_backward = tree.nodes[left].backward; }
    if right >= 0 { right_backward = tree.nodes[right].backward; }
    tree.nodes[node].backward = Combine(Combine(right_backward, value), left_backward);
}

recursive fn implicit_treap_split<T, Combine: fn(T, T) -> T>(tree: ImplicitTreap<T>&, root: i64, count: i64, left_result: i64&, right_result: i64&) {
    if root < 0 { left_result = -1; right_result = -1; return; }
    implicit_treap_push(tree, root);
    let left_child = tree.nodes[root].left;
    let left_size = implicit_treap_size(tree, left_child);
    if count <= left_size {
        var child_left: i64 = -1;
        var child_right: i64 = -1;
        implicit_treap_split(tree, left_child, count, child_left, child_right, Combine);
        tree.nodes[root].left = child_right;
        implicit_treap_update(tree, root, Combine);
        left_result = child_left;
        right_result = root;
    } else {
        var child_left: i64 = -1;
        var child_right: i64 = -1;
        implicit_treap_split(tree, tree.nodes[root].right, count - left_size - 1, child_left, child_right, Combine);
        tree.nodes[root].right = child_left;
        implicit_treap_update(tree, root, Combine);
        left_result = root;
        right_result = child_right;
    }
}

recursive fn implicit_treap_merge<T, Combine: fn(T, T) -> T>(tree: ImplicitTreap<T>&, left: i64, right: i64) -> i64 {
    if left < 0 { return right; }
    if right < 0 { return left; }
    if tree.nodes[left].priority >= tree.nodes[right].priority {
        implicit_treap_push(tree, left);
        tree.nodes[left].right = implicit_treap_merge(tree, tree.nodes[left].right, right, Combine);
        implicit_treap_update(tree, left, Combine);
        return left;
    }
    implicit_treap_push(tree, right);
    tree.nodes[right].left = implicit_treap_merge(tree, left, tree.nodes[right].left, Combine);
    implicit_treap_update(tree, right, Combine);
    return right;
}

fn implicit_treap_init<T, Combine: fn(T, T) -> T>(tree: ImplicitTreap<T>&, values: T[:], identity: T, seed: u64) {
    tree.root = -1;
    tree.state = seed;
    tree.identity = identity;
    tree.nodes = [];
    tree.free = [];
    for value in values {
        let priority = implicit_treap_next_priority(tree);
        let node = implicit_treap_allocate(tree, value, priority);
        tree.root = implicit_treap_merge(tree, tree.root, node, Combine);
    }
}

fn implicit_treap_len<T>(tree: ImplicitTreap<T>&) -> i64 {
    return implicit_treap_size(tree, tree.root);
}

fn implicit_treap_insert<T, Combine: fn(T, T) -> T>(tree: ImplicitTreap<T>&, index: i64, value: T) -> bool {
    let length = implicit_treap_len(tree);
    if index < 0 || index > length { return false; }
    var left: i64 = -1;
    var right: i64 = -1;
    implicit_treap_split(tree, tree.root, index, left, right, Combine);
    let priority = implicit_treap_next_priority(tree);
    let node = implicit_treap_allocate(tree, value, priority);
    tree.root = implicit_treap_merge(tree, implicit_treap_merge(tree, left, node, Combine), right, Combine);
    return true;
}

fn implicit_treap_delete<T, Combine: fn(T, T) -> T>(tree: ImplicitTreap<T>&, index: i64, value: T&) -> bool {
    if index < 0 || index >= implicit_treap_len(tree) { return false; }
    var left: i64 = -1;
    var remainder: i64 = -1;
    var removed: i64 = -1;
    var right: i64 = -1;
    implicit_treap_split(tree, tree.root, index, left, remainder, Combine);
    implicit_treap_split(tree, remainder, 1, removed, right, Combine);
    assert(removed >= 0);
    value = tree.nodes[removed].value;
    tree.root = implicit_treap_merge(tree, left, right, Combine);
    implicit_treap_release(tree, removed);
    return true;
}

fn implicit_treap_at<T>(tree: ImplicitTreap<T>&, index: i64, value: T&) -> bool {
    if index < 0 || index >= implicit_treap_len(tree) { return false; }
    var node = tree.root;
    var offset = index;
    while node >= 0 {
        implicit_treap_push(tree, node);
        let left_size = implicit_treap_size(tree, tree.nodes[node].left);
        if offset < left_size { node = tree.nodes[node].left; }
        else if offset == left_size { value = tree.nodes[node].value; return true; }
        else { offset -= left_size + 1; node = tree.nodes[node].right; }
    }
    return false;
}

recursive fn implicit_treap_set_node<T, Combine: fn(T, T) -> T>(tree: ImplicitTreap<T>&, node: i64, index: i64, value: T) {
    implicit_treap_push(tree, node);
    let left_size = implicit_treap_size(tree, tree.nodes[node].left);
    if index < left_size {
        implicit_treap_set_node(tree, tree.nodes[node].left, index, value, Combine);
    } else if index == left_size {
        tree.nodes[node].value = value;
    } else {
        implicit_treap_set_node(tree, tree.nodes[node].right, index - left_size - 1, value, Combine);
    }
    implicit_treap_update(tree, node, Combine);
}

fn implicit_treap_set<T, Combine: fn(T, T) -> T>(tree: ImplicitTreap<T>&, index: i64, value: T) -> bool {
    if index < 0 || index >= implicit_treap_len(tree) { return false; }
    implicit_treap_set_node(tree, tree.root, index, value, Combine);
    return true;
}

fn implicit_treap_reverse<T, Combine: fn(T, T) -> T>(tree: ImplicitTreap<T>&, start: i64, end: i64) -> bool {
    let length = implicit_treap_len(tree);
    if start < 0 || start > end || end > length { return false; }
    if start == end { return true; }
    var left: i64 = -1;
    var remainder: i64 = -1;
    var middle: i64 = -1;
    var right: i64 = -1;
    implicit_treap_split(tree, tree.root, start, left, remainder, Combine);
    implicit_treap_split(tree, remainder, end - start, middle, right, Combine);
    implicit_treap_apply_reverse(tree, middle);
    tree.root = implicit_treap_merge(tree, left, implicit_treap_merge(tree, middle, right, Combine), Combine);
    return true;
}

fn implicit_treap_fold<T, Combine: fn(T, T) -> T>(tree: ImplicitTreap<T>&, start: i64, end: i64, result: T&) -> bool {
    let length = implicit_treap_len(tree);
    if start < 0 || start > end || end > length { return false; }
    if start == end { result = tree.identity; return true; }
    var left: i64 = -1;
    var remainder: i64 = -1;
    var middle: i64 = -1;
    var right: i64 = -1;
    implicit_treap_split(tree, tree.root, start, left, remainder, Combine);
    implicit_treap_split(tree, remainder, end - start, middle, right, Combine);
    assert(middle >= 0);
    result = tree.nodes[middle].forward;
    tree.root = implicit_treap_merge(tree, left, implicit_treap_merge(tree, middle, right, Combine), Combine);
    return true;
}

fn implicit_treap_all_fold<T>(tree: ImplicitTreap<T>&) -> T {
    return implicit_treap_aggregate(tree, tree.root);
}

struct SequenceFold { code: i64, length: i64 }

fn sequence_fold_combine(left: SequenceFold, right: SequenceFold) -> SequenceFold {
    var scale: i64 = 1;
    for _ in right.length { scale *= 10; }
    return SequenceFold { code: left.code * scale + right.code, length: left.length + right.length };
}

fn sequence_fold_item(value: i64) -> SequenceFold { return SequenceFold { code: value, length: 1 }; }

fn sequence_fold_reference(values: SequenceFold[:], start: i64, end: i64) -> SequenceFold {
    var result = SequenceFold { code: 0, length: 0 };
    for index in start..end { result = sequence_fold_combine(result, values[index]); }
    return result;
}

fn implicit_treap_random(state: u64&) -> u64 {
    if state == 0 { state = IMPLICIT_TREAP_DEFAULT_SEED; }
    state = state ^ (state << 13);
    state = state ^ (state >> 7);
    state = state ^ (state << 17);
    return state;
}

fn main() {
    var tree = ImplicitTreap<SequenceFold> {};
    let input: SequenceFold[>..] = [sequence_fold_item(1), sequence_fold_item(2), sequence_fold_item(3), sequence_fold_item(4)];
    let identity = SequenceFold { code: 0, length: 0 };
    implicit_treap_init(tree, input, identity, 123, sequence_fold_combine);
    assert(implicit_treap_len(tree) == 4);
    assert(implicit_treap_all_fold(tree).code == 1234 && implicit_treap_all_fold(tree).length == 4);
    var result = SequenceFold { code: -1, length: -1 };
    assert(implicit_treap_fold(tree, 1, 4, result, sequence_fold_combine));
    assert(result.code == 234 && result.length == 3);
    assert(implicit_treap_reverse(tree, 1, 4, sequence_fold_combine));
    assert(implicit_treap_all_fold(tree).code == 1432);
    assert(implicit_treap_insert(tree, 2, sequence_fold_item(5), sequence_fold_combine));
    assert(implicit_treap_all_fold(tree).code == 14532);
    var removed = SequenceFold { code: -1, length: -1 };
    assert(implicit_treap_delete(tree, 3, removed, sequence_fold_combine));
    assert(removed.code == 3 && implicit_treap_all_fold(tree).code == 1452);
    assert(implicit_treap_set(tree, 2, sequence_fold_item(9), sequence_fold_combine));
    assert(implicit_treap_all_fold(tree).code == 1492);
    var at_value = SequenceFold { code: -1, length: -1 };
    assert(implicit_treap_at(tree, 2, at_value) && at_value.code == 9);
    assert(implicit_treap_fold(tree, 1, 3, result, sequence_fold_combine));
    assert(result.code == 49 && result.length == 2);
    assert(implicit_treap_fold(tree, 3, 3, result, sequence_fold_combine));
    assert(result.code == 0 && result.length == 0);
    assert(!implicit_treap_reverse(tree, -1, 1, sequence_fold_combine));
    assert(!implicit_treap_reverse(tree, 3, 2, sequence_fold_combine));
    assert(!implicit_treap_insert(tree, 5, sequence_fold_item(6), sequence_fold_combine));
    assert(!implicit_treap_set(tree, -1, sequence_fold_item(6), sequence_fold_combine));
    removed = SequenceFold { code: 88, length: 88 };
    assert(!implicit_treap_delete(tree, 4, removed, sequence_fold_combine));
    assert(removed.code == 88 && removed.length == 88 && implicit_treap_all_fold(tree).code == 1492);

    var random_tree = ImplicitTreap<SequenceFold> {};
    let empty: SequenceFold[>..] = [];
    implicit_treap_init(random_tree, empty, identity, 20261204, sequence_fold_combine);
    var reference: SequenceFold[>..] = [];
    var random_state: u64 = 20261204;
    for step in 1000 {
        let choice = implicit_treap_random(random_state) % 5;
        if choice == 0 && reference.len < 12 {
            let index = (implicit_treap_random(random_state) % ((reference.len + 1) as u64)) as i64;
            let value = sequence_fold_item((implicit_treap_random(random_state) % 10) as i64);
            assert(implicit_treap_insert(random_tree, index, value, sequence_fold_combine));
            reference.push(identity);
            var cursor = reference.len - 1;
            while cursor > index { reference[cursor] = reference[cursor - 1]; cursor -= 1; }
            reference[index] = value;
        } else if choice == 1 && reference.len > 0 {
            let index = (implicit_treap_random(random_state) % (reference.len as u64)) as i64;
            assert(implicit_treap_delete(random_tree, index, removed, sequence_fold_combine));
            for cursor in index..reference.len - 1 { reference[cursor] = reference[cursor + 1]; }
            reference.pop();
        } else if choice == 2 && reference.len > 0 {
            let index = (implicit_treap_random(random_state) % (reference.len as u64)) as i64;
            let value = sequence_fold_item((implicit_treap_random(random_state) % 10) as i64);
            assert(implicit_treap_set(random_tree, index, value, sequence_fold_combine));
            reference[index] = value;
        } else if choice == 3 {
            let start = (implicit_treap_random(random_state) % ((reference.len + 1) as u64)) as i64;
            let end = start + (implicit_treap_random(random_state) % ((reference.len - start + 1) as u64)) as i64;
            assert(implicit_treap_reverse(random_tree, start, end, sequence_fold_combine));
            var left = start;
            var right = end - 1;
            while left < right { swap(reference[left], reference[right]); left += 1; right -= 1; }
        } else if reference.len > 0 {
            let start = (implicit_treap_random(random_state) % ((reference.len + 1) as u64)) as i64;
            let end = start + (implicit_treap_random(random_state) % ((reference.len - start + 1) as u64)) as i64;
            assert(implicit_treap_fold(random_tree, start, end, result, sequence_fold_combine));
            let expected = sequence_fold_reference(reference, start, end);
            assert(result.code == expected.code && result.length == expected.length);
        }
        let expected_all = sequence_fold_reference(reference, 0, reference.len);
        let got_all = implicit_treap_all_fold(random_tree);
        assert(implicit_treap_len(random_tree) == reference.len);
        assert(got_all.code == expected_all.code && got_all.length == expected_all.length);
        for index in reference.len {
            assert(implicit_treap_at(random_tree, index, at_value));
            assert(at_value.code == reference[index].code && at_value.length == reference[index].length);
        }
    }
    print("Goose generic implicit treap: ok");
}
