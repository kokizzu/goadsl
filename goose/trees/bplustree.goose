import std;

const BPLUS_MAX_KEYS: i64 = 7;
const BPLUS_MIN_LEAF_KEYS: i64 = 4;
const BPLUS_MIN_INTERNAL_KEYS: i64 = 3;

struct BPlusNode<K, V> { key_count: i64, leaf: bool, keys: K[8], values: V[8], children: i64[9], next: i64, free_next: i64 }
struct BPlusTree<K, V> { root: i64, length: i64, free_head: i64, nodes: BPlusNode<K, V>[>..] }
struct BPlusSplit<K> { right: i64, separator: K }
struct BPlusEntry<K, V> { key: K, value: V }
struct BPlusCheckResult { count: i64, height: i64 }

fn bplus_new_node<K, V>(tree: BPlusTree<K, V>&, leaf: bool) -> i64 {
    var index = -1;
    if tree.free_head >= 0 {
        index = tree.free_head;
        tree.free_head = tree.nodes[index].free_next;
        tree.nodes[index] = default<BPlusNode<K, V>>();
    } else {
        tree.nodes.push(default<BPlusNode<K, V>>());
        index = tree.nodes.len - 1;
    }
    tree.nodes[index].leaf = leaf;
    tree.nodes[index].next = -1;
    tree.nodes[index].free_next = -1;
    for child in 9 { tree.nodes[index].children[child] = -1; }
    return index;
}

fn bplus_free_node<K, V>(tree: BPlusTree<K, V>&, index: i64) {
    let zero_key = default<K>();
    let zero_value = default<V>();
    for i in 8 {
        tree.nodes[index].keys[i] = zero_key;
        tree.nodes[index].values[i] = zero_value;
    }
    for i in 9 { tree.nodes[index].children[i] = -1; }
    tree.nodes[index].key_count = 0;
    tree.nodes[index].leaf = false;
    tree.nodes[index].next = -1;
    tree.nodes[index].free_next = tree.free_head;
    tree.free_head = index;
}

fn bplus_lower_bound<K, V, F: fn(K, K) -> bool>(tree: BPlusTree<K, V>&, node: i64, key: K) -> i64 {
    var low = 0;
    var high = tree.nodes[node].key_count;
    while low < high {
        let middle = low + (high - low) / 2;
        if F(tree.nodes[node].keys[middle], key) { low = middle + 1; }
        else { high = middle; }
    }
    return low;
}

fn bplus_child_index<K, V, F: fn(K, K) -> bool>(tree: BPlusTree<K, V>&, node: i64, key: K) -> i64 {
    var index = 0;
    while index < tree.nodes[node].key_count && !F(key, tree.nodes[node].keys[index]) { index += 1; }
    return index;
}

fn bplus_find_leaf<K, V, F: fn(K, K) -> bool>(tree: BPlusTree<K, V>&, key: K) -> i64 {
    if tree.root < 0 { return -1; }
    var node = tree.root;
    while !tree.nodes[node].leaf { node = tree.nodes[node].children[bplus_child_index(tree, node, key, F)]; }
    return node;
}

