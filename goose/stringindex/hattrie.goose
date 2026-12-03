import std;

const HAT_BUCKET_SLOTS: i64 = 64;
const HAT_MAX_BUCKET_LIMIT: i64 = 32;
const HAT_FNV_OFFSET: u64 = 14695981039346656037;
const HAT_FNV_PRIME: u64 = 1099511628211;

struct HATNode { first_edge: i64 = -1, bucket_index: i64 = -1, value_slot: i64 = -1 }
struct HATEdge { byte: u8, child: i64, next: i64 }
struct HATBucket { count: i64 = 0, slots: i64[64] = [0; 64] }
struct HATEntry { key_start: i64 = -1, key_length: i64 = 0, value_slot: i64 = -1, hash: u64 = 0, active: bool = false }
struct HATFreeRange { start: i64, length: i64 }
struct HATFind { entry: i64 = -1, slot: i64 = -1, found: bool = false }
root struct HATTrie<V> {
    length: i64 = 0,
    bucket_limit: i64 = 0,
    root: i64 = -1,
    nodes: HATNode[>..] = [],
    edges: HATEdge[>..] = [],
    buckets: HATBucket[>..] = [],
    entries: HATEntry[>..] = [],
    key_bytes: u8[>..] = [],
    values: V[>..] = [],
    free_key_ranges: HATFreeRange[>..] = [],
    free_nodes: i64[>..<] = [],
    free_edges: i64[>..<] = [],
    free_buckets: i64[>..<] = [],
    free_entries: i64[>..<] = [],
    free_values: i64[>..<] = [],
}

fn hat_init<V>(tree: HATTrie<V>&, bucket_limit: i64) -> bool {
    if bucket_limit < 1 || bucket_limit > HAT_MAX_BUCKET_LIMIT { return false; }
    tree.length = 0;
    tree.bucket_limit = bucket_limit;
    tree.root = -1;
    tree.nodes = [];
    tree.edges = [];
    tree.buckets = [];
    tree.entries = [];
    tree.key_bytes = [];
    tree.values = [];
    tree.free_key_ranges = [];
    tree.free_nodes = [];
    tree.free_edges = [];
    tree.free_buckets = [];
    tree.free_entries = [];
    tree.free_values = [];
    tree.root = hat_alloc_node(tree);
    tree.nodes[tree.root].bucket_index = hat_alloc_bucket(tree);
    return true;
}

fn hat_alloc_node<V>(tree: HATTrie<V>&) -> i64 {
    if tree.free_nodes.len > 0 {
        let index = tree.free_nodes.pop();
        tree.nodes[index] = HATNode {};
        return index;
    }
    tree.nodes.push(HATNode {});
    return tree.nodes.len - 1;
}

fn hat_alloc_edge<V>(tree: HATTrie<V>&, byte: u8, child: i64, next: i64) -> i64 {
    let edge = HATEdge { byte: byte, child: child, next: next };
    if tree.free_edges.len > 0 {
        let index = tree.free_edges.pop();
        tree.edges[index] = edge;
        return index;
    }
    tree.edges.push(edge);
    return tree.edges.len - 1;
}

fn hat_alloc_bucket<V>(tree: HATTrie<V>&) -> i64 {
    if tree.free_buckets.len > 0 {
        let index = tree.free_buckets.pop();
        tree.buckets[index] = HATBucket {};
        return index;
    }
    tree.buckets.push(HATBucket {});
    return tree.buckets.len - 1;
}

fn hat_free_bucket<V>(tree: HATTrie<V>&, index: i64) {
    tree.buckets[index] = HATBucket {};
    tree.free_buckets.push(index);
}

