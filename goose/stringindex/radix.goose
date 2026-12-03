import std;

struct RadixNode { edge_start: i64, edge_len: i64, first_child: i64, next_sibling: i64, value_slot: i64 }
root struct RadixTree<V> {
    length: i64 = 0,
    nodes: RadixNode[>..] = [],
    labels: u8[>..] = [],
    values: V[>..] = [],
    free_nodes: i64[>..<] = [],
    free_values: i64[>..<] = [],
}

fn radix_init<V>(tree: RadixTree<V>&) {
    if tree.nodes.len == 0 { tree.nodes.push(RadixNode { edge_start: 0, edge_len: 0, first_child: -1, next_sibling: -1, value_slot: -1 }); }
}

fn radix_store_label<V>(tree: RadixTree<V>&, label: u8[:]) -> i64 {
    let start = tree.labels.len;
    tree.labels.append(label);
    return start;
}

fn radix_copy_label<V>(tree: RadixTree<V>&, start: i64, length: i64) -> i64 {
    let new_start = tree.labels.len;
    for i in length { tree.labels.push(tree.labels[start + i]); }
    return new_start;
}

fn radix_alloc_node<V>(tree: RadixTree<V>&, start: i64, length: i64) -> i64 {
    let node = RadixNode { edge_start: start, edge_len: length, first_child: -1, next_sibling: -1, value_slot: -1 };
    if tree.free_nodes.len > 0 {
        let index = tree.free_nodes.pop();
        tree.nodes[index] = node;
        return index;
    }
    tree.nodes.push(node);
    return tree.nodes.len - 1;
}

fn radix_free_node<V>(tree: RadixTree<V>&, index: i64) {
    tree.nodes[index].first_child = -1;
    tree.nodes[index].next_sibling = -1;
    tree.nodes[index].value_slot = -1;
    tree.free_nodes.push(index);
}

fn radix_alloc_value<V>(tree: RadixTree<V>&, value: V) -> i64 {
    if tree.free_values.len > 0 {
        let index = tree.free_values.pop();
        tree.values[index] .= value;
        return index;
    }
    tree.values.push(value);
    return tree.values.len - 1;
}

fn radix_common<V>(tree: RadixTree<V>&, node: i64, key: u8[:], position: i64) -> i64 {
    var count = 0;
    while count < tree.nodes[node].edge_len && position + count < key.len && tree.labels[tree.nodes[node].edge_start + count] == key[position + count] {
        count += 1;
    }
    return count;
}

fn radix_find_child<V>(tree: RadixTree<V>&, parent: i64, first: u8) -> i64 {
    var child = tree.nodes[parent].first_child;
    while child >= 0 && tree.labels[tree.nodes[child].edge_start] != first { child = tree.nodes[child].next_sibling; }
    return child;
}

fn radix_set<V>(tree: RadixTree<V>&, key: u8[:], value: V) -> bool {
    radix_init(tree);
    var node = 0;
    var position = 0;
    while position < key.len {
        var child = radix_find_child(tree, node, key[position]);
        if child < 0 {
            let start = radix_store_label(tree, key[position..]);
            child = radix_alloc_node(tree, start, key.len - position);
            tree.nodes[child].value_slot = radix_alloc_value(tree, value);
            tree.nodes[child].next_sibling = tree.nodes[node].first_child;
            tree.nodes[node].first_child = child;
            tree.length += 1;
            return false;
        }
        let shared = radix_common(tree, child, key, position);
        if shared < tree.nodes[child].edge_len {
            let old_start = tree.nodes[child].edge_start;
            let old_length = tree.nodes[child].edge_len;
            let old_first = tree.nodes[child].first_child;
            let old_next = tree.nodes[child].next_sibling;
            let old_value = tree.nodes[child].value_slot;
            let suffix_start = radix_copy_label(tree, old_start + shared, old_length - shared);
            let suffix = radix_alloc_node(tree, suffix_start, old_length - shared);
            tree.nodes[suffix].first_child = old_first;
            tree.nodes[suffix].value_slot = old_value;
            let prefix_start = radix_copy_label(tree, old_start, shared);
            tree.nodes[child].edge_start = prefix_start;
            tree.nodes[child].edge_len = shared;
            tree.nodes[child].first_child = suffix;
            tree.nodes[child].next_sibling = old_next;
            tree.nodes[child].value_slot = -1;
            position += shared;
            if position == key.len {
                tree.nodes[child].value_slot = radix_alloc_value(tree, value);
            } else {
                let leaf_start = radix_store_label(tree, key[position..]);
                let leaf = radix_alloc_node(tree, leaf_start, key.len - position);
                tree.nodes[leaf].value_slot = radix_alloc_value(tree, value);
                tree.nodes[leaf].next_sibling = tree.nodes[child].first_child;
                tree.nodes[child].first_child = leaf;
            }
            tree.length += 1;
            return false;
        }
        position += shared;
        node = child;
    }
    if tree.nodes[node].value_slot >= 0 {
        tree.values[tree.nodes[node].value_slot] .= value;
        return true;
    }
    tree.nodes[node].value_slot = radix_alloc_value(tree, value);
    tree.length += 1;
    return false;
}