recursive fn bplus_insert_new<K, V, F: fn(K, K) -> bool>(tree: BPlusTree<K, V>&, node: i64, key: K, value: V) -> BPlusSplit<K> {
    if tree.nodes[node].leaf {
        let index = bplus_lower_bound(tree, node, key, F);
        var at = tree.nodes[node].key_count;
        while at > index {
            tree.nodes[node].keys[at] = tree.nodes[node].keys[at - 1];
            tree.nodes[node].values[at] = tree.nodes[node].values[at - 1];
            at -= 1;
        }
        tree.nodes[node].keys[index] = key;
        tree.nodes[node].values[index] = value;
        tree.nodes[node].key_count += 1;
        if tree.nodes[node].key_count <= BPLUS_MAX_KEYS { return BPlusSplit<K> { right: -1, separator: default<K>() }; }
        let left_count = tree.nodes[node].key_count / 2;
        let right = bplus_new_node(tree, true);
        tree.nodes[right].key_count = tree.nodes[node].key_count - left_count;
        tree.nodes[right].next = tree.nodes[node].next;
        for i in tree.nodes[right].key_count {
            tree.nodes[right].keys[i] = tree.nodes[node].keys[left_count + i];
            tree.nodes[right].values[i] = tree.nodes[node].values[left_count + i];
        }
        let zero_key = default<K>();
        let zero_value = default<V>();
        for i in left_count..tree.nodes[node].key_count {
            tree.nodes[node].keys[i] = zero_key;
            tree.nodes[node].values[i] = zero_value;
        }
        tree.nodes[node].key_count = left_count;
        tree.nodes[node].next = right;
        return BPlusSplit<K> { right: right, separator: tree.nodes[right].keys[0] };
    }

    let child_index = bplus_child_index(tree, node, key, F);
    let split = bplus_insert_new(tree, tree.nodes[node].children[child_index], key, value, F);
    if split.right < 0 { return BPlusSplit<K> { right: -1, separator: default<K>() }; }
    var key_at = tree.nodes[node].key_count;
    while key_at > child_index {
        tree.nodes[node].keys[key_at] = tree.nodes[node].keys[key_at - 1];
        key_at -= 1;
    }
    var child_at = tree.nodes[node].key_count;
    while child_at > child_index {
        tree.nodes[node].children[child_at + 1] = tree.nodes[node].children[child_at];
        child_at -= 1;
    }
    tree.nodes[node].keys[child_index] = split.separator;
    tree.nodes[node].children[child_index + 1] = split.right;
    tree.nodes[node].key_count += 1;
    if tree.nodes[node].key_count <= BPLUS_MAX_KEYS { return BPlusSplit<K> { right: -1, separator: default<K>() }; }

    let promote_at = tree.nodes[node].key_count / 2;
    let promoted = tree.nodes[node].keys[promote_at];
    let right = bplus_new_node(tree, false);
    tree.nodes[right].key_count = tree.nodes[node].key_count - promote_at - 1;
    for i in tree.nodes[right].key_count {
        tree.nodes[right].keys[i] = tree.nodes[node].keys[promote_at + 1 + i];
    }
    for i in 0..tree.nodes[right].key_count + 1 {
        tree.nodes[right].children[i] = tree.nodes[node].children[promote_at + 1 + i];
        tree.nodes[node].children[promote_at + 1 + i] = -1;
    }
    let zero_key = default<K>();
    for i in promote_at..tree.nodes[node].key_count { tree.nodes[node].keys[i] = zero_key; }
    tree.nodes[node].key_count = promote_at;
    return BPlusSplit<K> { right: right, separator: promoted };
}

fn bplus_set<K, V, F: fn(K, K) -> bool>(tree: BPlusTree<K, V>&, key: K, value: V) -> bool {
    if tree.root >= 0 {
        let leaf = bplus_find_leaf(tree, key, F);
        let index = bplus_lower_bound(tree, leaf, key, F);
        if index < tree.nodes[leaf].key_count && !F(key, tree.nodes[leaf].keys[index]) {
            tree.nodes[leaf].values[index] = value;
            return true;
        }
    }
    if tree.root < 0 { tree.root = bplus_new_node(tree, true); }
    let split = bplus_insert_new(tree, tree.root, key, value, F);
    if split.right >= 0 {
        let root = bplus_new_node(tree, false);
        tree.nodes[root].key_count = 1;
        tree.nodes[root].keys[0] = split.separator;
        tree.nodes[root].children[0] = tree.root;
        tree.nodes[root].children[1] = split.right;
        tree.root = root;
    }
    tree.length += 1;
    return false;
}

fn bplus_get<K, V, F: fn(K, K) -> bool>(tree: BPlusTree<K, V>&, key: K, value: V&) -> bool {
    let leaf = bplus_find_leaf(tree, key, F);
    if leaf < 0 { return false; }
    let index = bplus_lower_bound(tree, leaf, key, F);
    if index >= tree.nodes[leaf].key_count || F(key, tree.nodes[leaf].keys[index]) { return false; }
    value = tree.nodes[leaf].values[index];
    return true;
}