fn hat_alloc_key_bytes<V>(tree: HATTrie<V>&, key: u8[:]) -> i64 {
    if key.len == 0 { return tree.key_bytes.len; }
    for i in tree.free_key_ranges.len {
        if tree.free_key_ranges[i].length < key.len { continue; }
        let start = tree.free_key_ranges[i].start;
        if tree.free_key_ranges[i].length == key.len {
            let last = tree.free_key_ranges.pop();
            if i < tree.free_key_ranges.len { tree.free_key_ranges[i] = last; }
        } else {
            tree.free_key_ranges[i].start += key.len;
            tree.free_key_ranges[i].length -= key.len;
        }
        for j in key.len { tree.key_bytes[start + j] = key[j]; }
        return start;
    }
    let start = tree.key_bytes.len;
    tree.key_bytes.append(key);
    return start;
}

fn hat_release_key_bytes<V>(tree: HATTrie<V>&, start: i64, length: i64) {
    if length > 0 { tree.free_key_ranges.push(HATFreeRange { start: start, length: length }); }
}

fn hat_alloc_value<V>(tree: HATTrie<V>&, value: V) -> i64 {
    if tree.free_values.len > 0 {
        let index = tree.free_values.pop();
        tree.values[index] .= value;
        return index;
    }
    tree.values.push(value);
    return tree.values.len - 1;
}

fn hat_free_value<V>(tree: HATTrie<V>&, index: i64) {
    tree.values[index] .= default<V>();
    tree.free_values.push(index);
}

fn hat_alloc_entry<V>(tree: HATTrie<V>&) -> i64 {
    if tree.free_entries.len > 0 {
        let index = tree.free_entries.pop();
        tree.entries[index] = HATEntry {};
        return index;
    }
    tree.entries.push(HATEntry {});
    return tree.entries.len - 1;
}

fn hat_free_entry<V>(tree: HATTrie<V>&, index: i64) {
    tree.entries[index] = HATEntry {};
    tree.free_entries.push(index);
}

fn hat_hash(key: u8[:]) -> u64 {
    var hash = HAT_FNV_OFFSET;
    for byte in key {
        hash = (hash ^ byte) * HAT_FNV_PRIME;
    }
    return hash;
}

fn hat_key_matches<V>(tree: HATTrie<V>&, entry: i64, key: u8[:]) -> bool {
    if !tree.entries[entry].active || tree.entries[entry].key_length != key.len { return false; }
    for i in key.len {
        if tree.key_bytes[tree.entries[entry].key_start + i] != key[i] { return false; }
    }
    return true;
}

fn hat_bucket_find<V>(tree: HATTrie<V>&, bucket: i64, key: u8[:]) -> HATFind {
    let hash = hat_hash(key);
    var position = (hash & 63) as! i64;
    var first_deleted = -1;
    for _ in HAT_BUCKET_SLOTS {
        let slot = tree.buckets[bucket].slots[position];
        if slot == 0 {
            if first_deleted >= 0 { return HATFind { entry: -1, slot: first_deleted, found: false }; }
            return HATFind { entry: -1, slot: position, found: false };
        }
        if slot < 0 {
            if first_deleted < 0 { first_deleted = position; }
        } else {
            let entry = slot - 1;
            if tree.entries[entry].active && tree.entries[entry].hash == hash && hat_key_matches(tree, entry, key) {
                return HATFind { entry: entry, slot: position, found: true };
            }
        }
        position = (position + 1) & 63;
    }
    return HATFind { entry: -1, slot: first_deleted, found: false };
}

fn hat_bucket_insert_entry<V>(tree: HATTrie<V>&, bucket: i64, entry: i64) {
    let start = tree.entries[entry].key_start;
    let length = tree.entries[entry].key_length;
    let key = tree.key_bytes[start..start + length];
    let found = hat_bucket_find(tree, bucket, key);
    assert(!found.found && found.slot >= 0);
    tree.buckets[bucket].slots[found.slot] = entry + 1;
    tree.buckets[bucket].count += 1;
}

fn hat_bucket_insert<V>(tree: HATTrie<V>&, bucket: i64, key: u8[:], value: V, slot: i64) {
    let start = hat_alloc_key_bytes(tree, key);
    let value_slot = hat_alloc_value(tree, value);
    let entry = hat_alloc_entry(tree);
    tree.entries[entry] = HATEntry { key_start: start, key_length: key.len, value_slot: value_slot, hash: hat_hash(key), active: true };
    tree.buckets[bucket].slots[slot] = entry + 1;
    tree.buckets[bucket].count += 1;
}

