import std;

const BTREE_DEGREE: i64 = 4;
const BTREE_MAX_KEYS: i64 = 7;
const BTREE_MIN_KEYS: i64 = 3;

struct BTreeNode<K, V> { key_count: i64, leaf: bool, keys: K[7], values: V[7], children: i64[8], free_next: i64 }
struct BTree<K, V> { root: i64, length: i64, free_head: i64, nodes: BTreeNode<K, V>[>..] }

fn btree_new_node<K, V>(tree: BTree<K, V>&, leaf: bool) -> i64 {
    var index = -1;
    if tree.free_head >= 0 {
        index = tree.free_head;
        tree.free_head = tree.nodes[index].free_next;
        tree.nodes[index] = default<BTreeNode<K, V>>();
    } else {
        tree.nodes.push(default<BTreeNode<K, V>>());
        index = tree.nodes.len - 1;
    }
    tree.nodes[index].leaf = leaf;
    tree.nodes[index].free_next = -1;
    for child in 8 { tree.nodes[index].children[child] = -1; }
    return index;
}

fn btree_free_node<K, V>(tree: BTree<K, V>&, index: i64) {
    let zero_key = default<K>();
    let zero_value = default<V>();
    for i in 7 {
        tree.nodes[index].keys[i] = zero_key;
        tree.nodes[index].values[i] = zero_value;
    }
    for i in 8 { tree.nodes[index].children[i] = -1; }
    tree.nodes[index].key_count = 0;
    tree.nodes[index].leaf = false;
    tree.nodes[index].free_next = tree.free_head;
    tree.free_head = index;
}

fn btree_lower_bound<K, V, F: fn(K, K) -> bool>(tree: BTree<K, V>&, node: i64, key: K) -> i64 {
    var low = 0;
    var high = tree.nodes[node].key_count;
    while low < high {
        let middle = low + (high - low) / 2;
        if F(tree.nodes[node].keys[middle], key) { low = middle + 1; }
        else { high = middle; }
    }
    return low;
}

fn btree_find<K, V, F: fn(K, K) -> bool>(tree: BTree<K, V>&, key: K) -> i64 {
    var node = tree.root;
    while node >= 0 {
        let index = btree_lower_bound(tree, node, key, F);
        if index < tree.nodes[node].key_count && !F(key, tree.nodes[node].keys[index]) { return node; }
        if tree.nodes[node].leaf { return -1; }
        node = tree.nodes[node].children[index];
    }
    return -1;
}

fn btree_split_child<K, V>(tree: BTree<K, V>&, parent: i64, index: i64) {
    let child = tree.nodes[parent].children[index];
    let sibling = btree_new_node(tree, tree.nodes[child].leaf);
    tree.nodes[sibling].key_count = BTREE_MIN_KEYS;
    for offset in BTREE_MIN_KEYS {
        tree.nodes[sibling].keys[offset] = tree.nodes[child].keys[offset + BTREE_DEGREE];
        tree.nodes[sibling].values[offset] = tree.nodes[child].values[offset + BTREE_DEGREE];
    }
    if !tree.nodes[child].leaf {
        for offset in BTREE_DEGREE {
            tree.nodes[sibling].children[offset] = tree.nodes[child].children[offset + BTREE_DEGREE];
            tree.nodes[child].children[offset + BTREE_DEGREE] = -1;
        }
    }
    var child_at = tree.nodes[parent].key_count;
    while child_at > index {
        tree.nodes[parent].children[child_at + 1] = tree.nodes[parent].children[child_at];
        child_at -= 1;
    }
    tree.nodes[parent].children[index + 1] = sibling;
    var key_at = tree.nodes[parent].key_count - 1;
    while key_at >= index {
        tree.nodes[parent].keys[key_at + 1] = tree.nodes[parent].keys[key_at];
        tree.nodes[parent].values[key_at + 1] = tree.nodes[parent].values[key_at];
        key_at -= 1;
    }
    tree.nodes[parent].keys[index] = tree.nodes[child].keys[BTREE_MIN_KEYS];
    tree.nodes[parent].values[index] = tree.nodes[child].values[BTREE_MIN_KEYS];
    tree.nodes[parent].key_count += 1;
    let zero_key = default<K>();
    let zero_value = default<V>();
    for offset in BTREE_MIN_KEYS..BTREE_MAX_KEYS {
        tree.nodes[child].keys[offset] = zero_key;
        tree.nodes[child].values[offset] = zero_value;
    }
    tree.nodes[child].key_count = BTREE_MIN_KEYS;
}