fn bplus_subtree_minimum<K, V>(tree: BPlusTree<K, V>&, node: i64) -> K {
    var current = node;
    while !tree.nodes[current].leaf { current = tree.nodes[current].children[0]; }
    return tree.nodes[current].keys[0];
}

fn bplus_refresh_separators<K, V>(tree: BPlusTree<K, V>&, node: i64) {
    if tree.nodes[node].leaf { return; }
    for i in tree.nodes[node].key_count {
        tree.nodes[node].keys[i] = bplus_subtree_minimum(tree, tree.nodes[node].children[i + 1]);
    }
}

fn bplus_remove_parent_entry<K, V>(tree: BPlusTree<K, V>&, parent: i64, separator_index: i64) {
    let old_count = tree.nodes[parent].key_count;
    var at = separator_index;
    while at < old_count - 1 {
        tree.nodes[parent].keys[at] = tree.nodes[parent].keys[at + 1];
        at += 1;
    }
    at = separator_index + 1;
    while at < old_count {
        tree.nodes[parent].children[at] = tree.nodes[parent].children[at + 1];
        at += 1;
    }
    tree.nodes[parent].key_count -= 1;
    tree.nodes[parent].keys[tree.nodes[parent].key_count] = default<K>();
    tree.nodes[parent].children[tree.nodes[parent].key_count + 1] = -1;
}

fn bplus_borrow_previous<K, V>(tree: BPlusTree<K, V>&, parent: i64, index: i64) {
    let child = tree.nodes[parent].children[index];
    let sibling = tree.nodes[parent].children[index - 1];
    if tree.nodes[child].leaf {
        var at = tree.nodes[child].key_count;
        while at > 0 {
            tree.nodes[child].keys[at] = tree.nodes[child].keys[at - 1];
            tree.nodes[child].values[at] = tree.nodes[child].values[at - 1];
            at -= 1;
        }
        let last = tree.nodes[sibling].key_count - 1;
        tree.nodes[child].keys[0] = tree.nodes[sibling].keys[last];
        tree.nodes[child].values[0] = tree.nodes[sibling].values[last];
        tree.nodes[sibling].key_count -= 1;
        tree.nodes[sibling].keys[tree.nodes[sibling].key_count] = default<K>();
        tree.nodes[sibling].values[tree.nodes[sibling].key_count] = default<V>();
        tree.nodes[child].key_count += 1;
        return;
    }
    var at = tree.nodes[child].key_count;
    while at > 0 {
        tree.nodes[child].keys[at] = tree.nodes[child].keys[at - 1];
        at -= 1;
    }
    at = tree.nodes[child].key_count + 1;
    while at > 0 {
        tree.nodes[child].children[at] = tree.nodes[child].children[at - 1];
        at -= 1;
    }
    tree.nodes[child].keys[0] = tree.nodes[parent].keys[index - 1];
    tree.nodes[child].children[0] = tree.nodes[sibling].children[tree.nodes[sibling].key_count];
    tree.nodes[sibling].children[tree.nodes[sibling].key_count] = -1;
    tree.nodes[parent].keys[index - 1] = tree.nodes[sibling].keys[tree.nodes[sibling].key_count - 1];
    tree.nodes[sibling].key_count -= 1;
    tree.nodes[sibling].keys[tree.nodes[sibling].key_count] = default<K>();
    tree.nodes[child].key_count += 1;
}

