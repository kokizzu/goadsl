import std;

const ZIP_ACTIVE: i64 = 1;
const ZIP_FREE: i64 = 0;

struct ZipNode<K, V> {
    key: K,
    value: V,
    rank: u8,
    left: i64,
    right: i64,
    free_next: i64,
    state: i64,
}

root struct ZipTreeMap<K, V> {
    root: i64 = -1,
    length: i64 = 0,
    free_head: i64 = -1,
    rng: u64 = 0,
    nodes: ZipNode<K, V>[>..] = [],
}

fn zip_init<K, V>(tree: ZipTreeMap<K, V>&, seed: u64) {
    tree.root = -1;
    tree.length = 0;
    tree.free_head = -1;
    tree.rng = seed;
    tree.nodes = [];
}

fn zip_next_rank<K, V>(tree: ZipTreeMap<K, V>&) -> u8 {
    tree.rng += 0x9e3779b97f4a7c15;
    var value = tree.rng;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    value = value ^ (value >> 31);
    var rank: u8 = 0;
    while (value & 1) == 1 {
        rank += 1;
        value >>= 1;
    }
    return rank;
}

fn zip_alloc<K, V>(tree: ZipTreeMap<K, V>&, key: K, value: V) -> i64 {
    var index = -1;
    if tree.free_head >= 0 {
        index = tree.free_head;
        tree.free_head = tree.nodes[index].free_next;
    } else {
        tree.nodes.push(default<ZipNode<K, V>>());
        index = tree.nodes.len - 1;
    }
    tree.nodes[index] = ZipNode<K, V> {
        key: key,
        value: value,
        rank: zip_next_rank(tree),
        left: -1,
        right: -1,
        free_next: -1,
        state: ZIP_ACTIVE,
    };
    return index;
}

fn zip_free<K, V>(tree: ZipTreeMap<K, V>&, index: i64) {
    tree.nodes[index].key = default<K>();
    tree.nodes[index].value = default<V>();
    tree.nodes[index].rank = 0;
    tree.nodes[index].left = -1;
    tree.nodes[index].right = -1;
    tree.nodes[index].free_next = tree.free_head;
    tree.nodes[index].state = ZIP_FREE;
    tree.free_head = index;
}

fn zip_above<K, V, F: fn(K, K) -> bool>(tree: ZipTreeMap<K, V>&, candidate: i64, node: i64) -> bool {
    return tree.nodes[candidate].rank > tree.nodes[node].rank ||
        (tree.nodes[candidate].rank == tree.nodes[node].rank && F(tree.nodes[candidate].key, tree.nodes[node].key));
}

recursive fn zip_insert_node<K, V, F: fn(K, K) -> bool>(tree: ZipTreeMap<K, V>&, node: i64, key: K, value: V, inserted: bool&, candidate: i64&, bubbled: bool&) -> i64 {
    if node < 0 {
        candidate = zip_alloc(tree, key, value);
        inserted = true;
        bubbled = true;
        return candidate;
    }
    if F(key, tree.nodes[node].key) {
        var child_bubbled = false;
        let child = zip_insert_node(tree, tree.nodes[node].left, key, value, inserted, candidate, child_bubbled, F);
        tree.nodes[node].left = child;
        if !inserted || !child_bubbled {
            bubbled = false;
            return node;
        }
        if zip_above(tree, candidate, node, F) {
            tree.nodes[node].left = tree.nodes[candidate].right;
            tree.nodes[candidate].right = node;
            bubbled = true;
            return candidate;
        }
        bubbled = false;
        return node;
    }
    if F(tree.nodes[node].key, key) {
        var child_bubbled = false;
        let child = zip_insert_node(tree, tree.nodes[node].right, key, value, inserted, candidate, child_bubbled, F);
        tree.nodes[node].right = child;
        if !inserted || !child_bubbled {
            bubbled = false;
            return node;
        }
        if zip_above(tree, candidate, node, F) {
            tree.nodes[node].right = tree.nodes[candidate].left;
            tree.nodes[candidate].left = node;
            bubbled = true;
            return candidate;
        }
        bubbled = false;
        return node;
    }
    tree.nodes[node].value = value;
    inserted = false;
    candidate = -1;
    bubbled = false;
    return node;
}

fn zip_set<K, V, F: fn(K, K) -> bool>(tree: ZipTreeMap<K, V>&, key: K, value: V) -> bool {
    var inserted = false;
    var candidate: i64 = -1;
    var bubbled = false;
    tree.root = zip_insert_node(tree, tree.root, key, value, inserted, candidate, bubbled, F);
    if inserted { tree.length += 1; }
    return !inserted;
}

fn zip_find<K, V, F: fn(K, K) -> bool>(tree: ZipTreeMap<K, V>&, key: K) -> i64 {
    var node = tree.root;
    while node >= 0 {
        if F(key, tree.nodes[node].key) { node = tree.nodes[node].left; }
        else if F(tree.nodes[node].key, key) { node = tree.nodes[node].right; }
        else { return node; }
    }
    return -1;
}

fn zip_get<K, V, F: fn(K, K) -> bool>(tree: ZipTreeMap<K, V>&, key: K, value: V&) -> bool {
    let node = zip_find(tree, key, F);
    if node < 0 { return false; }
    value = tree.nodes[node].value;
    return true;
}

recursive fn zip_merge<K, V>(tree: ZipTreeMap<K, V>&, left: i64, right: i64) -> i64 {
    if left < 0 { return right; }
    if right < 0 { return left; }
    if tree.nodes[left].rank >= tree.nodes[right].rank {
        let merged = zip_merge(tree, tree.nodes[left].right, right);
        tree.nodes[left].right = merged;
        return left;
    }
    let merged = zip_merge(tree, left, tree.nodes[right].left);
    tree.nodes[right].left = merged;
    return right;
}