fn btree_insert_nonfull<K, V, F: fn(K, K) -> bool>(tree: BTree<K, V>&, start: i64, key: K, value: V) {
    var node = start;
    loop {
        var index = tree.nodes[node].key_count - 1;
        if tree.nodes[node].leaf {
            while index >= 0 && F(key, tree.nodes[node].keys[index]) {
                tree.nodes[node].keys[index + 1] = tree.nodes[node].keys[index];
                tree.nodes[node].values[index + 1] = tree.nodes[node].values[index];
                index -= 1;
            }
            tree.nodes[node].keys[index + 1] = key;
            tree.nodes[node].values[index + 1] = value;
            tree.nodes[node].key_count += 1;
            return;
        }
        index = btree_lower_bound(tree, node, key, F);
        let child = tree.nodes[node].children[index];
        if tree.nodes[child].key_count == BTREE_MAX_KEYS {
            btree_split_child(tree, node, index);
            if F(tree.nodes[node].keys[index], key) { index += 1; }
        }
        node = tree.nodes[node].children[index];
    }
}

fn btree_set<K, V, F: fn(K, K) -> bool>(tree: BTree<K, V>&, key: K, value: V) -> bool {
    let found = btree_find(tree, key, F);
    if found >= 0 {
        let index = btree_lower_bound(tree, found, key, F);
        tree.nodes[found].values[index] = value;
        return true;
    }
    if tree.root < 0 {
        tree.root = btree_new_node(tree, true);
    }
    if tree.nodes[tree.root].key_count == BTREE_MAX_KEYS {
        let root = btree_new_node(tree, false);
        tree.nodes[root].children[0] = tree.root;
        btree_split_child(tree, root, 0);
        tree.root = root;
    }
    btree_insert_nonfull(tree, tree.root, key, value, F);
    tree.length += 1;
    return false;
}

fn btree_get<K, V, F: fn(K, K) -> bool>(tree: BTree<K, V>&, key: K, value: V&) -> bool {
    let node = btree_find(tree, key, F);
    if node < 0 { return false; }
    let index = btree_lower_bound(tree, node, key, F);
    value = tree.nodes[node].values[index];
    return true;
}

fn btree_remove_leaf_key<K, V>(tree: BTree<K, V>&, node: i64, index: i64) {
    var at = index;
    while at < tree.nodes[node].key_count - 1 {
        tree.nodes[node].keys[at] = tree.nodes[node].keys[at + 1];
        tree.nodes[node].values[at] = tree.nodes[node].values[at + 1];
        at += 1;
    }
    tree.nodes[node].key_count -= 1;
    tree.nodes[node].keys[tree.nodes[node].key_count] = default<K>();
    tree.nodes[node].values[tree.nodes[node].key_count] = default<V>();
}

fn btree_borrow_previous<K, V>(tree: BTree<K, V>&, parent: i64, index: i64) {
    let child = tree.nodes[parent].children[index];
    let sibling = tree.nodes[parent].children[index - 1];
    var at = tree.nodes[child].key_count - 1;
    while at >= 0 {
        tree.nodes[child].keys[at + 1] = tree.nodes[child].keys[at];
        tree.nodes[child].values[at + 1] = tree.nodes[child].values[at];
        at -= 1;
    }
    if !tree.nodes[child].leaf {
        at = tree.nodes[child].key_count;
        while at >= 0 {
            tree.nodes[child].children[at + 1] = tree.nodes[child].children[at];
            at -= 1;
        }
        tree.nodes[child].children[0] = tree.nodes[sibling].children[tree.nodes[sibling].key_count];
        tree.nodes[sibling].children[tree.nodes[sibling].key_count] = -1;
    }
    tree.nodes[child].keys[0] = tree.nodes[parent].keys[index - 1];
    tree.nodes[child].values[0] = tree.nodes[parent].values[index - 1];
    tree.nodes[parent].keys[index - 1] = tree.nodes[sibling].keys[tree.nodes[sibling].key_count - 1];
    tree.nodes[parent].values[index - 1] = tree.nodes[sibling].values[tree.nodes[sibling].key_count - 1];
    tree.nodes[sibling].key_count -= 1;
    tree.nodes[sibling].keys[tree.nodes[sibling].key_count] = default<K>();
    tree.nodes[sibling].values[tree.nodes[sibling].key_count] = default<V>();
    tree.nodes[child].key_count += 1;
}