fn bplus_borrow_next<K, V>(tree: BPlusTree<K, V>&, parent: i64, index: i64) {
    let child = tree.nodes[parent].children[index];
    let sibling = tree.nodes[parent].children[index + 1];
    if tree.nodes[child].leaf {
        tree.nodes[child].keys[tree.nodes[child].key_count] = tree.nodes[sibling].keys[0];
        tree.nodes[child].values[tree.nodes[child].key_count] = tree.nodes[sibling].values[0];
        var at = 0;
        while at < tree.nodes[sibling].key_count - 1 {
            tree.nodes[sibling].keys[at] = tree.nodes[sibling].keys[at + 1];
            tree.nodes[sibling].values[at] = tree.nodes[sibling].values[at + 1];
            at += 1;
        }
        tree.nodes[sibling].key_count -= 1;
        tree.nodes[sibling].keys[tree.nodes[sibling].key_count] = default<K>();
        tree.nodes[sibling].values[tree.nodes[sibling].key_count] = default<V>();
        tree.nodes[child].key_count += 1;
        return;
    }
    tree.nodes[child].keys[tree.nodes[child].key_count] = tree.nodes[parent].keys[index];
    tree.nodes[child].children[tree.nodes[child].key_count + 1] = tree.nodes[sibling].children[0];
    tree.nodes[parent].keys[index] = tree.nodes[sibling].keys[0];
    var at = 0;
    while at < tree.nodes[sibling].key_count - 1 {
        tree.nodes[sibling].keys[at] = tree.nodes[sibling].keys[at + 1];
        at += 1;
    }
    at = 0;
    while at < tree.nodes[sibling].key_count {
        tree.nodes[sibling].children[at] = tree.nodes[sibling].children[at + 1];
        at += 1;
    }
    tree.nodes[sibling].key_count -= 1;
    tree.nodes[sibling].keys[tree.nodes[sibling].key_count] = default<K>();
    tree.nodes[sibling].children[tree.nodes[sibling].key_count + 1] = -1;
    tree.nodes[child].key_count += 1;
}

fn bplus_merge_children<K, V>(tree: BPlusTree<K, V>&, parent: i64, separator_index: i64) {
    let left = tree.nodes[parent].children[separator_index];
    let right = tree.nodes[parent].children[separator_index + 1];
    if tree.nodes[left].leaf {
        for i in tree.nodes[right].key_count {
            tree.nodes[left].keys[tree.nodes[left].key_count + i] = tree.nodes[right].keys[i];
            tree.nodes[left].values[tree.nodes[left].key_count + i] = tree.nodes[right].values[i];
        }
        tree.nodes[left].key_count += tree.nodes[right].key_count;
        tree.nodes[left].next = tree.nodes[right].next;
    } else {
        let left_count = tree.nodes[left].key_count;
        tree.nodes[left].keys[left_count] = tree.nodes[parent].keys[separator_index];
        for i in tree.nodes[right].key_count {
            tree.nodes[left].keys[left_count + 1 + i] = tree.nodes[right].keys[i];
        }
        for i in 0..tree.nodes[right].key_count + 1 {
            tree.nodes[left].children[left_count + 1 + i] = tree.nodes[right].children[i];
            tree.nodes[right].children[i] = -1;
        }
        tree.nodes[left].key_count += tree.nodes[right].key_count + 1;
    }
    bplus_remove_parent_entry(tree, parent, separator_index);
    bplus_free_node(tree, right);
}

recursive fn bplus_rebalance_child<K, V>(tree: BPlusTree<K, V>&, parent: i64, index: i64) {
    let child = tree.nodes[parent].children[index];
    var minimum = BPLUS_MIN_INTERNAL_KEYS;
    if tree.nodes[child].leaf { minimum = BPLUS_MIN_LEAF_KEYS; }
    if index > 0 && tree.nodes[tree.nodes[parent].children[index - 1]].key_count > minimum {
        bplus_borrow_previous(tree, parent, index);
        return;
    }
    if index < tree.nodes[parent].key_count && tree.nodes[tree.nodes[parent].children[index + 1]].key_count > minimum {
        bplus_borrow_next(tree, parent, index);
        return;
    }
    if index > 0 { bplus_merge_children(tree, parent, index - 1); }
    else { bplus_merge_children(tree, parent, index); }
}

