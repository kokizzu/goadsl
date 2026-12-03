import std;

const MAX_PERSISTENT_SEGMENT_TREE_LENGTH: i64 = 4611686018427387904;

struct PersistentSegmentNode<T> { left: i64, right: i64, value: T }

fn persistent_add_i64(left: i64, right: i64) -> i64 { return left + right; }

root struct PersistentSegmentTree<T> {
    length: i64 = 0,
    zero: T = default<T>(),
    nodes: PersistentSegmentNode<T>[>..] = [],
    roots: i64[>..] = [],
}

recursive fn persistent_segment_tree_build<T, Combine: fn(T, T) -> T>(tree: PersistentSegmentTree<T>&, values: T[:], start: i64, end: i64) -> i64 {
    if end - start == 1 {
        let node_id = tree.nodes.len;
        tree.nodes.push(PersistentSegmentNode<T> { left: -1, right: -1, value: values[start] });
        return node_id;
    }
    let middle = start + (end - start) / 2;
    let left = persistent_segment_tree_build(tree, values, start, middle, Combine);
    let right = persistent_segment_tree_build(tree, values, middle, end, Combine);
    let value = Combine(tree.nodes[left].value, tree.nodes[right].value);
    let node_id = tree.nodes.len;
    tree.nodes.push(PersistentSegmentNode<T> { left: left, right: right, value: value });
    return node_id;
}

fn persistent_segment_tree_init<T, Combine: fn(T, T) -> T>(tree: PersistentSegmentTree<T>&, values: T[:], zero: T) -> bool {
    if values.len > MAX_PERSISTENT_SEGMENT_TREE_LENGTH { return false; }
    tree.length = values.len;
    tree.zero = zero;
    tree.nodes = [];
    tree.roots = [];
    var root = -1;
    if values.len > 0 { root = persistent_segment_tree_build(tree, values, 0, values.len, Combine); }
    tree.roots.push(root);
    return true;
}

fn persistent_segment_tree_len<T>(tree: PersistentSegmentTree<T>&) -> i64 { return tree.length; }
fn persistent_segment_tree_version_count<T>(tree: PersistentSegmentTree<T>&) -> i64 { return tree.roots.len; }

recursive fn persistent_segment_tree_set_node<T, Combine: fn(T, T) -> T>(tree: PersistentSegmentTree<T>&, node_id: i64, start: i64, end: i64, index: i64, value: T) -> i64 {
    var node = tree.nodes[node_id];
    if end - start == 1 {
        node.value = value;
        let new_id = tree.nodes.len;
        tree.nodes.push(node);
        return new_id;
    }
    let middle = start + (end - start) / 2;
    if index < middle {
        node.left = persistent_segment_tree_set_node(tree, node.left, start, middle, index, value, Combine);
    } else {
        node.right = persistent_segment_tree_set_node(tree, node.right, middle, end, index, value, Combine);
    }
    node.value = Combine(tree.nodes[node.left].value, tree.nodes[node.right].value);
    let new_id = tree.nodes.len;
    tree.nodes.push(node);
    return new_id;
}

fn persistent_segment_tree_set<T, Combine: fn(T, T) -> T>(tree: PersistentSegmentTree<T>&, version: i64, index: i64, value: T, new_version: i64&) -> bool {
    if version < 0 || version >= tree.roots.len || index < 0 || index >= tree.length { return false; }
    let new_root = persistent_segment_tree_set_node(tree, tree.roots[version], 0, tree.length, index, value, Combine);
    tree.roots.push(new_root);
    new_version = tree.roots.len - 1;
    return true;
}

recursive fn persistent_segment_tree_query_node<T, Combine: fn(T, T) -> T>(tree: PersistentSegmentTree<T>&, node_id: i64, start: i64, end: i64, query_start: i64, query_end: i64) -> T {
    if query_start <= start && end <= query_end { return tree.nodes[node_id].value; }
    let middle = start + (end - start) / 2;
    if query_end <= middle {
        return persistent_segment_tree_query_node(tree, tree.nodes[node_id].left, start, middle, query_start, query_end, Combine);
    }
    if query_start >= middle {
        return persistent_segment_tree_query_node(tree, tree.nodes[node_id].right, middle, end, query_start, query_end, Combine);
    }
    let left = persistent_segment_tree_query_node(tree, tree.nodes[node_id].left, start, middle, query_start, middle, Combine);
    let right = persistent_segment_tree_query_node(tree, tree.nodes[node_id].right, middle, end, middle, query_end, Combine);
    return Combine(left, right);
}