fn btree_borrow_next<K, V>(tree: BTree<K, V>&, parent: i64, index: i64) {
    let child = tree.nodes[parent].children[index];
    let sibling = tree.nodes[parent].children[index + 1];
    tree.nodes[child].keys[tree.nodes[child].key_count] = tree.nodes[parent].keys[index];
    tree.nodes[child].values[tree.nodes[child].key_count] = tree.nodes[parent].values[index];
    if !tree.nodes[child].leaf {
        tree.nodes[child].children[tree.nodes[child].key_count + 1] = tree.nodes[sibling].children[0];
    }
    tree.nodes[parent].keys[index] = tree.nodes[sibling].keys[0];
    tree.nodes[parent].values[index] = tree.nodes[sibling].values[0];
    var at = 0;
    while at < tree.nodes[sibling].key_count - 1 {
        tree.nodes[sibling].keys[at] = tree.nodes[sibling].keys[at + 1];
        tree.nodes[sibling].values[at] = tree.nodes[sibling].values[at + 1];
        at += 1;
    }
    if !tree.nodes[sibling].leaf {
        at = 0;
        while at < tree.nodes[sibling].key_count {
            tree.nodes[sibling].children[at] = tree.nodes[sibling].children[at + 1];
            at += 1;
        }
        tree.nodes[sibling].children[tree.nodes[sibling].key_count] = -1;
    }
    tree.nodes[sibling].key_count -= 1;
    tree.nodes[sibling].keys[tree.nodes[sibling].key_count] = default<K>();
    tree.nodes[sibling].values[tree.nodes[sibling].key_count] = default<V>();
    tree.nodes[child].key_count += 1;
}

fn btree_merge_children<K, V>(tree: BTree<K, V>&, parent: i64, index: i64) {
    let left = tree.nodes[parent].children[index];
    let right = tree.nodes[parent].children[index + 1];
    tree.nodes[left].keys[BTREE_MIN_KEYS] = tree.nodes[parent].keys[index];
    tree.nodes[left].values[BTREE_MIN_KEYS] = tree.nodes[parent].values[index];
    for offset in tree.nodes[right].key_count {
        tree.nodes[left].keys[BTREE_DEGREE + offset] = tree.nodes[right].keys[offset];
        tree.nodes[left].values[BTREE_DEGREE + offset] = tree.nodes[right].values[offset];
    }
    if !tree.nodes[left].leaf {
        for offset in 0..tree.nodes[right].key_count + 1 {
            tree.nodes[left].children[BTREE_DEGREE + offset] = tree.nodes[right].children[offset];
        }
    }
    tree.nodes[left].key_count += tree.nodes[right].key_count + 1;
    var at = index;
    while at < tree.nodes[parent].key_count - 1 {
        tree.nodes[parent].keys[at] = tree.nodes[parent].keys[at + 1];
        tree.nodes[parent].values[at] = tree.nodes[parent].values[at + 1];
        at += 1;
    }
    at = index + 1;
    while at < tree.nodes[parent].key_count {
        tree.nodes[parent].children[at] = tree.nodes[parent].children[at + 1];
        at += 1;
    }
    tree.nodes[parent].key_count -= 1;
    tree.nodes[parent].keys[tree.nodes[parent].key_count] = default<K>();
    tree.nodes[parent].values[tree.nodes[parent].key_count] = default<V>();
    tree.nodes[parent].children[tree.nodes[parent].key_count + 1] = -1;
    btree_free_node(tree, right);
}

fn btree_rightmost<K, V>(tree: BTree<K, V>&, node: i64) -> i64 {
    var current = node;
    while !tree.nodes[current].leaf { current = tree.nodes[current].children[tree.nodes[current].key_count]; }
    return current;
}

fn btree_leftmost<K, V>(tree: BTree<K, V>&, node: i64) -> i64 {
    var current = node;
    while !tree.nodes[current].leaf { current = tree.nodes[current].children[0]; }
    return current;
}

recursive fn btree_delete_node<K, V, F: fn(K, K) -> bool>(tree: BTree<K, V>&, node: i64, key: K) -> bool {
    var index = 0;
    while index < tree.nodes[node].key_count && F(tree.nodes[node].keys[index], key) { index += 1; }
    let found = index < tree.nodes[node].key_count && !F(key, tree.nodes[node].keys[index]);
    if found {
        if tree.nodes[node].leaf {
            btree_remove_leaf_key(tree, node, index);
            return true;
        }
        let left = tree.nodes[node].children[index];
        let right = tree.nodes[node].children[index + 1];
        if tree.nodes[left].key_count >= BTREE_DEGREE {
            let predecessor = btree_rightmost(tree, left);
            let pred_index = tree.nodes[predecessor].key_count - 1;
            tree.nodes[node].keys[index] = tree.nodes[predecessor].keys[pred_index];
            tree.nodes[node].values[index] = tree.nodes[predecessor].values[pred_index];
            return btree_delete_node(tree, left, tree.nodes[node].keys[index], F);
        }
        if tree.nodes[right].key_count >= BTREE_DEGREE {
            let successor = btree_leftmost(tree, right);
            tree.nodes[node].keys[index] = tree.nodes[successor].keys[0];
            tree.nodes[node].values[index] = tree.nodes[successor].values[0];
            return btree_delete_node(tree, right, tree.nodes[node].keys[index], F);
        }
        btree_merge_children(tree, node, index);
        return btree_delete_node(tree, left, key, F);
    }
    if tree.nodes[node].leaf { return false; }
    let child = tree.nodes[node].children[index];
    if tree.nodes[child].key_count == BTREE_MIN_KEYS {
        if index > 0 && tree.nodes[tree.nodes[node].children[index - 1]].key_count >= BTREE_DEGREE {
            btree_borrow_previous(tree, node, index);
        } else if index < tree.nodes[node].key_count && tree.nodes[tree.nodes[node].children[index + 1]].key_count >= BTREE_DEGREE {
            btree_borrow_next(tree, node, index);
        } else if index < tree.nodes[node].key_count {
            btree_merge_children(tree, node, index);
        } else {
            btree_merge_children(tree, node, index - 1);
            index -= 1;
        }
    }
    return btree_delete_node(tree, tree.nodes[node].children[index], key, F);
}