fn hat_find_edge<V>(tree: HATTrie<V>&, node: i64, byte: u8) -> i64 {
    var edge = tree.nodes[node].first_edge;
    while edge >= 0 && tree.edges[edge].byte != byte { edge = tree.edges[edge].next; }
    return edge;
}

fn hat_add_child<V>(tree: HATTrie<V>&, node: i64, byte: u8) -> i64 {
    let child = hat_alloc_node(tree);
    tree.nodes[child].bucket_index = hat_alloc_bucket(tree);
    let edge = hat_alloc_edge(tree, byte, child, tree.nodes[node].first_edge);
    tree.nodes[node].first_edge = edge;
    return child;
}

fn hat_set<V>(tree: HATTrie<V>&, key: u8[:], value: V) -> bool {
    if tree.root < 0 && !hat_init(tree, 16) { return false; }
    var node = tree.root;
    var position = 0;
    loop {
        let bucket = tree.nodes[node].bucket_index;
        if bucket >= 0 {
            let suffix = key[position..];
            let found = hat_bucket_find(tree, bucket, suffix);
            if found.found {
                tree.values[tree.entries[found.entry].value_slot] .= value;
                return true;
            }
            if tree.buckets[bucket].count < tree.bucket_limit {
                hat_bucket_insert(tree, bucket, suffix, value, found.slot);
                tree.length += 1;
                return false;
            }
            hat_burst(tree, node);
            continue;
        }
        if position == key.len {
            if tree.nodes[node].value_slot >= 0 {
                tree.values[tree.nodes[node].value_slot] .= value;
                return true;
            }
            tree.nodes[node].value_slot = hat_alloc_value(tree, value);
            tree.length += 1;
            return false;
        }
        let byte = key[position];
        var edge = hat_find_edge(tree, node, byte);
        if edge < 0 {
            let child = hat_add_child(tree, node, byte);
            edge = tree.nodes[node].first_edge;
            node = child;
        } else { node = tree.edges[edge].child; }
        position += 1;
    }
}

fn hat_burst<V>(tree: HATTrie<V>&, node: i64) {
    let bucket = tree.nodes[node].bucket_index;
    var old_entries: i64[>..] = [];
    for position in HAT_BUCKET_SLOTS {
        let encoded = tree.buckets[bucket].slots[position];
        if encoded > 0 { old_entries.push(encoded - 1); }
    }
    tree.nodes[node].bucket_index = -1;
    hat_free_bucket(tree, bucket);
    for entry in old_entries {
        let key_start = tree.entries[entry].key_start;
        let key_length = tree.entries[entry].key_length;
            let value_slot = tree.entries[entry].value_slot;
        if key_length == 0 {
            tree.nodes[node].value_slot = value_slot;
                hat_free_entry(tree, entry);
        } else {
            let byte = tree.key_bytes[key_start];
            var edge = hat_find_edge(tree, node, byte);
            var child = -1;
            if edge < 0 { child = hat_add_child(tree, node, byte); }
            else { child = tree.edges[edge].child; }
                tree.entries[entry].key_start += 1;
                tree.entries[entry].key_length -= 1;
                tree.entries[entry].hash = hat_hash(tree.key_bytes[key_start + 1..key_start + key_length]);
            let child_bucket = tree.nodes[child].bucket_index;
            assert(child_bucket >= 0);
                hat_bucket_insert_entry(tree, child_bucket, entry);
                hat_release_key_bytes(tree, key_start, 1);
        }
    }
}

