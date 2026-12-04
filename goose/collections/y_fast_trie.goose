import std;

// Goose root owners cannot nest, so this implementation owns its X-fast index fields inline.
const YFAST_XFAST_MAX_BITS: i64 = 64;

struct YFastXFastNode {
    children: i64[2],
    parent: i64,
    depth: i64,
    prefix: u64,
    min_leaf: i64,
    max_leaf: i64,
    previous: i64,
    next: i64,
    key: u64,
    payload: i64,
}

struct YFastXFastPrefixSlot {
    depth: i64,
    prefix: u64,
    node: i64,
    state: i64,
}

struct YFastTreapNode {
    key: u64,
    priority: u64,
    left: i64,
    right: i64,
    size: i64,
}

root struct YFastTrie {
    bits: i64 = 0,
    mask: u64 = 0,
    xfast_count: u64 = 0,
    root: i64 = -1,
    xfast_nodes: YFastXFastNode[>..] = [],
    free_xfast_nodes: i64[>..<] = [],
    prefix_slots: YFastXFastPrefixSlot[>..] = [],
    prefix_count: i64 = 0,
    tombstone_count: i64 = 0,
    count: u64 = 0,
    bucket_width: i64 = 0,
    random_state: u64 = 0,
    treap_nodes: YFastTreapNode[>..] = [],
    free_treap_nodes: i64[>..<] = [],
}

fn yfast_xfast_node(depth: i64, prefix: u64, parent: i64) -> YFastXFastNode {
    return YFastXFastNode { children: [-1, -1], parent: parent, depth: depth, prefix: prefix, min_leaf: -1, max_leaf: -1, previous: -1, next: -1, key: 0, payload: -1 };
}

fn yfast_xfast_hash(depth: i64, prefix: u64) -> u64 {
    var value = prefix ^ ((depth as! u64) * 11400714819323198485);
    value ^= value >> 33;
    value *= 18397679294719823053;
    value ^= value >> 33;
    value *= 14181476777654086739;
    value ^= value >> 33;
    return value;
}

fn yfast_xfast_prefix_find(trie: YFastTrie&, depth: i64, prefix: u64) -> i64 {
    if trie.prefix_slots.len == 0 { return -1; }
    let mask = trie.prefix_slots.len - 1;
    var index = (yfast_xfast_hash(depth, prefix) % (trie.prefix_slots.len as! u64)) as! i64;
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

fn yfast_xfast_prefix_insert_raw(trie: YFastTrie&, depth: i64, prefix: u64, node: i64) {
    let mask = trie.prefix_slots.len - 1;
    var index = (yfast_xfast_hash(depth, prefix) % (trie.prefix_slots.len as! u64)) as! i64;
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
            trie.prefix_slots[index] = YFastXFastPrefixSlot { depth: depth, prefix: prefix, node: node, state: 1 };
            trie.prefix_count += 1;
            return;
        }
        index = (index + 1) & mask;
        probes += 1;
    }
    assert(first_tombstone >= 0);
    index = first_tombstone;
    trie.prefix_slots[index] = YFastXFastPrefixSlot { depth: depth, prefix: prefix, node: node, state: 1 };
    trie.prefix_count += 1;
    trie.tombstone_count -= 1;
}

fn yfast_xfast_prefix_resize(trie: YFastTrie&, capacity: i64) {
    let old = copy(trie.prefix_slots);
    trie.prefix_slots = [];
    for _ in capacity { trie.prefix_slots.push(default<YFastXFastPrefixSlot>()); }
    trie.prefix_count = 0;
    trie.tombstone_count = 0;
    for index in old.len {
        if old[index].state == 1 {
            yfast_xfast_prefix_insert_raw(trie, old[index].depth, old[index].prefix, old[index].node);
        }
    }
}

fn yfast_xfast_prefix_insert(trie: YFastTrie&, depth: i64, prefix: u64, node: i64) {
    if trie.prefix_slots.len == 0 { yfast_xfast_prefix_resize(trie, 128); }
    if (trie.prefix_count + trie.tombstone_count + 1) * 10 >= trie.prefix_slots.len * 7 {
        yfast_xfast_prefix_resize(trie, trie.prefix_slots.len * 2);
    }
    yfast_xfast_prefix_insert_raw(trie, depth, prefix, node);
}

