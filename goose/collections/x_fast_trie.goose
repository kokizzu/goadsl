import std;

const XFAST_MAX_BITS: i64 = 64;

struct XFastNode {
    children: i64[2],
    parent: i64,
    depth: i64,
    prefix: u64,
    min_leaf: i64,
    max_leaf: i64,
    previous: i64,
    next: i64,
    key: u64,
}

struct XFastPrefixSlot {
    depth: i64,
    prefix: u64,
    node: i64,
    state: i64,
}

root struct XFastTrie {
    bits: i64 = 0,
    mask: u64 = 0,
    count: u64 = 0,
    root: i64 = -1,
    nodes: XFastNode[>..] = [],
    free_nodes: i64[>..<] = [],
    prefix_slots: XFastPrefixSlot[>..] = [],
    prefix_count: i64 = 0,
    tombstone_count: i64 = 0,
}

fn xfast_node(depth: i64, prefix: u64, parent: i64) -> XFastNode {
    return XFastNode { children: [-1, -1], parent: parent, depth: depth, prefix: prefix, min_leaf: -1, max_leaf: -1, previous: -1, next: -1, key: 0 };
}

fn xfast_hash(depth: i64, prefix: u64) -> u64 {
    var value = prefix ^ ((depth as! u64) * 11400714819323198485);
    value ^= value >> 33;
    value *= 18397679294719823053;
    value ^= value >> 33;
    value *= 14181476777654086739;
    value ^= value >> 33;
    return value;
}

fn xfast_prefix_find(trie: XFastTrie&, depth: i64, prefix: u64) -> i64 {
    if trie.prefix_slots.len == 0 { return -1; }
    let mask = trie.prefix_slots.len - 1;
    var index = (xfast_hash(depth, prefix) % (trie.prefix_slots.len as! u64)) as! i64;
    var probes = 0;
    while probes < trie.prefix_slots.len {
        let slot = trie.prefix_slots[index];
        if slot.state == 0 { return -1; }
        if slot.state == 1 && slot.depth == depth && slot.prefix == prefix { return slot.node; }
        index = (index + 1) & mask;
        probes += 1;
    }
    return -1;
}

fn xfast_prefix_insert_raw(trie: XFastTrie&, depth: i64, prefix: u64, node: i64) {
    let mask = trie.prefix_slots.len - 1;
    var index = (xfast_hash(depth, prefix) % (trie.prefix_slots.len as! u64)) as! i64;
    var first_tombstone = -1;
    var probes = 0;
    while probes < trie.prefix_slots.len {
        if trie.prefix_slots[index].state == 1 && trie.prefix_slots[index].depth == depth && trie.prefix_slots[index].prefix == prefix {
            trie.prefix_slots[index].node = node;
            return;
        }
        if trie.prefix_slots[index].state == 2 && first_tombstone < 0 { first_tombstone = index; }
        if trie.prefix_slots[index].state == 0 {
            if first_tombstone >= 0 { index = first_tombstone; trie.tombstone_count -= 1; }
            trie.prefix_slots[index] = XFastPrefixSlot { depth: depth, prefix: prefix, node: node, state: 1 };
            trie.prefix_count += 1;
            return;
        }
        index = (index + 1) & mask;
        probes += 1;
    }
    assert(first_tombstone >= 0);
    index = first_tombstone;
    trie.prefix_slots[index] = XFastPrefixSlot { depth: depth, prefix: prefix, node: node, state: 1 };
    trie.prefix_count += 1;
    trie.tombstone_count -= 1;
}

fn xfast_prefix_resize(trie: XFastTrie&, capacity: i64) {
    let old = copy(trie.prefix_slots);
    trie.prefix_slots = [];
    for _ in capacity { trie.prefix_slots.push(default<XFastPrefixSlot>()); }
    trie.prefix_count = 0;
    trie.tombstone_count = 0;
    for index in old.len {
        if old[index].state == 1 {
            xfast_prefix_insert_raw(trie, old[index].depth, old[index].prefix, old[index].node);
        }
    }
}