recursive fn bplus_delete_from<K, V, F: fn(K, K) -> bool>(tree: BPlusTree<K, V>&, node: i64, key: K) -> bool {
    if tree.nodes[node].leaf {
        let index = bplus_lower_bound(tree, node, key, F);
        var at = index;
        while at < tree.nodes[node].key_count - 1 {
            tree.nodes[node].keys[at] = tree.nodes[node].keys[at + 1];
            tree.nodes[node].values[at] = tree.nodes[node].values[at + 1];
            at += 1;
        }
        tree.nodes[node].key_count -= 1;
        tree.nodes[node].keys[tree.nodes[node].key_count] = default<K>();
        tree.nodes[node].values[tree.nodes[node].key_count] = default<V>();
        return true;
    }
    let index = bplus_child_index(tree, node, key, F);
    if !bplus_delete_from(tree, tree.nodes[node].children[index], key, F) { return false; }
    // Internal rebalancing uses parent separators, so refresh the lower bounds
    // before a merge or rotation when deletion changed a subtree's first key.
    bplus_refresh_separators(tree, node);
    let child = tree.nodes[node].children[index];
    var minimum = BPLUS_MIN_INTERNAL_KEYS;
    if tree.nodes[child].leaf { minimum = BPLUS_MIN_LEAF_KEYS; }
    if tree.nodes[child].key_count < minimum { bplus_rebalance_child(tree, node, index); }
    bplus_refresh_separators(tree, node);
    return true;
}

fn bplus_delete<K, V, F: fn(K, K) -> bool>(tree: BPlusTree<K, V>&, key: K) -> bool {
    let leaf = bplus_find_leaf(tree, key, F);
    if leaf < 0 { return false; }
    let index = bplus_lower_bound(tree, leaf, key, F);
    if index >= tree.nodes[leaf].key_count || F(key, tree.nodes[leaf].keys[index]) { return false; }
    if !bplus_delete_from(tree, tree.root, key, F) { return false; }
    tree.length -= 1;
    if tree.nodes[tree.root].key_count == 0 {
        let old_root = tree.root;
        if tree.nodes[old_root].leaf { tree.root = -1; }
        else {
            tree.root = tree.nodes[old_root].children[0];
            tree.nodes[old_root].children[0] = -1;
        }
        bplus_free_node(tree, old_root);
    }
    return true;
}

fn bplus_entries<K, V>(tree: BPlusTree<K, V>&) -> BPlusEntry<K, V>[>..] {
    var entries: BPlusEntry<K, V>[>..] = [];
    if tree.root < 0 { return entries; }
    var leaf = tree.root;
    while !tree.nodes[leaf].leaf { leaf = tree.nodes[leaf].children[0]; }
    while leaf >= 0 {
        for i in tree.nodes[leaf].key_count {
            entries.push(BPlusEntry<K, V> { key: tree.nodes[leaf].keys[i], value: tree.nodes[leaf].values[i] });
        }
        leaf = tree.nodes[leaf].next;
    }
    return entries;
}

fn bplus_range<K, V, F: fn(K, K) -> bool>(tree: BPlusTree<K, V>&, lower: K, upper: K) -> BPlusEntry<K, V>[>..] {
    var entries: BPlusEntry<K, V>[>..] = [];
    if tree.root < 0 || !F(lower, upper) { return entries; }
    var leaf = bplus_find_leaf(tree, lower, F);
    var index = bplus_lower_bound(tree, leaf, lower, F);
    while leaf >= 0 {
        while index < tree.nodes[leaf].key_count {
            let key = tree.nodes[leaf].keys[index];
            if !F(key, upper) { return entries; }
            entries.push(BPlusEntry<K, V> { key: key, value: tree.nodes[leaf].values[index] });
            index += 1;
        }
        leaf = tree.nodes[leaf].next;
        index = 0;
    }
    return entries;
}