fn hat_get<V>(tree: HATTrie<V>&, key: u8[:]) -> V? {
    if tree.root < 0 { return null; }
    var node = tree.root;
    var position = 0;
    while true {
        let bucket = tree.nodes[node].bucket_index;
        if bucket >= 0 {
            let found = hat_bucket_find(tree, bucket, key[position..]);
            if !found.found { return null; }
            return tree.values[tree.entries[found.entry].value_slot];
        }
        if position == key.len {
            if tree.nodes[node].value_slot < 0 { return null; }
            return tree.values[tree.nodes[node].value_slot];
        }
        let edge = hat_find_edge(tree, node, key[position]);
        if edge < 0 { return null; }
        node = tree.edges[edge].child;
        position += 1;
    }
    return null;
}

fn hat_delete_bucket<V>(tree: HATTrie<V>&, bucket: i64, key: u8[:]) -> bool {
    let found = hat_bucket_find(tree, bucket, key);
    if !found.found { return false; }
    let entry = found.entry;
    tree.buckets[bucket].slots[found.slot] = -1;
    tree.buckets[bucket].count -= 1;
    hat_release_key_bytes(tree, tree.entries[entry].key_start, tree.entries[entry].key_length);
    hat_free_value(tree, tree.entries[entry].value_slot);
    hat_free_entry(tree, entry);
    return true;
}

fn hat_node_empty<V>(tree: HATTrie<V>&, node: i64) -> bool {
    let bucket = tree.nodes[node].bucket_index;
    if bucket >= 0 { return tree.buckets[bucket].count == 0; }
    return tree.nodes[node].value_slot < 0 && tree.nodes[node].first_edge < 0;
}

fn hat_unlink_child<V>(tree: HATTrie<V>&, parent: i64, target: i64) {
    var previous = -1;
    var edge = tree.nodes[parent].first_edge;
    while edge >= 0 && edge != target { previous = edge; edge = tree.edges[edge].next; }
    assert(edge == target);
    if previous < 0 { tree.nodes[parent].first_edge = tree.edges[edge].next; }
    else { tree.edges[previous].next = tree.edges[edge].next; }
    tree.free_edges.push(edge);
}

fn hat_free_node<V>(tree: HATTrie<V>&, node: i64) {
    let bucket = tree.nodes[node].bucket_index;
    if bucket >= 0 { hat_free_bucket(tree, bucket); }
    tree.nodes[node] = HATNode {};
    tree.free_nodes.push(node);
}

fn hat_delete<V>(tree: HATTrie<V>&, key: u8[:]) -> bool {
    if tree.root < 0 { return false; }
    var path_nodes: i64[>..] = [tree.root];
    var path_edges: i64[>..] = [];
    var node = tree.root;
    var position = 0;
    while true {
        let bucket = tree.nodes[node].bucket_index;
        if bucket >= 0 {
            if !hat_delete_bucket(tree, bucket, key[position..]) { return false; }
            tree.length -= 1;
            break;
        }
        if position == key.len {
            let value_slot = tree.nodes[node].value_slot;
            if value_slot < 0 { return false; }
            tree.nodes[node].value_slot = -1;
            hat_free_value(tree, value_slot);
            tree.length -= 1;
            break;
        }
        let edge = hat_find_edge(tree, node, key[position]);
        if edge < 0 { return false; }
        path_edges.push(edge);
        node = tree.edges[edge].child;
        path_nodes.push(node);
        position += 1;
    }
    var at = path_edges.len - 1;
    while at >= 0 {
        let child = path_nodes[at + 1];
        if !hat_node_empty(tree, child) { break; }
        let parent = path_nodes[at];
        hat_unlink_child(tree, parent, path_edges[at]);
        hat_free_node(tree, child);
        at -= 1;
    }
    return true;
}