fn xfast_prefix_insert(trie: XFastTrie&, depth: i64, prefix: u64, node: i64) {
    if trie.prefix_slots.len == 0 { xfast_prefix_resize(trie, 128); }
    if (trie.prefix_count + trie.tombstone_count + 1) * 10 >= trie.prefix_slots.len * 7 {
        xfast_prefix_resize(trie, trie.prefix_slots.len * 2);
    }
    xfast_prefix_insert_raw(trie, depth, prefix, node);
}

fn xfast_prefix_delete(trie: XFastTrie&, depth: i64, prefix: u64) -> bool {
    if trie.prefix_slots.len == 0 { return false; }
    let mask = trie.prefix_slots.len - 1;
    var index = (xfast_hash(depth, prefix) % (trie.prefix_slots.len as! u64)) as! i64;
    var probes = 0;
    while probes < trie.prefix_slots.len {
        if trie.prefix_slots[index].state == 0 { return false; }
        if trie.prefix_slots[index].state == 1 && trie.prefix_slots[index].depth == depth && trie.prefix_slots[index].prefix == prefix {
            trie.prefix_slots[index].state = 2;
            trie.prefix_slots[index].node = -1;
            trie.prefix_count -= 1;
            trie.tombstone_count += 1;
            return true;
        }
        index = (index + 1) & mask;
        probes += 1;
    }
    return false;
}

fn xfast_init(trie: XFastTrie&, bits: i64) -> bool {
    if bits < 1 || bits > XFAST_MAX_BITS { return false; }
    trie.bits = bits;
    trie.mask = 18446744073709551615;
    if bits < 64 { trie.mask = ((1 as! u64) << bits) - 1; }
    trie.count = 0;
    trie.root = -1;
    trie.nodes = [];
    trie.free_nodes = [];
    trie.prefix_slots = [];
    trie.prefix_count = 0;
    trie.tombstone_count = 0;
    xfast_prefix_resize(trie, 128);
    trie.nodes.push(xfast_node(0, 0, -1));
    trie.root = 0;
    xfast_prefix_insert(trie, 0, 0, trie.root);
    return true;
}

fn xfast_len(trie: XFastTrie&) -> u64 { return trie.count; }

fn xfast_prefix(trie: XFastTrie&, key: u64, depth: i64) -> u64 {
    if depth == 0 { return 0; }
    return key >> (trie.bits - depth);
}

fn xfast_branch(trie: XFastTrie&, key: u64, depth: i64) -> i64 {
    return ((key >> (trie.bits - depth)) & 1) as! i64;
}

recursive fn xfast_lower_bound(trie: XFastTrie&, key: u64, leaf_out: i64&) -> bool {
    if trie.count == 0 { return false; }
    var low = 0;
    var high = trie.bits;
    while low < high {
        let middle = low + (high - low + 1) / 2;
        if xfast_prefix_find(trie, middle, xfast_prefix(trie, key, middle)) >= 0 { low = middle; }
        else { high = middle - 1; }
    }
    let node = xfast_prefix_find(trie, low, xfast_prefix(trie, key, low));
    if low == trie.bits { leaf_out = node; return node >= 0; }
    if xfast_branch(trie, key, low + 1) == 0 {
        leaf_out = trie.nodes[node].min_leaf;
        return leaf_out >= 0;
    }
    let maximum_leaf = trie.nodes[node].max_leaf;
    if maximum_leaf < 0 { return false; }
    leaf_out = trie.nodes[maximum_leaf].next;
    return leaf_out >= 0;
}

fn xfast_contains(trie: XFastTrie&, key: u64) -> bool {
    if trie.root < 0 || key > trie.mask { return false; }
    return xfast_prefix_find(trie, trie.bits, key) >= 0;
}

fn xfast_alloc_node(trie: XFastTrie&, depth: i64, prefix: u64, parent: i64) -> i64 {
    if trie.free_nodes.len > 0 {
        let last = trie.free_nodes.len - 1;
        let node = trie.free_nodes.pop();
        trie.nodes[node] = xfast_node(depth, prefix, parent);
        return node;
    }
    trie.nodes.push(xfast_node(depth, prefix, parent));
    return trie.nodes.len - 1;
}

fn xfast_release_node(trie: XFastTrie&, node: i64) {
    trie.nodes[node] = xfast_node(0, 0, -1);
    trie.free_nodes.push(node);
}