recursive fn bplus_check_node<K, V, F: fn(K, K) -> bool>(tree: BPlusTree<K, V>&, node: i64, root: bool, depth: i64, leaf_depth: i64&) -> BPlusCheckResult {
    let count = tree.nodes[node].key_count;
    if tree.nodes[node].leaf {
        assert(count <= BPLUS_MAX_KEYS && (root && count > 0 || !root && count >= BPLUS_MIN_LEAF_KEYS));
        if leaf_depth < 0 { leaf_depth = depth; }
        else { assert(leaf_depth == depth); }
        for i in 1..count { assert(F(tree.nodes[node].keys[i - 1], tree.nodes[node].keys[i])); }
        for i in 9 { assert(tree.nodes[node].children[i] == -1); }
        return BPlusCheckResult { count: count, height: 1 };
    }
    assert(count <= BPLUS_MAX_KEYS && (root && count > 0 || !root && count >= BPLUS_MIN_INTERNAL_KEYS));
    for i in 1..count { assert(F(tree.nodes[node].keys[i - 1], tree.nodes[node].keys[i])); }
    var result_count = 0;
    let first = bplus_check_node(tree, tree.nodes[node].children[0], false, depth + 1, leaf_depth, F);
    result_count += first.count;
    for i in count + 1..9 { assert(tree.nodes[node].children[i] == -1); }
    var child_height = first.height;
    for i in count {
        let child = tree.nodes[node].children[i + 1];
        let checked = bplus_check_node(tree, child, false, depth + 1, leaf_depth, F);
        assert(checked.height == child_height);
        assert(!F(tree.nodes[node].keys[i], bplus_subtree_minimum(tree, child)) && !F(bplus_subtree_minimum(tree, child), tree.nodes[node].keys[i]));
        result_count += checked.count;
    }
    return BPlusCheckResult { count: result_count, height: child_height + 1 };
}

fn bplus_check<K, V, F: fn(K, K) -> bool>(tree: BPlusTree<K, V>&) -> i64 {
    if tree.root < 0 { assert(tree.length == 0); return 0; }
    var leaf_depth = -1;
    let result = bplus_check_node(tree, tree.root, true, 0, leaf_depth, F);
    assert(result.count == tree.length);
    return result.height;
}

fn less_i64(a: i64, b: i64) -> bool { return a < b; }

fn main() {
    var tree = BPlusTree<i64, i64> { root: -1, length: 0, free_head: -1, nodes: [] };
    for key in 1024 { assert(!bplus_set(tree, key, key * 3, less_i64)); }
    assert(tree.length == 1024 && bplus_check(tree, less_i64) > 0);
    let all = bplus_entries(tree);
    assert(all.len == 1024);
    for i in 0..1024 { assert(all[i].key == i && all[i].value == i * 3); }
    let middle = bplus_range(tree, 100, 200, less_i64);
    assert(middle.len == 100);
    for i in 0..100 { assert(middle[i].key == i + 100); }
    assert(bplus_set(tree, 512, 999, less_i64));
    var value = 0;
    assert(bplus_get(tree, 512, value, less_i64) && value == 999);
    assert(!bplus_get(tree, 2048, value, less_i64));

    var removed: bool[>..] = [];
    for i in 1024 { removed.push(false); }
    for step in 1024 {
        let key = (step * 131) % 1024;
        assert(bplus_delete(tree, key, less_i64));
        assert(bplus_check(tree, less_i64) >= 0);
        assert(!bplus_get(tree, key, value, less_i64));
        removed[key] = true;
        let remaining = bplus_entries(tree);
        assert(remaining.len == 1023 - step);
        var cursor = 0;
        for expected in 1024 {
            if !removed[expected] {
                assert(remaining[cursor].key == expected);
                var expected_value = expected * 3;
                if expected == 512 { expected_value = 999; }
                assert(remaining[cursor].value == expected_value);
                cursor += 1;
            }
        }
    }
    assert(tree.root == -1 && tree.length == 0 && bplus_entries(tree).len == 0);
    assert(!bplus_delete(tree, 7, less_i64));

    var reused = BPlusTree<i64, i64> { root: -1, length: 0, free_head: -1, nodes: [] };
    for key in 256 { bplus_set(reused, key, key, less_i64); }
    for key in 256 { assert(bplus_delete(reused, key, less_i64)); }
    let allocated = reused.nodes.len;
    for key in 256 { bplus_set(reused, key, key, less_i64); }
    assert(reused.nodes.len == allocated && bplus_check(reused, less_i64) > 0);
    print("Goose generic B+ tree: ok");
}