fn btree_delete<K, V, F: fn(K, K) -> bool>(tree: BTree<K, V>&, key: K) -> bool {
    if btree_find(tree, key, F) < 0 { return false; }
    if !btree_delete_node(tree, tree.root, key, F) { return false; }
    tree.length -= 1;
    if tree.nodes[tree.root].key_count == 0 {
        if tree.nodes[tree.root].leaf {
            btree_free_node(tree, tree.root);
            tree.root = -1;
        } else {
            let old_root = tree.root;
            tree.root = tree.nodes[old_root].children[0];
            btree_free_node(tree, old_root);
        }
    }
    return true;
}

recursive fn btree_append_keys<K, V>(tree: BTree<K, V>&, node: i64, keys: K[>..]&) {
    if node < 0 { return; }
    for index in tree.nodes[node].key_count {
        if !tree.nodes[node].leaf { btree_append_keys(tree, tree.nodes[node].children[index], keys); }
        keys.push(tree.nodes[node].keys[index]);
    }
    if !tree.nodes[node].leaf { btree_append_keys(tree, tree.nodes[node].children[tree.nodes[node].key_count], keys); }
}

fn btree_keys<K, V>(tree: BTree<K, V>&) -> K[>..] {
    var keys: K[>..] = [];
    btree_append_keys(tree, tree.root, keys);
    return keys;
}

recursive fn btree_check_height<K, V>(tree: BTree<K, V>&, node: i64, root: bool) -> i64 {
    let count = tree.nodes[node].key_count;
    assert(count <= BTREE_MAX_KEYS && (root || count >= BTREE_MIN_KEYS));
    if tree.nodes[node].leaf { return 1; }
    let height = btree_check_height(tree, tree.nodes[node].children[0], false);
    for index in 1..count + 1 { assert(btree_check_height(tree, tree.nodes[node].children[index], false) == height); }
    for index in count + 1..8 { assert(tree.nodes[node].children[index] == -1); }
    return height + 1;
}

fn less_i64(a: i64, b: i64) -> bool { return a < b; }

fn main() {
    var tree = BTree<i64, i64> { root: -1, length: 0, free_head: -1, nodes: [] };
    for key in [8, 3, 10, 1, 6, 14, 4, 7, 13] { assert(!btree_set(tree, key, key * 10, less_i64)); }
    assert(tree.length == 9 && btree_check_height(tree, tree.root, true) > 0);
    assert(btree_set(tree, 6, 999, less_i64));
    var found = 0;
    assert(btree_get(tree, 6, found, less_i64) && found == 999);
    assert(btree_delete(tree, 8, less_i64));
    assert(btree_delete(tree, 3, less_i64));
    assert(!btree_delete(tree, 99, less_i64));
    let small_keys = btree_keys(tree);
    assert(small_keys.len == 7);
    assert(small_keys[0] == 1 && small_keys[1] == 4 && small_keys[2] == 6 && small_keys[3] == 7);
    assert(small_keys[4] == 10 && small_keys[5] == 13 && small_keys[6] == 14);

    var stress = BTree<i64, i64> { root: -1, length: 0, free_head: -1, nodes: [] };
    for key in 512 { btree_set(stress, key, key * 2, less_i64); }
    assert(btree_check_height(stress, stress.root, true) > 0);
    let ordered = btree_keys(stress);
    assert(ordered.len == 512);
    for index in 1..512 { assert(ordered[index - 1] < ordered[index]); }
    for step in 512 {
        let key = (step * 131) % 512;
        assert(btree_delete(stress, key, less_i64));
        if step % 16 == 0 { assert(btree_check_height(stress, stress.root, true) > 0); }
    }
    assert(stress.root == -1 && stress.length == 0 && btree_keys(stress).len == 0);
    print("Goose generic B-tree: ok");
}