fn persistent_segment_tree_prod<T, Combine: fn(T, T) -> T>(tree: PersistentSegmentTree<T>&, version: i64, start: i64, end: i64, result: T&) -> bool {
    if version < 0 || version >= tree.roots.len || start < 0 || start > end || end > tree.length { return false; }
    if start == end { result = tree.zero; return true; }
    result = persistent_segment_tree_query_node(tree, tree.roots[version], 0, tree.length, start, end, Combine);
    return true;
}

fn persistent_segment_tree_get<T, Combine: fn(T, T) -> T>(tree: PersistentSegmentTree<T>&, version: i64, index: i64, result: T&) -> bool {
    if index < 0 || index >= tree.length { return false; }
    return persistent_segment_tree_prod(tree, version, index, index + 1, result, Combine);
}

struct Transform { multiplier: i64, shift: i64 }
fn persistent_compose(first: Transform, second: Transform) -> Transform {
    return Transform { multiplier: first.multiplier * second.multiplier, shift: first.shift * second.multiplier + second.shift };
}

fn main() {
    let values: i64[>..] = [1, 2, 3, 4];
    var tree = PersistentSegmentTree<i64> {};
    assert(persistent_segment_tree_init(tree, values, 0, persistent_add_i64));
    var total = -1;
    assert(persistent_segment_tree_prod(tree, 0, 0, 4, total, persistent_add_i64) && total == 10);
    var version_one = -1;
    assert(persistent_segment_tree_set(tree, 0, 1, 20, version_one, persistent_add_i64) && version_one == 1);
    var version_two = -1;
    assert(persistent_segment_tree_set(tree, 0, 2, 30, version_two, persistent_add_i64) && version_two == 2);
    assert(persistent_segment_tree_prod(tree, 0, 0, 4, total, persistent_add_i64) && total == 10);
    assert(persistent_segment_tree_prod(tree, version_one, 0, 4, total, persistent_add_i64) && total == 28);
    assert(persistent_segment_tree_prod(tree, version_two, 0, 4, total, persistent_add_i64) && total == 37);
    assert(persistent_segment_tree_get(tree, version_one, 1, total, persistent_add_i64) && total == 20);
    assert(persistent_segment_tree_prod(tree, version_two, 2, 2, total, persistent_add_i64) && total == 0);
    let before_invalid = persistent_segment_tree_version_count(tree);
    assert(!persistent_segment_tree_set(tree, 0, -1, 99, version_two, persistent_add_i64));
    assert(!persistent_segment_tree_prod(tree, 4, 0, 0, total, persistent_add_i64));
    assert(persistent_segment_tree_version_count(tree) == before_invalid);

    let transforms: Transform[>..] = [
        Transform { multiplier: 1, shift: 1 }, Transform { multiplier: 2, shift: 0 },
        Transform { multiplier: 1, shift: 3 },
    ];
    var ordered = PersistentSegmentTree<Transform> {};
    assert(persistent_segment_tree_init(ordered, transforms, Transform { multiplier: 1, shift: 0 }, persistent_compose));
    var combined = Transform { multiplier: 0, shift: 0 };
    assert(persistent_segment_tree_prod(ordered, 0, 0, 3, combined, persistent_compose));
    assert(combined.multiplier == 2 && combined.shift == 5);

    let empty: i64[>..] = [];
    var empty_tree = PersistentSegmentTree<i64> {};
    assert(persistent_segment_tree_init(empty_tree, empty, 7, persistent_add_i64));
    assert(persistent_segment_tree_prod(empty_tree, 0, 0, 0, total, persistent_add_i64) && total == 7);
    assert(!persistent_segment_tree_set(empty_tree, 0, 0, 1, version_one, persistent_add_i64));
    print("Goose generic persistent segment tree: ok");
}