fn xfast_recalculate(trie: XFastTrie&, node: i64) {
    var minimum = -1;
    var maximum = -1;
    for branch in 2 {
        let child = trie.nodes[node].children[branch];
        if child < 0 { continue; }
        let child_min = trie.nodes[child].min_leaf;
        let child_max = trie.nodes[child].max_leaf;
        if child_min >= 0 && (minimum < 0 || trie.nodes[child_min].key < trie.nodes[minimum].key) { minimum = child_min; }
        if child_max >= 0 && (maximum < 0 || trie.nodes[child_max].key > trie.nodes[maximum].key) { maximum = child_max; }
    }
    trie.nodes[node].min_leaf = minimum;
    trie.nodes[node].max_leaf = maximum;
}

fn xfast_insert(trie: XFastTrie&, key: u64) -> bool {
    if trie.root < 0 || key > trie.mask || xfast_contains(trie, key) { return false; }
    var successor: i64 = -1;
    if trie.count > 0 { xfast_lower_bound(trie, key, successor); }
    var predecessor = trie.nodes[trie.root].max_leaf;
    if successor >= 0 { predecessor = trie.nodes[successor].previous; }

    var path: i64[65] = [-1; 65];
    path[0] = trie.root;
    var parent = trie.root;
    var depth = 1;
    while depth <= trie.bits {
        let prefix = xfast_prefix(trie, key, depth);
        var node = xfast_prefix_find(trie, depth, prefix);
        if node < 0 {
            node = xfast_alloc_node(trie, depth, prefix, parent);
            let branch = xfast_branch(trie, key, depth);
            trie.nodes[parent].children[branch] = node;
            xfast_prefix_insert(trie, depth, prefix, node);
        }
        path[depth] = node;
        parent = node;
        depth += 1;
    }
    let leaf = path[trie.bits];
    trie.nodes[leaf].key = key;
    trie.nodes[leaf].min_leaf = leaf;
    trie.nodes[leaf].max_leaf = leaf;
    trie.nodes[leaf].previous = predecessor;
    trie.nodes[leaf].next = successor;
    if predecessor >= 0 { trie.nodes[predecessor].next = leaf; }
    else { trie.nodes[trie.root].min_leaf = leaf; }
    if successor >= 0 { trie.nodes[successor].previous = leaf; }
    else { trie.nodes[trie.root].max_leaf = leaf; }
    depth = trie.bits - 1;
    while depth >= 0 { xfast_recalculate(trie, path[depth]); depth -= 1; }
    trie.count += 1;
    return true;
}

fn xfast_delete(trie: XFastTrie&, key: u64) -> bool {
    if trie.root < 0 || key > trie.mask { return false; }
    let leaf = xfast_prefix_find(trie, trie.bits, key);
    if leaf < 0 { return false; }
    let previous = trie.nodes[leaf].previous;
    let next = trie.nodes[leaf].next;
    if previous >= 0 { trie.nodes[previous].next = next; }
    else { trie.nodes[trie.root].min_leaf = next; }
    if next >= 0 { trie.nodes[next].previous = previous; }
    else { trie.nodes[trie.root].max_leaf = previous; }

    var path: i64[65] = [-1; 65];
    path[trie.bits] = leaf;
    var depth = trie.bits;
    while depth > 0 { path[depth - 1] = trie.nodes[path[depth]].parent; depth -= 1; }
    trie.count -= 1;
    assert(xfast_prefix_delete(trie, trie.bits, key));
    let leaf_parent = path[trie.bits - 1];
    trie.nodes[leaf_parent].children[xfast_branch(trie, key, trie.bits)] = -1;
    xfast_release_node(trie, leaf);

    depth = trie.bits - 1;
    while depth > 0 {
        let node = path[depth];
        if trie.nodes[node].children[0] < 0 && trie.nodes[node].children[1] < 0 {
            let parent = path[depth - 1];
            assert(xfast_prefix_delete(trie, depth, trie.nodes[node].prefix));
            trie.nodes[parent].children[xfast_branch(trie, key, depth)] = -1;
            xfast_release_node(trie, node);
        } else { xfast_recalculate(trie, node); }
        depth -= 1;
    }
    xfast_recalculate(trie, trie.root);
    return true;
}