recursive fn zip_delete_node<K, V, F: fn(K, K) -> bool>(tree: ZipTreeMap<K, V>&, node: i64, key: K, deleted: bool&) -> i64 {
    if node < 0 { deleted = false; return -1; }
    if F(key, tree.nodes[node].key) {
        tree.nodes[node].left = zip_delete_node(tree, tree.nodes[node].left, key, deleted, F);
        return node;
    }
    if F(tree.nodes[node].key, key) {
        tree.nodes[node].right = zip_delete_node(tree, tree.nodes[node].right, key, deleted, F);
        return node;
    }
    let merged = zip_merge(tree, tree.nodes[node].left, tree.nodes[node].right);
    zip_free(tree, node);
    deleted = true;
    return merged;
}

fn zip_delete<K, V, F: fn(K, K) -> bool>(tree: ZipTreeMap<K, V>&, key: K) -> bool {
    var deleted = false;
    tree.root = zip_delete_node(tree, tree.root, key, deleted, F);
    if deleted { tree.length -= 1; }
    return deleted;
}

fn zip_keys<K, V>(tree: ZipTreeMap<K, V>&) -> K[>..] {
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

recursive fn zip_check_node<K, V, F: fn(K, K) -> bool>(tree: ZipTreeMap<K, V>&, node: i64, parent: i64, lower: K, has_lower: bool, upper: K, has_upper: bool) -> i64 {
    if node < 0 { return 0; }
    assert(tree.nodes[node].state == ZIP_ACTIVE);
    if parent >= 0 {
        if F(tree.nodes[node].key, tree.nodes[parent].key) { assert(tree.nodes[node].rank < tree.nodes[parent].rank); }
        else { assert(tree.nodes[node].rank <= tree.nodes[parent].rank); }
    }
    if has_lower { assert(F(lower, tree.nodes[node].key)); }
    if has_upper { assert(F(tree.nodes[node].key, upper)); }
    let left_count = zip_check_node(tree, tree.nodes[node].left, node, lower, has_lower, tree.nodes[node].key, true, F);
    let right_count = zip_check_node(tree, tree.nodes[node].right, node, tree.nodes[node].key, true, upper, has_upper, F);
    return left_count + right_count + 1;
}

fn zip_verify<K, V, F: fn(K, K) -> bool>(tree: ZipTreeMap<K, V>&) {
    let active = zip_check_node(tree, tree.root, -1, default<K>(), false, default<K>(), false, F);
    assert(active == tree.length);
    var free_count: i64 = 0;
    var free_node = tree.free_head;
    while free_node >= 0 {
        assert(tree.nodes[free_node].state == ZIP_FREE);
        free_count += 1;
        assert(free_count <= tree.nodes.len);
        free_node = tree.nodes[free_node].free_next;
    }
    var observed_free: i64 = 0;
    for index in tree.nodes.len {
        if tree.nodes[index].state == ZIP_FREE { observed_free += 1; }
        else { assert(tree.nodes[index].state == ZIP_ACTIVE); }
    }
    assert(free_count == observed_free && active + free_count == tree.nodes.len);
}

fn zip_less_i64(left: i64, right: i64) -> bool { return left < right; }
fn zip_greater_i64(left: i64, right: i64) -> bool { return left > right; }

fn main() {
    var rank_fixture = ZipTreeMap<i64, i64> {};
    zip_init(rank_fixture, 0x20261204);
    let expected_ranks: u8[12] = [0, 2, 1, 2, 0, 1, 0, 0, 1, 0, 0, 1];
    for index in 12 { assert(zip_next_rank(rank_fixture) == expected_ranks[index]); }

    var tree = ZipTreeMap<i64, i64> {};
    zip_init(tree, 0x20261204);
    for step in 512 {
        let key = (step * 173) % 512;
        assert(!zip_set(tree, key, key * 10, zip_less_i64));
    }
    assert(tree.length == 512);
    zip_verify(tree, zip_less_i64);
    assert(zip_set(tree, 111, 999, zip_less_i64));
    var value: i64 = 0;
    assert(zip_get(tree, 111, value, zip_less_i64) && value == 999);
    assert(!zip_get(tree, 10000, value, zip_less_i64));
    for key in 512 { assert(zip_find(tree, key, zip_less_i64) >= 0); }
    let keys = zip_keys(tree);
    assert(keys.len == 512);
    for index in 512 { assert(keys[index] == index); }
    for step in 512 {
        let key = (step * 131) % 512;
        assert(zip_delete(tree, key, zip_less_i64));
        assert(!zip_delete(tree, key, zip_less_i64));
        if step % 16 == 0 { zip_verify(tree, zip_less_i64); }
    }
    assert(tree.root < 0 && tree.length == 0);
    zip_verify(tree, zip_less_i64);
    let allocated = tree.nodes.len;
    for key in 256 { assert(!zip_set(tree, key, key + 1, zip_less_i64)); }
    assert(tree.nodes.len == allocated && tree.length == 256);
    zip_verify(tree, zip_less_i64);

    var descending = ZipTreeMap<i64, i64> {};
    zip_init(descending, 99);
    for key in [4, 1, 9, 2, 7] { assert(!zip_set(descending, key, key * 10, zip_greater_i64)); }
    let descending_keys = zip_keys(descending);
    assert(descending_keys.len == 5);
    assert(descending_keys[0] == 9 && descending_keys[1] == 7 && descending_keys[2] == 4);
    assert(descending_keys[3] == 2 && descending_keys[4] == 1);
    zip_verify(descending, zip_greater_i64);
    print("Goose generic zip-tree map: ok");
}
