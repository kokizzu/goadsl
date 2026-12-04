import std;

const TREAP_ACTIVE: i64 = 1;
const TREAP_FREE: i64 = 0;

struct TreapNode<K, V> {
    key: K,
    value: V,
    priority: u64,
    subtree_size: i64,
    left: i64,
    right: i64,
    free_next: i64,
    state: i64,
}

root struct TreapMap<K, V> {
    root: i64 = -1,
    length: i64 = 0,
    free_head: i64 = -1,
    rng: u64 = 0,
    nodes: TreapNode<K, V>[>..] = [],
}

fn treap_init<K, V>(tree: TreapMap<K, V>&, seed: u64) {
    tree.root = -1;
    tree.length = 0;
    tree.free_head = -1;
    tree.rng = seed;
    tree.nodes = [];
}

fn treap_next_priority<K, V>(tree: TreapMap<K, V>&) -> u64 {
    tree.rng += 0x9e3779b97f4a7c15;
    var value = tree.rng;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn treap_alloc<K, V>(tree: TreapMap<K, V>&, key: K, value: V) -> i64 {
    var index = -1;
    if tree.free_head >= 0 {
        index = tree.free_head;
        tree.free_head = tree.nodes[index].free_next;
    } else {
        tree.nodes.push(default<TreapNode<K, V>>());
        index = tree.nodes.len - 1;
    }
    tree.nodes[index] = TreapNode<K, V> {
        key: key,
        value: value,
        priority: treap_next_priority(tree),
        subtree_size: 1,
        left: -1,
        right: -1,
        free_next: -1,
        state: TREAP_ACTIVE,
    };
    return index;
}

fn treap_free<K, V>(tree: TreapMap<K, V>&, index: i64) {
    tree.nodes[index].key = default<K>();
    tree.nodes[index].value = default<V>();
    tree.nodes[index].priority = 0;
    tree.nodes[index].subtree_size = 0;
    tree.nodes[index].left = -1;
    tree.nodes[index].right = -1;
    tree.nodes[index].free_next = tree.free_head;
    tree.nodes[index].state = TREAP_FREE;
    tree.free_head = index;
}

fn treap_node_size<K, V>(tree: TreapMap<K, V>&, node: i64) -> i64 {
    if node < 0 { return 0; }
    return tree.nodes[node].subtree_size;
}

fn treap_update<K, V>(tree: TreapMap<K, V>&, node: i64) {
    tree.nodes[node].subtree_size = treap_node_size(tree, tree.nodes[node].left) + treap_node_size(tree, tree.nodes[node].right) + 1;
}

fn treap_rotate_right<K, V>(tree: TreapMap<K, V>&, root: i64) -> i64 {
    let pivot = tree.nodes[root].left;
    tree.nodes[root].left = tree.nodes[pivot].right;
    tree.nodes[pivot].right = root;
    treap_update(tree, root);
    treap_update(tree, pivot);
    return pivot;
}

fn treap_rotate_left<K, V>(tree: TreapMap<K, V>&, root: i64) -> i64 {
    let pivot = tree.nodes[root].right;
    tree.nodes[root].right = tree.nodes[pivot].left;
    tree.nodes[pivot].left = root;
    treap_update(tree, root);
    treap_update(tree, pivot);
    return pivot;
}

recursive fn treap_insert_node<K, V, F: fn(K, K) -> bool>(tree: TreapMap<K, V>&, node: i64, key: K, value: V, inserted: bool&) -> i64 {
    if node < 0 { inserted = true; return treap_alloc(tree, key, value); }
    if F(key, tree.nodes[node].key) {
        let left = treap_insert_node(tree, tree.nodes[node].left, key, value, inserted, F);
        tree.nodes[node].left = left;
        if tree.nodes[left].priority > tree.nodes[node].priority { return treap_rotate_right(tree, node); }
        treap_update(tree, node);
        return node;
    }
    if F(tree.nodes[node].key, key) {
        let right = treap_insert_node(tree, tree.nodes[node].right, key, value, inserted, F);
        tree.nodes[node].right = right;
        if tree.nodes[right].priority > tree.nodes[node].priority { return treap_rotate_left(tree, node); }
        treap_update(tree, node);
        return node;
    }
    tree.nodes[node].value = value;
    inserted = false;
    return node;
}

fn treap_find<K, V, F: fn(K, K) -> bool>(tree: TreapMap<K, V>&, key: K) -> i64 {
    var node = tree.root;
    while node >= 0 {
        if F(key, tree.nodes[node].key) { node = tree.nodes[node].left; }
        else if F(tree.nodes[node].key, key) { node = tree.nodes[node].right; }
        else { return node; }
    }
    return -1;
}

fn treap_set<K, V, F: fn(K, K) -> bool>(tree: TreapMap<K, V>&, key: K, value: V) -> bool {
    var inserted = false;
    tree.root = treap_insert_node(tree, tree.root, key, value, inserted, F);
    if inserted { tree.length += 1; }
    return !inserted;
}

fn treap_get<K, V, F: fn(K, K) -> bool>(tree: TreapMap<K, V>&, key: K, value: V&) -> bool {
    let node = treap_find(tree, key, F);
    if node < 0 { return false; }
    value = tree.nodes[node].value;
    return true;
}

recursive fn treap_merge<K, V>(tree: TreapMap<K, V>&, left: i64, right: i64) -> i64 {
    if left < 0 { return right; }
    if right < 0 { return left; }
    if tree.nodes[left].priority >= tree.nodes[right].priority {
        let merged = treap_merge(tree, tree.nodes[left].right, right);
        tree.nodes[left].right = merged;
        treap_update(tree, left);
        return left;
    }
    let merged = treap_merge(tree, left, tree.nodes[right].left);
    tree.nodes[right].left = merged;
    treap_update(tree, right);
    return right;
}

recursive fn treap_delete_node<K, V, F: fn(K, K) -> bool>(tree: TreapMap<K, V>&, node: i64, key: K) -> i64 {
    if F(key, tree.nodes[node].key) {
        tree.nodes[node].left = treap_delete_node(tree, tree.nodes[node].left, key, F);
        treap_update(tree, node);
        return node;
    }
    if F(tree.nodes[node].key, key) {
        tree.nodes[node].right = treap_delete_node(tree, tree.nodes[node].right, key, F);
        treap_update(tree, node);
        return node;
    }
    let merged = treap_merge(tree, tree.nodes[node].left, tree.nodes[node].right);
    treap_free(tree, node);
    return merged;
}

fn treap_delete<K, V, F: fn(K, K) -> bool>(tree: TreapMap<K, V>&, key: K) -> bool {
    if treap_find(tree, key, F) < 0 { return false; }
    tree.root = treap_delete_node(tree, tree.root, key, F);
    tree.length -= 1;
    return true;
}

fn treap_rank<K, V, F: fn(K, K) -> bool>(tree: TreapMap<K, V>&, key: K) -> i64 {
    var rank: i64 = 0;
    var node = tree.root;
    while node >= 0 {
        if F(key, tree.nodes[node].key) { node = tree.nodes[node].left; }
        else if F(tree.nodes[node].key, key) {
            rank += treap_node_size(tree, tree.nodes[node].left) + 1;
            node = tree.nodes[node].right;
        } else { return rank + treap_node_size(tree, tree.nodes[node].left); }
    }
    return rank;
}

fn treap_select<K, V>(tree: TreapMap<K, V>&, index: i64) -> i64 {
    if index < 0 || index >= tree.length { return -1; }
    var rank = index;
    var node = tree.root;
    while node >= 0 {
        let left_size = treap_node_size(tree, tree.nodes[node].left);
        if rank < left_size { node = tree.nodes[node].left; }
        else if rank == left_size { return node; }
        else { rank -= left_size + 1; node = tree.nodes[node].right; }
    }
    return -1;
}

fn treap_keys<K, V>(tree: TreapMap<K, V>&) -> K[>..] {
    var keys: K[>..] = [];
    var stack: i64[>..] = [];
    var node = tree.root;
    while node >= 0 || stack.len > 0 {
        while node >= 0 { stack.push(node); node = tree.nodes[node].left; }
        node = stack.pop();
        keys.push(tree.nodes[node].key);
        node = tree.nodes[node].right;
    }
    return keys;
}

recursive fn treap_check_node<K, V, F: fn(K, K) -> bool>(tree: TreapMap<K, V>&, node: i64, parent: i64, lower: K, has_lower: bool, upper: K, has_upper: bool) -> i64 {
    if node < 0 { return 0; }
    assert(tree.nodes[node].state == TREAP_ACTIVE);
    if parent >= 0 { assert(tree.nodes[parent].priority >= tree.nodes[node].priority); }
    if has_lower { assert(F(lower, tree.nodes[node].key)); }
    if has_upper { assert(F(tree.nodes[node].key, upper)); }
    let left_size = treap_check_node(tree, tree.nodes[node].left, node, lower, has_lower, tree.nodes[node].key, true, F);
    let right_size = treap_check_node(tree, tree.nodes[node].right, node, tree.nodes[node].key, true, upper, has_upper, F);
    assert(tree.nodes[node].subtree_size == left_size + right_size + 1);
    return left_size + right_size + 1;
}

fn treap_verify<K, V, F: fn(K, K) -> bool>(tree: TreapMap<K, V>&) {
    let active = treap_check_node(tree, tree.root, -1, default<K>(), false, default<K>(), false, F);
    assert(active == tree.length);
    var free_count: i64 = 0;
    var free_node = tree.free_head;
    while free_node >= 0 {
        assert(tree.nodes[free_node].state == TREAP_FREE);
        free_count += 1;
        assert(free_count <= tree.nodes.len);
        free_node = tree.nodes[free_node].free_next;
    }
    var observed_free: i64 = 0;
    for index in tree.nodes.len {
        if tree.nodes[index].state == TREAP_FREE { observed_free += 1; }
        else { assert(tree.nodes[index].state == TREAP_ACTIVE); }
    }
    assert(free_count == observed_free && active + free_count == tree.nodes.len);
}

fn treap_less_i64(left: i64, right: i64) -> bool { return left < right; }
fn treap_greater_i64(left: i64, right: i64) -> bool { return left > right; }

fn main() {
    var tree = TreapMap<i64, i64> {};
    treap_init(tree, 0x20261204);
    for step in 512 {
        let key = (step * 173) % 512;
        assert(!treap_set(tree, key, key * 10, treap_less_i64));
    }
    assert(tree.length == 512);
    treap_verify(tree, treap_less_i64);
    assert(treap_set(tree, 111, 999, treap_less_i64));
    var value: i64 = 0;
    assert(treap_get(tree, 111, value, treap_less_i64) && value == 999);
    assert(!treap_get(tree, 10000, value, treap_less_i64));
    for key in 512 { assert(treap_rank(tree, key, treap_less_i64) == key); }
    for index in 512 {
        let node = treap_select(tree, index);
        assert(node >= 0 && tree.nodes[node].key == index);
    }
    assert(treap_select(tree, -1) < 0 && treap_select(tree, tree.length) < 0);
    for step in 512 {
        let key = (step * 131) % 512;
        assert(treap_delete(tree, key, treap_less_i64));
        assert(!treap_delete(tree, key, treap_less_i64));
        if step % 16 == 0 { treap_verify(tree, treap_less_i64); }
    }
    assert(tree.root < 0 && tree.length == 0);
    treap_verify(tree, treap_less_i64);
    let allocated = tree.nodes.len;
    for key in 256 { assert(!treap_set(tree, key, key + 1, treap_less_i64)); }
    assert(tree.nodes.len == allocated && tree.length == 256);
    treap_verify(tree, treap_less_i64);

    var descending = TreapMap<i64, i64> {};
    treap_init(descending, 17);
    for key in [4, 1, 9, 2, 7] { assert(!treap_set(descending, key, key * 10, treap_greater_i64)); }
    let descending_keys = treap_keys(descending);
    assert(descending_keys.len == 5);
    assert(descending_keys[0] == 9 && descending_keys[1] == 7 && descending_keys[2] == 4);
    assert(descending_keys[3] == 2 && descending_keys[4] == 1);
    assert(treap_rank(descending, 4, treap_greater_i64) == 2);
    print("Goose generic treap map: ok");
}