fn hat_prefix_count<V>(tree: HATTrie<V>&, prefix: u8[:]) -> i64 {
    if tree.root < 0 { return 0; }
    var node = tree.root;
    var position = 0;
    while true {
        let bucket = tree.nodes[node].bucket_index;
        if bucket >= 0 {
            var count = 0;
            for slot in HAT_BUCKET_SLOTS {
                let encoded = tree.buckets[bucket].slots[slot];
                if encoded <= 0 { continue; }
                let entry = encoded - 1;
                if tree.entries[entry].key_length < prefix.len - position { continue; }
                var matches = true;
                for i in (prefix.len - position) {
                    if tree.key_bytes[tree.entries[entry].key_start + i] != prefix[position + i] { matches = false; break; }
                }
                if matches { count += 1; }
            }
            return count;
        }
        if position == prefix.len { return hat_count_subtree(tree, node); }
        let edge = hat_find_edge(tree, node, prefix[position]);
        if edge < 0 { return 0; }
        node = tree.edges[edge].child;
        position += 1;
    }
    return 0;
}

recursive fn hat_count_subtree<V>(tree: HATTrie<V>&, node: i64) -> i64 {
    let bucket = tree.nodes[node].bucket_index;
    if bucket >= 0 { return tree.buckets[bucket].count; }
    var count = 0;
    if tree.nodes[node].value_slot >= 0 { count += 1; }
    var edge = tree.nodes[node].first_edge;
    while edge >= 0 {
        count += hat_count_subtree(tree, tree.edges[edge].child);
        edge = tree.edges[edge].next;
    }
    return count;
}

fn hat_len<V>(tree: HATTrie<V>&) -> i64 { return tree.length; }

fn main() {
    var tree = HATTrie<i64> {};
    assert(hat_init(tree, 3));
    assert(!hat_set(tree, "", 0));
    assert(!hat_set(tree, "a", 1));
    assert(!hat_set(tree, "aa", 2));
    assert(!hat_set(tree, "aaa", 3));
    assert(!hat_set(tree, "ab", 4));
    assert(!hat_set(tree, "b", 5));
    assert(!hat_set(tree, "car", 6));
    assert(!hat_set(tree, "cart", 7));
    assert(!hat_set(tree, "cat", 8));
    assert(!hat_set(tree, "café", 9));
    assert(hat_set(tree, "cart", 70));
    let cart = hat_get(tree, "cart");
    assert(cart && cart == 70);
    assert(hat_len(tree) == 10);
    assert(hat_prefix_count(tree, "") == 10);
    assert(hat_prefix_count(tree, "a") == 4);
    assert(hat_prefix_count(tree, "aa") == 2);
    assert(hat_prefix_count(tree, "car") == 2);
    assert(hat_prefix_count(tree, "café") == 1);
    assert(hat_prefix_count(tree, "missing") == 0);
    assert(hat_delete(tree, "aa"));
    assert(hat_delete(tree, "cart"));
    assert(hat_delete(tree, ""));
    assert(hat_delete(tree, "café"));
    assert(!hat_delete(tree, "cart"));
    assert(hat_len(tree) == 6 && hat_prefix_count(tree, "") == 6);

    var repeated = HATTrie<i64> {};
    assert(hat_init(repeated, 2));
    assert(!hat_set(repeated, "a", 1));
    assert(!hat_set(repeated, "aa", 2));
    assert(!hat_set(repeated, "aaa", 3));
    assert(!hat_set(repeated, "aaaa", 4));
    let aaaa = hat_get(repeated, "aaaa");
    assert(aaaa && aaaa == 4);
    assert(hat_prefix_count(repeated, "a") == 4);
    assert(hat_delete(repeated, "aa") && hat_prefix_count(repeated, "a") == 3);
    assert(!hat_init(repeated, 0));
    let still_there = hat_get(repeated, "aaaa");
    assert(still_there && still_there == 4);

    var recycling = HATTrie<i64> {};
    assert(hat_init(recycling, 2));
    assert(!hat_set(recycling, "aa", 1));
    assert(!hat_set(recycling, "ab", 2));
    assert(!hat_set(recycling, "ba", 3));
    let key_storage = recycling.key_bytes.len;
    assert(hat_delete(recycling, "ba"));
    assert(!hat_set(recycling, "ba", 4));
    assert(recycling.key_bytes.len == key_storage);
    let recycled_value = hat_get(recycling, "ba");
    assert(recycled_value && recycled_value == 4);
    print("Goose generic HAT-trie: ok");
}