fn xfast_min(trie: XFastTrie&, value_out: u64&) -> bool {
    if trie.root < 0 || trie.count == 0 { return false; }
    value_out = trie.nodes[trie.nodes[trie.root].min_leaf].key;
    return true;
}

fn xfast_max(trie: XFastTrie&, value_out: u64&) -> bool {
    if trie.root < 0 || trie.count == 0 { return false; }
    value_out = trie.nodes[trie.nodes[trie.root].max_leaf].key;
    return true;
}

fn xfast_predecessor(trie: XFastTrie&, key: u64, value_out: u64&) -> bool {
    if trie.root < 0 || trie.count == 0 { return false; }
    if key > trie.mask {
        value_out = trie.nodes[trie.nodes[trie.root].max_leaf].key;
        return true;
    }
    var leaf: i64 = -1;
    if !xfast_lower_bound(trie, key, leaf) { leaf = trie.nodes[trie.root].max_leaf; }
    else { leaf = trie.nodes[leaf].previous; }
    if leaf < 0 { return false; }
    value_out = trie.nodes[leaf].key;
    return true;
}

fn xfast_successor(trie: XFastTrie&, key: u64, value_out: u64&) -> bool {
    if trie.root < 0 || trie.count == 0 || key > trie.mask { return false; }
    var leaf: i64 = -1;
    if !xfast_lower_bound(trie, key, leaf) { return false; }
    if trie.nodes[leaf].key == key { leaf = trie.nodes[leaf].next; }
    if leaf < 0 { return false; }
    value_out = trie.nodes[leaf].key;
    return true;
}

recursive fn xfast_verify_node(trie: XFastTrie&, node: i64, depth: i64, prefix: u64, leaf_count: u64&) -> bool {
    if trie.nodes[node].depth != depth || trie.nodes[node].prefix != prefix || xfast_prefix_find(trie, depth, prefix) != node { return false; }
    if depth == trie.bits {
        if trie.nodes[node].children[0] >= 0 || trie.nodes[node].children[1] >= 0 || trie.nodes[node].key != prefix || trie.nodes[node].min_leaf != node || trie.nodes[node].max_leaf != node { return false; }
        leaf_count += 1;
        return true;
    }
    var minimum: i64 = -1;
    var maximum: i64 = -1;
    for branch in 2 {
        let child = trie.nodes[node].children[branch];
        if child < 0 { continue; }
        if trie.nodes[child].parent != node || !xfast_verify_node(trie, child, depth + 1, (prefix << 1) | (branch as! u64), leaf_count) { return false; }
        let child_min = trie.nodes[child].min_leaf;
        let child_max = trie.nodes[child].max_leaf;
        if minimum < 0 || trie.nodes[child_min].key < trie.nodes[minimum].key { minimum = child_min; }
        if maximum < 0 || trie.nodes[child_max].key > trie.nodes[maximum].key { maximum = child_max; }
    }
    if trie.nodes[node].min_leaf != minimum || trie.nodes[node].max_leaf != maximum { return false; }
    if node != trie.root && minimum < 0 { return false; }
    return true;
}

fn xfast_verify(trie: XFastTrie&) -> bool {
    if trie.root < 0 || trie.prefix_slots.len == 0 { return false; }
    var leaves: u64 = 0;
    if !xfast_verify_node(trie, trie.root, 0, 0, leaves) || leaves != trie.count || trie.prefix_count as! u64 != trie.nodes.len as! u64 - trie.free_nodes.len as! u64 { return false; }
    var previous: i64 = -1;
    var leaf = trie.nodes[trie.root].min_leaf;
    var threaded: u64 = 0;
    while leaf >= 0 {
        if trie.nodes[leaf].previous != previous || (previous >= 0 && trie.nodes[previous].key >= trie.nodes[leaf].key) { return false; }
        previous = leaf;
        leaf = trie.nodes[leaf].next;
        threaded += 1;
    }
    if threaded != trie.count || previous != trie.nodes[trie.root].max_leaf { return false; }
    for index in trie.prefix_slots.len {
        if trie.prefix_slots[index].state == 1 && xfast_prefix_find(trie, trie.prefix_slots[index].depth, trie.prefix_slots[index].prefix) != trie.prefix_slots[index].node { return false; }
    }
    return true;
}