fn yfast_xfast_prefix_delete(trie: YFastTrie&, depth: i64, prefix: u64) -> bool {
    if trie.prefix_slots.len == 0 { return false; }
    let mask = trie.prefix_slots.len - 1;
    var index = (yfast_xfast_hash(depth, prefix) % (trie.prefix_slots.len as! u64)) as! i64;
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

fn yfast_xfast_init(trie: YFastTrie&, bits: i64) -> bool {
    if bits < 1 || bits > YFAST_XFAST_MAX_BITS { return false; }
    trie.bits = bits;
    trie.mask = 18446744073709551615;
    if bits < 64 { trie.mask = ((1 as! u64) << bits) - 1; }
    trie.xfast_count = 0;
    trie.root = -1;
    trie.xfast_nodes = [];
    trie.free_xfast_nodes = [];
    trie.prefix_slots = [];
    trie.prefix_count = 0;
    trie.tombstone_count = 0;
    yfast_xfast_prefix_resize(trie, 128);
    trie.xfast_nodes.push(yfast_xfast_node(0, 0, -1));
    trie.root = 0;
    yfast_xfast_prefix_insert(trie, 0, 0, trie.root);
    return true;
}

fn yfast_xfast_len(trie: YFastTrie&) -> u64 { return trie.xfast_count; }

fn yfast_xfast_prefix(trie: YFastTrie&, key: u64, depth: i64) -> u64 {
    if depth == 0 { return 0; }
    return key >> (trie.bits - depth);
}

fn yfast_xfast_branch(trie: YFastTrie&, key: u64, depth: i64) -> i64 {
    return ((key >> (trie.bits - depth)) & 1) as! i64;
}

recursive fn yfast_xfast_lower_bound(trie: YFastTrie&, key: u64, leaf_out: i64&) -> bool {
    if trie.xfast_count == 0 { return false; }
    var low = 0;
    var high = trie.bits;
    while low < high {
        let middle = low + (high - low + 1) / 2;
        if yfast_xfast_prefix_find(trie, middle, yfast_xfast_prefix(trie, key, middle)) >= 0 { low = middle; }
        else { high = middle - 1; }
    }
    let node = yfast_xfast_prefix_find(trie, low, yfast_xfast_prefix(trie, key, low));
    if low == trie.bits { leaf_out = node; return node >= 0; }
    if yfast_xfast_branch(trie, key, low + 1) == 0 {
        leaf_out = trie.xfast_nodes[node].min_leaf;
        return leaf_out >= 0;
    }
    let maximum_leaf = trie.xfast_nodes[node].max_leaf;
    if maximum_leaf < 0 { return false; }
    leaf_out = trie.xfast_nodes[maximum_leaf].next;
    return leaf_out >= 0;
}

fn yfast_xfast_contains(trie: YFastTrie&, key: u64) -> bool {
    if trie.root < 0 || key > trie.mask { return false; }
    return yfast_xfast_prefix_find(trie, trie.bits, key) >= 0;
}

fn yfast_xfast_alloc_node(trie: YFastTrie&, depth: i64, prefix: u64, parent: i64) -> i64 {
    if trie.free_xfast_nodes.len > 0 {
        let last = trie.free_xfast_nodes.len - 1;
        let node = trie.free_xfast_nodes.pop();
        trie.xfast_nodes[node] = yfast_xfast_node(depth, prefix, parent);
        return node;
    }
    trie.xfast_nodes.push(yfast_xfast_node(depth, prefix, parent));
    return trie.xfast_nodes.len - 1;
}

fn yfast_xfast_release_node(trie: YFastTrie&, node: i64) {
    trie.xfast_nodes[node] = yfast_xfast_node(0, 0, -1);
    trie.free_xfast_nodes.push(node);
}

fn yfast_xfast_recalculate(trie: YFastTrie&, node: i64) {
    var minimum = -1;
    var maximum = -1;
    for branch in 2 {
        let child = trie.xfast_nodes[node].children[branch];
        if child < 0 { continue; }
        let child_min = trie.xfast_nodes[child].min_leaf;
        let child_max = trie.xfast_nodes[child].max_leaf;
        if child_min >= 0 && (minimum < 0 || trie.xfast_nodes[child_min].key < trie.xfast_nodes[minimum].key) { minimum = child_min; }
        if child_max >= 0 && (maximum < 0 || trie.xfast_nodes[child_max].key > trie.xfast_nodes[maximum].key) { maximum = child_max; }
    }
    trie.xfast_nodes[node].min_leaf = minimum;
    trie.xfast_nodes[node].max_leaf = maximum;
}

fn yfast_xfast_insert(trie: YFastTrie&, key: u64) -> bool {
    if trie.root < 0 || key > trie.mask || yfast_xfast_contains(trie, key) { return false; }
    var successor: i64 = -1;
    if trie.xfast_count > 0 { yfast_xfast_lower_bound(trie, key, successor); }
    var predecessor = trie.xfast_nodes[trie.root].max_leaf;
    if successor >= 0 { predecessor = trie.xfast_nodes[successor].previous; }

    var path: i64[65] = [-1; 65];
    path[0] = trie.root;
    var parent = trie.root;
    var depth = 1;
    while depth <= trie.bits {
        let prefix = yfast_xfast_prefix(trie, key, depth);
        var node = yfast_xfast_prefix_find(trie, depth, prefix);
        if node < 0 {
            node = yfast_xfast_alloc_node(trie, depth, prefix, parent);
            let branch = yfast_xfast_branch(trie, key, depth);
            trie.xfast_nodes[parent].children[branch] = node;
            yfast_xfast_prefix_insert(trie, depth, prefix, node);
        }
        path[depth] = node;
        parent = node;
        depth += 1;
    }
    let leaf = path[trie.bits];
    trie.xfast_nodes[leaf].key = key;
    trie.xfast_nodes[leaf].min_leaf = leaf;
    trie.xfast_nodes[leaf].max_leaf = leaf;
    trie.xfast_nodes[leaf].previous = predecessor;
    trie.xfast_nodes[leaf].next = successor;
    if predecessor >= 0 { trie.xfast_nodes[predecessor].next = leaf; }
    else { trie.xfast_nodes[trie.root].min_leaf = leaf; }
    if successor >= 0 { trie.xfast_nodes[successor].previous = leaf; }
    else { trie.xfast_nodes[trie.root].max_leaf = leaf; }
    depth = trie.bits - 1;
    while depth >= 0 { yfast_xfast_recalculate(trie, path[depth]); depth -= 1; }
    trie.xfast_count += 1;
    return true;
}

fn yfast_xfast_delete(trie: YFastTrie&, key: u64) -> bool {
    if trie.root < 0 || key > trie.mask { return false; }
    let leaf = yfast_xfast_prefix_find(trie, trie.bits, key);
    if leaf < 0 { return false; }
    let previous = trie.xfast_nodes[leaf].previous;
    let next = trie.xfast_nodes[leaf].next;
    if previous >= 0 { trie.xfast_nodes[previous].next = next; }
    else { trie.xfast_nodes[trie.root].min_leaf = next; }
    if next >= 0 { trie.xfast_nodes[next].previous = previous; }
    else { trie.xfast_nodes[trie.root].max_leaf = previous; }

    var path: i64[65] = [-1; 65];
    path[trie.bits] = leaf;
    var depth = trie.bits;
    while depth > 0 { path[depth - 1] = trie.xfast_nodes[path[depth]].parent; depth -= 1; }
    trie.xfast_count -= 1;
    assert(yfast_xfast_prefix_delete(trie, trie.bits, key));
    let leaf_parent = path[trie.bits - 1];
    trie.xfast_nodes[leaf_parent].children[yfast_xfast_branch(trie, key, trie.bits)] = -1;
    yfast_xfast_release_node(trie, leaf);

    depth = trie.bits - 1;
    while depth > 0 {
        let node = path[depth];
        if trie.xfast_nodes[node].children[0] < 0 && trie.xfast_nodes[node].children[1] < 0 {
            let parent = path[depth - 1];
            assert(yfast_xfast_prefix_delete(trie, depth, trie.xfast_nodes[node].prefix));
            trie.xfast_nodes[parent].children[yfast_xfast_branch(trie, key, depth)] = -1;
            yfast_xfast_release_node(trie, node);
        } else { yfast_xfast_recalculate(trie, node); }
        depth -= 1;
    }
    yfast_xfast_recalculate(trie, trie.root);
    return true;
}

fn yfast_xfast_min(trie: YFastTrie&, value_out: u64&) -> bool {
    if trie.root < 0 || trie.xfast_count == 0 { return false; }
    value_out = trie.xfast_nodes[trie.xfast_nodes[trie.root].min_leaf].key;
    return true;
}

fn yfast_xfast_max(trie: YFastTrie&, value_out: u64&) -> bool {
    if trie.root < 0 || trie.xfast_count == 0 { return false; }
    value_out = trie.xfast_nodes[trie.xfast_nodes[trie.root].max_leaf].key;
    return true;
}

fn yfast_xfast_set_payload(trie: YFastTrie&, key: u64, payload: i64) -> bool {
    if key > trie.mask { return false; }
    let leaf = yfast_xfast_prefix_find(trie, trie.bits, key);
    if leaf < 0 { return false; }
    trie.xfast_nodes[leaf].payload = payload;
    return true;
}

fn yfast_xfast_get_payload(trie: YFastTrie&, key: u64, payload_out: i64&) -> bool {
    if key > trie.mask { return false; }
    let leaf = yfast_xfast_prefix_find(trie, trie.bits, key);
    if leaf < 0 { return false; }
    payload_out = trie.xfast_nodes[leaf].payload;
    return true;
}

fn yfast_xfast_predecessor(trie: YFastTrie&, key: u64, value_out: u64&) -> bool {
    if trie.root < 0 || trie.xfast_count == 0 { return false; }
    if key > trie.mask {
        value_out = trie.xfast_nodes[trie.xfast_nodes[trie.root].max_leaf].key;
        return true;
    }
    var leaf: i64 = -1;
    if !yfast_xfast_lower_bound(trie, key, leaf) { leaf = trie.xfast_nodes[trie.root].max_leaf; }
    else { leaf = trie.xfast_nodes[leaf].previous; }
    if leaf < 0 { return false; }
    value_out = trie.xfast_nodes[leaf].key;
    return true;
}

fn yfast_xfast_successor(trie: YFastTrie&, key: u64, value_out: u64&) -> bool {
    if trie.root < 0 || trie.xfast_count == 0 || key > trie.mask { return false; }
    var leaf: i64 = -1;
    if !yfast_xfast_lower_bound(trie, key, leaf) { return false; }
    if trie.xfast_nodes[leaf].key == key { leaf = trie.xfast_nodes[leaf].next; }
    if leaf < 0 { return false; }
    value_out = trie.xfast_nodes[leaf].key;
    return true;
}

recursive fn yfast_xfast_verify_node(trie: YFastTrie&, node: i64, depth: i64, prefix: u64, leaf_count: u64&) -> bool {
    if trie.xfast_nodes[node].depth != depth || trie.xfast_nodes[node].prefix != prefix || yfast_xfast_prefix_find(trie, depth, prefix) != node { return false; }
    if depth == trie.bits {
        if trie.xfast_nodes[node].children[0] >= 0 || trie.xfast_nodes[node].children[1] >= 0 || trie.xfast_nodes[node].key != prefix || trie.xfast_nodes[node].min_leaf != node || trie.xfast_nodes[node].max_leaf != node { return false; }
        leaf_count += 1;
        return true;
    }
    var minimum: i64 = -1;
    var maximum: i64 = -1;
    for branch in 2 {
        let child = trie.xfast_nodes[node].children[branch];
        if child < 0 { continue; }
        if trie.xfast_nodes[child].parent != node || !yfast_xfast_verify_node(trie, child, depth + 1, (prefix << 1) | (branch as! u64), leaf_count) { return false; }
        let child_min = trie.xfast_nodes[child].min_leaf;
        let child_max = trie.xfast_nodes[child].max_leaf;
        if minimum < 0 || trie.xfast_nodes[child_min].key < trie.xfast_nodes[minimum].key { minimum = child_min; }
        if maximum < 0 || trie.xfast_nodes[child_max].key > trie.xfast_nodes[maximum].key { maximum = child_max; }
    }
    if trie.xfast_nodes[node].min_leaf != minimum || trie.xfast_nodes[node].max_leaf != maximum { return false; }
    if node != trie.root && minimum < 0 { return false; }
    return true;
}

fn yfast_xfast_verify(trie: YFastTrie&) -> bool {
    if trie.root < 0 || trie.prefix_slots.len == 0 { return false; }
    var leaves: u64 = 0;
    if !yfast_xfast_verify_node(trie, trie.root, 0, 0, leaves) || leaves != trie.xfast_count || trie.prefix_count as! u64 != trie.xfast_nodes.len as! u64 - trie.free_xfast_nodes.len as! u64 { return false; }
    var previous: i64 = -1;
    var leaf = trie.xfast_nodes[trie.root].min_leaf;
    var threaded: u64 = 0;
    while leaf >= 0 {
        if trie.xfast_nodes[leaf].previous != previous || (previous >= 0 && trie.xfast_nodes[previous].key >= trie.xfast_nodes[leaf].key) { return false; }
        previous = leaf;
        leaf = trie.xfast_nodes[leaf].next;
        threaded += 1;
    }
    if threaded != trie.xfast_count || previous != trie.xfast_nodes[trie.root].max_leaf { return false; }
    for index in trie.prefix_slots.len {
        if trie.prefix_slots[index].state == 1 && yfast_xfast_prefix_find(trie, trie.prefix_slots[index].depth, trie.prefix_slots[index].prefix) != trie.prefix_slots[index].node { return false; }
    }
    return true;
}


const YFAST_MAX_BITS: i64 = 64;

fn yfast_init(trie: YFastTrie&, bits: i64, seed: u64) -> bool {
    if bits < 1 || bits > YFAST_MAX_BITS { return false; }
    trie.bits = bits;
    trie.mask = 18446744073709551615;
    if bits < 64 { trie.mask = ((1 as! u64) << bits) - 1; }
    trie.count = 0;
    trie.bucket_width = bits;
    trie.random_state = seed;
    if trie.random_state == 0 { trie.random_state = 11400714819323198485; }
    trie.treap_nodes = [];
    trie.free_treap_nodes = [];
    if !yfast_xfast_init(trie, bits) || !yfast_xfast_insert(trie, 0) { return false; }
    assert(yfast_xfast_set_payload(trie, 0, -1));
    return true;
}

fn yfast_len(trie: YFastTrie&) -> u64 { return trie.count; }

fn yfast_next_random(trie: YFastTrie&) -> u64 {
    trie.random_state += 11400714819323198485;
    var value = trie.random_state;
    value = (value ^ (value >> 30)) * 13787848793156543929;
    value = (value ^ (value >> 27)) * 10723151780598845931;
    return value ^ (value >> 31);
}

fn yfast_bucket_for(trie: YFastTrie&, key: u64, representative_out: u64&, root_out: i64&) -> bool {
    if key > trie.mask || trie.count == 0 { return false; }
    if yfast_xfast_contains(trie, key) { representative_out = key; }
    else if !yfast_xfast_predecessor(trie, key, representative_out) { return false; }
    return yfast_xfast_get_payload(trie, representative_out, root_out);
}

fn yfast_contains(trie: YFastTrie&, key: u64) -> bool {
    if key > trie.mask || trie.count == 0 { return false; }
    var representative: u64 = 0;
    var root: i64 = -1;
    if !yfast_bucket_for(trie, key, representative, root) { return false; }
    return yfast_treap_contains(trie, root, key);
}

fn yfast_insert(trie: YFastTrie&, key: u64) -> bool {
    if trie.bits == 0 || key > trie.mask { return false; }
    var representative: u64 = 0;
    var root: i64 = -1;
    if trie.count > 0 {
        if !yfast_bucket_for(trie, key, representative, root) { return false; }
        if yfast_treap_contains(trie, root, key) { return false; }
    } else {
        representative = 0;
        assert(yfast_xfast_get_payload(trie, 0, root));
    }

    if key > 0 && yfast_next_random(trie) % (trie.bucket_width as! u64) == 0 {
        let left_count = yfast_treap_rank(trie, root, key);
        var left: i64 = -1;
        var right: i64 = -1;
        yfast_split_rank(trie, root, left_count, left, right);
        right = yfast_insert_treap(trie, right, yfast_allocate_node(trie, key));
        assert(yfast_xfast_insert(trie, key));
        assert(yfast_xfast_set_payload(trie, representative, left));
        assert(yfast_xfast_set_payload(trie, key, right));
    } else {
        root = yfast_insert_treap(trie, root, yfast_allocate_node(trie, key));
        assert(yfast_xfast_set_payload(trie, representative, root));
    }
    trie.count += 1;
    return true;
}

fn yfast_delete(trie: YFastTrie&, key: u64) -> bool {
    if trie.bits == 0 || key > trie.mask || trie.count == 0 { return false; }
    var representative: u64 = 0;
    var root: i64 = -1;
    if !yfast_bucket_for(trie, key, representative, root) || !yfast_treap_contains(trie, root, key) { return false; }
    var removed: i64 = -1;
    root = yfast_delete_treap(trie, root, key, removed);
    assert(removed >= 0);
    yfast_release_node(trie, removed);
    trie.count -= 1;
    if key > 0 && key == representative {
        var previous: u64 = 0;
        assert(yfast_xfast_predecessor(trie, key, previous));
        var previous_root: i64 = -1;
        assert(yfast_xfast_get_payload(trie, previous, previous_root));
        root = yfast_merge_treaps(trie, previous_root, root);
        assert(yfast_xfast_set_payload(trie, previous, root));
        assert(yfast_xfast_delete(trie, key));
    } else {
        assert(yfast_xfast_set_payload(trie, representative, root));
    }
    return true;
}

fn yfast_min(trie: YFastTrie&, value_out: u64&) -> bool {
    if trie.count == 0 { return false; }
    var representative: u64 = 0;
    if !yfast_xfast_min(trie, representative) { return false; }
    var root: i64 = -1;
    if !yfast_xfast_get_payload(trie, representative, root) { return false; }
    if root < 0 {
        if !yfast_xfast_successor(trie, representative, representative) { return false; }
        if !yfast_xfast_get_payload(trie, representative, root) || root < 0 { return false; }
    }
    value_out = yfast_treap_min(trie, root);
    return true;
}

fn yfast_max(trie: YFastTrie&, value_out: u64&) -> bool {
    if trie.count == 0 { return false; }
    var representative: u64 = 0;
    var root: i64 = -1;
    if !yfast_xfast_max(trie, representative) || !yfast_xfast_get_payload(trie, representative, root) || root < 0 { return false; }
    value_out = yfast_treap_max(trie, root);
    return true;
}

fn yfast_predecessor(trie: YFastTrie&, key: u64, value_out: u64&) -> bool {
    if trie.count == 0 { return false; }
    if key > trie.mask { return yfast_max(trie, value_out); }
    var representative: u64 = 0;
    var root: i64 = -1;
    if !yfast_bucket_for(trie, key, representative, root) { return false; }
    if yfast_treap_predecessor(trie, root, key, value_out) { return true; }
    var previous: u64 = 0;
    if !yfast_xfast_predecessor(trie, representative, previous) { return false; }
    if !yfast_xfast_get_payload(trie, previous, root) || root < 0 { return false; }
    value_out = yfast_treap_max(trie, root);
    return true;
}

fn yfast_successor(trie: YFastTrie&, key: u64, value_out: u64&) -> bool {
    if trie.count == 0 || key > trie.mask { return false; }
    var representative: u64 = 0;
    var root: i64 = -1;
    if !yfast_bucket_for(trie, key, representative, root) { return false; }
    if yfast_treap_successor(trie, root, key, value_out) { return true; }
    if !yfast_xfast_successor(trie, representative, representative) { return false; }
    if !yfast_xfast_get_payload(trie, representative, root) || root < 0 { return false; }
    value_out = yfast_treap_min(trie, root);
    return true;
}

fn yfast_allocate_node(trie: YFastTrie&, key: u64) -> i64 {
    let node = YFastTreapNode { key: key, priority: yfast_next_random(trie), left: -1, right: -1, size: 1 };
    if trie.free_treap_nodes.len > 0 {
        let index = trie.free_treap_nodes.pop();
        trie.treap_nodes[index] = node;
        return index;
    }
    trie.treap_nodes.push(node);
    return trie.treap_nodes.len - 1;
}

fn yfast_release_node(trie: YFastTrie&, node: i64) {
    trie.treap_nodes[node] = YFastTreapNode { key: 0, priority: 0, left: -1, right: -1, size: 0 };
    trie.free_treap_nodes.push(node);
}

fn yfast_priority_less(trie: YFastTrie&, left: i64, right: i64) -> bool {
    if trie.treap_nodes[left].priority != trie.treap_nodes[right].priority { return trie.treap_nodes[left].priority < trie.treap_nodes[right].priority; }
    return trie.treap_nodes[left].key < trie.treap_nodes[right].key;
}

fn yfast_node_size(trie: YFastTrie&, node: i64) -> i64 {
    if node < 0 { return 0; }
    return trie.treap_nodes[node].size;
}

fn yfast_update_size(trie: YFastTrie&, node: i64) {
    trie.treap_nodes[node].size = 1 + yfast_node_size(trie, trie.treap_nodes[node].left) + yfast_node_size(trie, trie.treap_nodes[node].right);
}

fn yfast_rotate_right(trie: YFastTrie&, root: i64) -> i64 {
    let left = trie.treap_nodes[root].left;
    trie.treap_nodes[root].left = trie.treap_nodes[left].right;
    trie.treap_nodes[left].right = root;
    yfast_update_size(trie, root);
    yfast_update_size(trie, left);
    return left;
}

fn yfast_rotate_left(trie: YFastTrie&, root: i64) -> i64 {
    let right = trie.treap_nodes[root].right;
    trie.treap_nodes[root].right = trie.treap_nodes[right].left;
    trie.treap_nodes[right].left = root;
    yfast_update_size(trie, root);
    yfast_update_size(trie, right);
    return right;
}

recursive fn yfast_insert_treap(trie: YFastTrie&, root: i64, inserted: i64) -> i64 {
    if root < 0 { return inserted; }
    var current = root;
    if trie.treap_nodes[inserted].key < trie.treap_nodes[current].key {
        trie.treap_nodes[current].left = yfast_insert_treap(trie, trie.treap_nodes[current].left, inserted);
        if yfast_priority_less(trie, trie.treap_nodes[current].left, current) { current = yfast_rotate_right(trie, current); }
    } else {
        trie.treap_nodes[current].right = yfast_insert_treap(trie, trie.treap_nodes[current].right, inserted);
        if yfast_priority_less(trie, trie.treap_nodes[current].right, current) { current = yfast_rotate_left(trie, current); }
    }
    yfast_update_size(trie, current);
    return current;
}

recursive fn yfast_merge_treaps(trie: YFastTrie&, left: i64, right: i64) -> i64 {
    if left < 0 { return right; }
    if right < 0 { return left; }
    if yfast_priority_less(trie, left, right) {
        trie.treap_nodes[left].right = yfast_merge_treaps(trie, trie.treap_nodes[left].right, right);
        yfast_update_size(trie, left);
        return left;
    }
    trie.treap_nodes[right].left = yfast_merge_treaps(trie, left, trie.treap_nodes[right].left);
    yfast_update_size(trie, right);
    return right;
}

recursive fn yfast_delete_treap(trie: YFastTrie&, root: i64, key: u64, removed_out: i64&) -> i64 {
    if root < 0 { removed_out = -1; return -1; }
    if key < trie.treap_nodes[root].key {
        trie.treap_nodes[root].left = yfast_delete_treap(trie, trie.treap_nodes[root].left, key, removed_out);
        yfast_update_size(trie, root);
        return root;
    }
    if key > trie.treap_nodes[root].key {
        trie.treap_nodes[root].right = yfast_delete_treap(trie, trie.treap_nodes[root].right, key, removed_out);
        yfast_update_size(trie, root);
        return root;
    }
    removed_out = root;
    return yfast_merge_treaps(trie, trie.treap_nodes[root].left, trie.treap_nodes[root].right);
}

fn yfast_treap_contains(trie: YFastTrie&, root: i64, key: u64) -> bool {
    var cursor = root;
    while cursor >= 0 {
        if key < trie.treap_nodes[cursor].key { cursor = trie.treap_nodes[cursor].left; }
        else if key > trie.treap_nodes[cursor].key { cursor = trie.treap_nodes[cursor].right; }
        else { return true; }
    }
    return false;
}

fn yfast_treap_rank(trie: YFastTrie&, root: i64, key: u64) -> i64 {
    var rank: i64 = 0;
    var cursor = root;
    while cursor >= 0 {
        if key <= trie.treap_nodes[cursor].key { cursor = trie.treap_nodes[cursor].left; }
        else { rank += 1 + yfast_node_size(trie, trie.treap_nodes[cursor].left); cursor = trie.treap_nodes[cursor].right; }
    }
    return rank;
}

recursive fn yfast_split_rank(trie: YFastTrie&, root: i64, left_count: i64, left_out: i64&, right_out: i64&) {
    if root < 0 { left_out = -1; right_out = -1; return; }
    let left_size = yfast_node_size(trie, trie.treap_nodes[root].left);
    if left_count <= left_size {
        var left: i64 = -1;
        var middle: i64 = -1;
        yfast_split_rank(trie, trie.treap_nodes[root].left, left_count, left, middle);
        trie.treap_nodes[root].left = middle;
        yfast_update_size(trie, root);
        left_out = left;
        right_out = root;
        return;
    }
    var middle: i64 = -1;
    var right: i64 = -1;
    yfast_split_rank(trie, trie.treap_nodes[root].right, left_count - left_size - 1, middle, right);
    trie.treap_nodes[root].right = middle;
    yfast_update_size(trie, root);
    left_out = root;
    right_out = right;
}

fn yfast_treap_predecessor(trie: YFastTrie&, root: i64, key: u64, value_out: u64&) -> bool {
    var found = false;
    var cursor = root;
    while cursor >= 0 {
        if trie.treap_nodes[cursor].key < key { value_out = trie.treap_nodes[cursor].key; found = true; cursor = trie.treap_nodes[cursor].right; }
        else { cursor = trie.treap_nodes[cursor].left; }
    }
    return found;
}

fn yfast_treap_successor(trie: YFastTrie&, root: i64, key: u64, value_out: u64&) -> bool {
    var found = false;
    var cursor = root;
    while cursor >= 0 {
        if trie.treap_nodes[cursor].key > key { value_out = trie.treap_nodes[cursor].key; found = true; cursor = trie.treap_nodes[cursor].left; }
        else { cursor = trie.treap_nodes[cursor].right; }
    }
    return found;
}

fn yfast_treap_min(trie: YFastTrie&, root: i64) -> u64 {
    var cursor = root;
    while trie.treap_nodes[cursor].left >= 0 { cursor = trie.treap_nodes[cursor].left; }
    return trie.treap_nodes[cursor].key;
}

fn yfast_treap_max(trie: YFastTrie&, root: i64) -> u64 {
    var cursor = root;
    while trie.treap_nodes[cursor].right >= 0 { cursor = trie.treap_nodes[cursor].right; }
    return trie.treap_nodes[cursor].key;
}

recursive fn yfast_verify_treap(trie: YFastTrie&, root: i64, lower: u64, has_lower: bool, upper: u64, has_upper: bool, min_out: u64&, max_out: u64&, size_out: i64&) -> bool {
    if root < 0 { size_out = 0; return true; }
    let node = trie.treap_nodes[root];
    if (has_lower && node.key <= lower) || (has_upper && node.key >= upper) { return false; }
    if (node.left >= 0 && yfast_priority_less(trie, node.left, root) || node.right >= 0 && yfast_priority_less(trie, node.right, root)) { return false; }
    var left_min: u64 = 0;
    var left_max: u64 = 0;
    var left_size: i64 = 0;
    var right_min: u64 = 0;
    var right_max: u64 = 0;
    var right_size: i64 = 0;
    if !yfast_verify_treap(trie, node.left, lower, has_lower, node.key, true, left_min, left_max, left_size) { return false; }
    if !yfast_verify_treap(trie, node.right, node.key, true, upper, has_upper, right_min, right_max, right_size) { return false; }
    size_out = 1 + left_size + right_size;
    if node.size != size_out { return false; }
    min_out = node.key;
    max_out = node.key;
    if node.left >= 0 { min_out = left_min; }
    if node.right >= 0 { max_out = right_max; }
    return true;
}

fn yfast_verify(trie: YFastTrie&) -> bool {
    if trie.bits < 1 || !yfast_xfast_verify(trie) { return false; }
    var representative: u64 = 0;
    if !yfast_xfast_min(trie, representative) || representative != 0 { return false; }
    var total: u64 = 0;
    while true {
        var root: i64 = -1;
        if !yfast_xfast_get_payload(trie, representative, root) { return false; }
        if root < 0 {
            if representative != 0 { return false; }
        } else {
            var minimum: u64 = 0;
            var maximum: u64 = 0;
            var size: i64 = 0;
            if !yfast_verify_treap(trie, root, 0, false, 0, false, minimum, maximum, size) { return false; }
            if representative > 0 && minimum != representative { return false; }
            var next: u64 = 0;
            if yfast_xfast_successor(trie, representative, next) && maximum >= next { return false; }
            total += size as! u64;
        }
        var next: u64 = 0;
        if !yfast_xfast_successor(trie, representative, next) { break; }
        representative = next;
    }
    return total == trie.count;
}

fn yfast_next_random_test(state: u64&) -> u64 {
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return state;
}

fn yfast_check_edges(width: i64) {
    var trie = YFastTrie {};
    assert(yfast_init(trie, width, 90817));
    let maximum = trie.mask;
    let values: u64[4] = [maximum, 0, maximum / 2, 1];
    for index in values.len {
        let key = values[index];
        let existed = yfast_contains(trie, key);
        assert(yfast_insert(trie, key) == !existed);
        assert(!yfast_insert(trie, key));
        assert(yfast_verify(trie));
    }
    var result: u64 = 0;
    assert(yfast_min(trie, result) && result == 0);
    assert(yfast_max(trie, result) && result == maximum);
    assert(yfast_predecessor(trie, maximum, result));
    assert(!yfast_successor(trie, maximum, result));
    assert(yfast_verify(trie));
    for index in values.len { if yfast_contains(trie, values[index]) { assert(yfast_delete(trie, values[index])); assert(yfast_verify(trie)); } }
    assert(yfast_len(trie) == 0);
    assert(yfast_insert(trie, maximum) && yfast_insert(trie, 0));
    assert(yfast_verify(trie));
}

fn main() {
    var invalid_low = YFastTrie {};
    var invalid_high = YFastTrie {};
    assert(!yfast_init(invalid_low, 0, 1));
    assert(!yfast_init(invalid_high, YFAST_MAX_BITS + 1, 1));
    yfast_check_edges(1);
    yfast_check_edges(6);
    yfast_check_edges(12);
    yfast_check_edges(20);
    yfast_check_edges(64);

    var trie = YFastTrie {};
    assert(yfast_init(trie, 12, 778833));
    var present: bool[4096] = [false; 4096];
    var expected_count: i64 = 0;
    var state: u64 = 88172645463325252;
    for step in 5000 {
        let random = yfast_next_random_test(state);
        let key = random & 4095;
        let index = key as! i64;
        if random % 3 != 0 {
            let expected_insert = !present[index];
            assert(yfast_insert(trie, key) == expected_insert);
            if expected_insert { present[index] = true; expected_count += 1; }
        } else {
            let expected_delete = present[index];
            assert(yfast_delete(trie, key) == expected_delete);
            if expected_delete { present[index] = false; expected_count -= 1; }
        }
        if step % 83 == 0 || step == 4999 {
            assert(yfast_len(trie) == expected_count as! u64);
            assert(yfast_verify(trie));
            var expected_min: i64 = -1;
            var expected_max: i64 = -1;
            for candidate in 4096 {
                if present[candidate] {
                    if expected_min < 0 { expected_min = candidate; }
                    expected_max = candidate;
                }
            }
            var result: u64 = 0;
            assert(yfast_min(trie, result) == (expected_min >= 0));
            if expected_min >= 0 { assert(result == expected_min as! u64); }
            assert(yfast_max(trie, result) == (expected_max >= 0));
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
                assert(yfast_contains(trie, query as! u64) == present[query]);
                assert(yfast_predecessor(trie, query as! u64, result) == (expected_pred >= 0));
                if expected_pred >= 0 { assert(result == expected_pred as! u64); }
                assert(yfast_successor(trie, query as! u64, result) == (expected_succ >= 0));
                if expected_succ >= 0 { assert(result == expected_succ as! u64); }
            }
        }
    }
    print("Goose Y-fast trie: ok");
}