fn radix_find<V>(tree: RadixTree<V>&, key: u8[:]) -> i64 {
    if tree.nodes.len == 0 { return -1; }
    var node = 0;
    var position = 0;
    while position < key.len {
        let child = radix_find_child(tree, node, key[position]);
        if child < 0 { return -1; }
        let shared = radix_common(tree, child, key, position);
        if shared != tree.nodes[child].edge_len { return -1; }
        position += shared;
        node = child;
    }
    if tree.nodes[node].value_slot < 0 { return -1; }
    return node;
}

fn radix_get<V>(tree: RadixTree<V>&, key: u8[:]) -> V? {
    let node = radix_find(tree, key);
    if node < 0 { return null; }
    return tree.values[tree.nodes[node].value_slot];
}

fn radix_prefix_node<V>(tree: RadixTree<V>&, prefix: u8[:]) -> i64 {
    if tree.nodes.len == 0 { return -1; }
    var node = 0;
    var position = 0;
    while position < prefix.len {
        let child = radix_find_child(tree, node, prefix[position]);
        if child < 0 { return -1; }
        let shared = radix_common(tree, child, prefix, position);
        if shared == prefix.len - position { return child; }
        if shared != tree.nodes[child].edge_len { return -1; }
        position += shared;
        node = child;
    }
    return node;
}

fn radix_prefix_count<V>(tree: RadixTree<V>&, prefix: u8[:]) -> i64 {
    let root = radix_prefix_node(tree, prefix);
    if root < 0 { return 0; }
    var stack: i64[>..] = [root];
    var count = 0;
    while stack.len > 0 {
        let node = stack.pop();
        if tree.nodes[node].value_slot >= 0 { count += 1; }
        var child = tree.nodes[node].first_child;
        while child >= 0 { stack.push(child); child = tree.nodes[child].next_sibling; }
    }
    return count;
}

fn radix_child_count<V>(tree: RadixTree<V>&, node: i64) -> i64 {
    var count = 0;
    var child = tree.nodes[node].first_child;
    while child >= 0 { count += 1; child = tree.nodes[child].next_sibling; }
    return count;
}

fn radix_compress<V>(tree: RadixTree<V>&, node: i64) {
    while tree.nodes[node].value_slot < 0 && radix_child_count(tree, node) == 1 {
        let child = tree.nodes[node].first_child;
        let start = tree.labels.len;
        let first_start = tree.nodes[node].edge_start;
        let first_len = tree.nodes[node].edge_len;
        let second_start = tree.nodes[child].edge_start;
        let second_len = tree.nodes[child].edge_len;
        for i in first_len { tree.labels.push(tree.labels[first_start + i]); }
        for i in second_len { tree.labels.push(tree.labels[second_start + i]); }
        tree.nodes[node].edge_start = start;
        tree.nodes[node].edge_len = first_len + second_len;
        tree.nodes[node].first_child = tree.nodes[child].first_child;
        tree.nodes[node].value_slot = tree.nodes[child].value_slot;
        radix_free_node(tree, child);
    }
}

fn radix_delete<V>(tree: RadixTree<V>&, key: u8[:]) -> bool {
    if tree.nodes.len == 0 { return false; }
    var path: i64[>..] = [0];
    var node = 0;
    var position = 0;
    while position < key.len {
        let child = radix_find_child(tree, node, key[position]);
        if child < 0 { return false; }
        let shared = radix_common(tree, child, key, position);
        if shared != tree.nodes[child].edge_len { return false; }
        position += shared;
        node = child;
        path.push(node);
    }
    if tree.nodes[node].value_slot < 0 { return false; }
    tree.free_values.push(tree.nodes[node].value_slot);
    tree.nodes[node].value_slot = -1;
    tree.length -= 1;
    var i = path.len - 1;
    while i > 0 {
        let child = path[i];
        let parent = path[i - 1];
        radix_compress(tree, child);
        if tree.nodes[child].value_slot < 0 && tree.nodes[child].first_child < 0 {
            var previous = -1;
            var current = tree.nodes[parent].first_child;
            while current != child { previous = current; current = tree.nodes[current].next_sibling; }
            if previous < 0 { tree.nodes[parent].first_child = tree.nodes[child].next_sibling; }
            else { tree.nodes[previous].next_sibling = tree.nodes[child].next_sibling; }
            radix_free_node(tree, child);
        }
        i -= 1;
    }
    return true;
}

fn main() {
    var tree = RadixTree<i64> {};
    assert(!radix_set(tree, "", 1));
    assert(!radix_set(tree, "car", 2));
    assert(!radix_set(tree, "cart", 3));
    assert(!radix_set(tree, "cat", 4));
    assert(!radix_set(tree, "dog", 5));
    assert(radix_set(tree, "car", 20));
    let car = radix_get(tree, "car");
    assert(car && car == 20);
    assert(radix_prefix_count(tree, "ca") == 3);
    assert(radix_prefix_count(tree, "") == 5);
    assert(radix_delete(tree, "car"));
    assert(radix_delete(tree, "cart"));
    assert(!radix_delete(tree, "car"));
    assert(radix_prefix_count(tree, "ca") == 1);
    assert(!radix_get(tree, "car"));
    assert(!radix_set(tree, "cab", 7));
    let cab = radix_get(tree, "cab");
    assert(cab && cab == 7);
    assert(radix_prefix_count(tree, "ca") == 2);
    print("Goose generic compressed radix tree: ok");
}