fn xfast_check_edges(width: i64) {
    var trie = XFastTrie {};
    assert(xfast_init(trie, width));
    let maximum = trie.mask;
    let values: u64[4] = [maximum, 0, maximum / 2, 1];
    for index in values.len {
        let key = values[index];
        let existed = xfast_contains(trie, key);
        assert(xfast_insert(trie, key) == !existed);
        assert(!xfast_insert(trie, key));
    }
    var result: u64 = 0;
    assert(xfast_min(trie, result) && result == 0);
    assert(xfast_max(trie, result) && result == maximum);
    assert(xfast_predecessor(trie, maximum, result));
    assert(!xfast_successor(trie, maximum, result));
    assert(xfast_verify(trie));
    for index in values.len { if xfast_contains(trie, values[index]) { assert(xfast_delete(trie, values[index])); } }
    assert(xfast_len(trie) == 0);
    assert(xfast_insert(trie, maximum) && xfast_insert(trie, 0));
    assert(xfast_verify(trie));
}

fn xfast_next_random(state: u64&) -> u64 {
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return state;
}

fn main() {
    var invalid_low = XFastTrie {};
    var invalid_high = XFastTrie {};
    assert(!xfast_init(invalid_low, 0));
    assert(!xfast_init(invalid_high, XFAST_MAX_BITS + 1));
    xfast_check_edges(1);
    xfast_check_edges(6);
    xfast_check_edges(7);
    xfast_check_edges(12);
    xfast_check_edges(20);
    xfast_check_edges(32);
    xfast_check_edges(64);

    var trie = XFastTrie {};
    assert(xfast_init(trie, 12));
    var present: bool[4096] = [false; 4096];
    var expected_count: i64 = 0;
    var state: u64 = 88172645463325252;
    for step in 5000 {
        let random = xfast_next_random(state);
        let key = random & 4095;
        let index = key as! i64;
        if random % 3 != 0 {
            let expected_insert = !present[index];
            assert(xfast_insert(trie, key) == expected_insert);
            if expected_insert { present[index] = true; expected_count += 1; }
        } else {
            let expected_delete = present[index];
            assert(xfast_delete(trie, key) == expected_delete);
            if expected_delete { present[index] = false; expected_count -= 1; }
        }
        if step % 83 == 0 || step == 4999 {
            assert(xfast_len(trie) == expected_count as! u64);
            assert(xfast_verify(trie));
            var expected_min: i64 = -1;
            var expected_max: i64 = -1;
            for candidate in 4096 {
                if present[candidate] {
                    if expected_min < 0 { expected_min = candidate; }
                    expected_max = candidate;
                }
            }
            var result: u64 = 0;
            assert(xfast_min(trie, result) == (expected_min >= 0));
            if expected_min >= 0 { assert(result == expected_min as! u64); }
            assert(xfast_max(trie, result) == (expected_max >= 0));
            if expected_max >= 0 { assert(result == expected_max as! u64); }
            for query in 4096 {
                if query % 251 != 0 { continue; }
                var expected_pred: i64 = -1;
                var cursor = query - 1;
                while cursor >= 0 {
                    if present[cursor] { expected_pred = cursor; break; }
                    cursor -= 1;
                }
                var expected_succ: i64 = -1;
                cursor = query + 1;
                while cursor < 4096 {
                    if present[cursor] { expected_succ = cursor; break; }
                    cursor += 1;
                }
                var found = xfast_contains(trie, query as! u64);
                assert(found == present[query]);
                found = xfast_predecessor(trie, query as! u64, result);
                assert(found == (expected_pred >= 0));
                if expected_pred >= 0 { assert(result == expected_pred as! u64); }
                found = xfast_successor(trie, query as! u64, result);
                assert(found == (expected_succ >= 0));
                if expected_succ >= 0 { assert(result == expected_succ as! u64); }
            }
        }
    }
    print("Goose X-fast trie: ok");
}
