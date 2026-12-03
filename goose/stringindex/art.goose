import std;

const ART_NODE4: i64 = 0;
const ART_NODE16: i64 = 1;
const ART_NODE48: i64 = 2;
const ART_NODE256: i64 = 3;
const ART_LEAF: i64 = 4;

struct ARTNode4 { prefix_start: i64, prefix_len: i64, child_count: i64, terminal: i64, keys: u8[4], children: i64[4] }
struct ARTNode16 { prefix_start: i64, prefix_len: i64, child_count: i64, terminal: i64, keys: u8[16], children: i64[16] }
struct ARTNode48 { prefix_start: i64, prefix_len: i64, child_count: i64, terminal: i64, index: u8[256], children: i64[48] }
struct ARTNode256 { prefix_start: i64, prefix_len: i64, child_count: i64, terminal: i64, children: i64[256] }
struct ARTLeaf { key_start: i64, key_len: i64, value_slot: i64 }
struct ARTChild { key: i64, child: i64 }
struct ARTEntry<V> { value: V, key_start: i64, key_len: i64 }
struct ARTInsertResult { node: i64, replaced: bool }
struct ARTDeleteResult { node: i64, removed: bool }

root struct ART<V> {
    root_node: i64 = -1,
    length: i64 = 0,
    nodes4: ARTNode4[>..] = [],
    nodes16: ARTNode16[>..] = [],
    nodes48: ARTNode48[>..] = [],
    nodes256: ARTNode256[>..] = [],
    leaves: ARTLeaf[>..] = [],
    key_bytes: u8[>..] = [],
    values: V[>..] = [],
    free_nodes4: i64[>..<] = [],
    free_nodes16: i64[>..<] = [],
    free_nodes48: i64[>..<] = [],
    free_nodes256: i64[>..<] = [],
    free_leaves: i64[>..<] = [],
    free_values: i64[>..<] = [],
}

fn art_node_type(node: i64) -> i64 { return node % 8; }
fn art_node_index(node: i64) -> i64 { return node / 8; }

fn art_store_bytes<V>(tree: ART<V>&, bytes: u8[:]) -> i64 {
    let start = tree.key_bytes.len;
    tree.key_bytes.append(bytes);
    return start;
}

fn art_copy_bytes<V>(tree: ART<V>&, start: i64, length: i64) -> i64 {
    let copied = tree.key_bytes.len;
    for i in length { tree.key_bytes.push(tree.key_bytes[start + i]); }
    return copied;
}

fn art_alloc_value<V>(tree: ART<V>&, value: V) -> i64 {
    if tree.free_values.len > 0 {
        let slot = tree.free_values.pop();
        tree.values[slot] .= value;
        return slot;
    }
    tree.values.push(value);
    return tree.values.len - 1;
}

fn art_new_leaf<V>(tree: ART<V>&, key: u8[:], value: V) -> i64 {
    let key_start = art_store_bytes(tree, key);
    let value_slot = art_alloc_value(tree, value);
    var index = -1;
    if tree.free_leaves.len > 0 {
        index = tree.free_leaves.pop();
        tree.leaves[index] = ARTLeaf { key_start: key_start, key_len: key.len, value_slot: value_slot };
    } else {
        tree.leaves.push(ARTLeaf { key_start: key_start, key_len: key.len, value_slot: value_slot });
        index = tree.leaves.len - 1;
    }
    return index * 8 + ART_LEAF;
}

fn art_free_leaf<V>(tree: ART<V>&, node: i64) {
    let index = art_node_index(node);
    tree.free_values.push(tree.leaves[index].value_slot);
    tree.leaves[index] = ARTLeaf { key_start: 0, key_len: 0, value_slot: -1 };
    tree.free_leaves.push(index);
}

fn art_new_node4<V>(tree: ART<V>&, prefix_start: i64, prefix_len: i64, terminal: i64) -> i64 {
    var index = -1;
    if tree.free_nodes4.len > 0 { index = tree.free_nodes4.pop(); }
    else { tree.nodes4.push(default<ARTNode4>()); index = tree.nodes4.len - 1; }
    tree.nodes4[index] = default<ARTNode4>();
    tree.nodes4[index].prefix_start = prefix_start;
    tree.nodes4[index].prefix_len = prefix_len;
    tree.nodes4[index].terminal = terminal;
    for i in 4 { tree.nodes4[index].children[i] = -1; }
    return index * 8 + ART_NODE4;
}

fn art_new_node16<V>(tree: ART<V>&, prefix_start: i64, prefix_len: i64, terminal: i64) -> i64 {
    var index = -1;
    if tree.free_nodes16.len > 0 { index = tree.free_nodes16.pop(); }
    else { tree.nodes16.push(default<ARTNode16>()); index = tree.nodes16.len - 1; }
    tree.nodes16[index] = default<ARTNode16>();
    tree.nodes16[index].prefix_start = prefix_start;
    tree.nodes16[index].prefix_len = prefix_len;
    tree.nodes16[index].terminal = terminal;
    for i in 16 { tree.nodes16[index].children[i] = -1; }
    return index * 8 + ART_NODE16;
}

fn art_new_node48<V>(tree: ART<V>&, prefix_start: i64, prefix_len: i64, terminal: i64) -> i64 {
    var index = -1;
    if tree.free_nodes48.len > 0 { index = tree.free_nodes48.pop(); }
    else { tree.nodes48.push(default<ARTNode48>()); index = tree.nodes48.len - 1; }
    tree.nodes48[index] = default<ARTNode48>();
    tree.nodes48[index].prefix_start = prefix_start;
    tree.nodes48[index].prefix_len = prefix_len;
    tree.nodes48[index].terminal = terminal;
    for i in 48 { tree.nodes48[index].children[i] = -1; }
    return index * 8 + ART_NODE48;
}

fn art_new_node256<V>(tree: ART<V>&, prefix_start: i64, prefix_len: i64, terminal: i64) -> i64 {
    var index = -1;
    if tree.free_nodes256.len > 0 { index = tree.free_nodes256.pop(); }
    else { tree.nodes256.push(default<ARTNode256>()); index = tree.nodes256.len - 1; }
    tree.nodes256[index] = default<ARTNode256>();
    tree.nodes256[index].prefix_start = prefix_start;
    tree.nodes256[index].prefix_len = prefix_len;
    tree.nodes256[index].terminal = terminal;
    for i in 256 { tree.nodes256[index].children[i] = -1; }
    return index * 8 + ART_NODE256;
}

fn art_node_prefix_start<V>(tree: ART<V>&, node: i64) -> i64 {
    let index = art_node_index(node);
    if art_node_type(node) == ART_NODE4 { return tree.nodes4[index].prefix_start; }
    if art_node_type(node) == ART_NODE16 { return tree.nodes16[index].prefix_start; }
    if art_node_type(node) == ART_NODE48 { return tree.nodes48[index].prefix_start; }
    return tree.nodes256[index].prefix_start;
}

fn art_node_prefix_len<V>(tree: ART<V>&, node: i64) -> i64 {
    let index = art_node_index(node);
    if art_node_type(node) == ART_NODE4 { return tree.nodes4[index].prefix_len; }
    if art_node_type(node) == ART_NODE16 { return tree.nodes16[index].prefix_len; }
    if art_node_type(node) == ART_NODE48 { return tree.nodes48[index].prefix_len; }
    return tree.nodes256[index].prefix_len;
}

fn art_set_node_prefix<V>(tree: ART<V>&, node: i64, start: i64, length: i64) {
    let index = art_node_index(node);
    if art_node_type(node) == ART_NODE4 { tree.nodes4[index].prefix_start = start; tree.nodes4[index].prefix_len = length; return; }
    if art_node_type(node) == ART_NODE16 { tree.nodes16[index].prefix_start = start; tree.nodes16[index].prefix_len = length; return; }
    if art_node_type(node) == ART_NODE48 { tree.nodes48[index].prefix_start = start; tree.nodes48[index].prefix_len = length; return; }
    tree.nodes256[index].prefix_start = start;
    tree.nodes256[index].prefix_len = length;
}

fn art_node_terminal<V>(tree: ART<V>&, node: i64) -> i64 {
    let index = art_node_index(node);
    if art_node_type(node) == ART_NODE4 { return tree.nodes4[index].terminal; }
    if art_node_type(node) == ART_NODE16 { return tree.nodes16[index].terminal; }
    if art_node_type(node) == ART_NODE48 { return tree.nodes48[index].terminal; }
    return tree.nodes256[index].terminal;
}

fn art_set_node_terminal<V>(tree: ART<V>&, node: i64, terminal: i64) {
    let index = art_node_index(node);
    if art_node_type(node) == ART_NODE4 { tree.nodes4[index].terminal = terminal; return; }
    if art_node_type(node) == ART_NODE16 { tree.nodes16[index].terminal = terminal; return; }
    if art_node_type(node) == ART_NODE48 { tree.nodes48[index].terminal = terminal; return; }
    tree.nodes256[index].terminal = terminal;
}

fn art_node_child_count<V>(tree: ART<V>&, node: i64) -> i64 {
    let index = art_node_index(node);
    if art_node_type(node) == ART_NODE4 { return tree.nodes4[index].child_count; }
    if art_node_type(node) == ART_NODE16 { return tree.nodes16[index].child_count; }
    if art_node_type(node) == ART_NODE48 { return tree.nodes48[index].child_count; }
    return tree.nodes256[index].child_count;
}

fn art_get_child<V>(tree: ART<V>&, node: i64, edge: i64) -> i64 {
    let index = art_node_index(node);
    if art_node_type(node) == ART_NODE4 {
        for i in tree.nodes4[index].child_count { if tree.nodes4[index].keys[i] as i64 == edge { return tree.nodes4[index].children[i]; } }
        return -1;
    }
    if art_node_type(node) == ART_NODE16 {
        for i in tree.nodes16[index].child_count { if tree.nodes16[index].keys[i] as i64 == edge { return tree.nodes16[index].children[i]; } }
        return -1;
    }
    if art_node_type(node) == ART_NODE48 {
        let slot = tree.nodes48[index].index[edge];
        if slot == 0 { return -1; }
        return tree.nodes48[index].children[slot as i64 - 1];
    }
    return tree.nodes256[index].children[edge];
}

fn art_children<V>(tree: ART<V>&, node: i64) -> ARTChild[>..] {
    var children: ARTChild[>..] = [];
    let index = art_node_index(node);
    if art_node_type(node) == ART_NODE4 {
        for i in tree.nodes4[index].child_count { children.push(ARTChild { key: tree.nodes4[index].keys[i] as i64, child: tree.nodes4[index].children[i] }); }
        return children;
    }
    if art_node_type(node) == ART_NODE16 {
        for i in tree.nodes16[index].child_count { children.push(ARTChild { key: tree.nodes16[index].keys[i] as i64, child: tree.nodes16[index].children[i] }); }
        return children;
    }
    if art_node_type(node) == ART_NODE48 {
        for edge in 256 {
            let slot = tree.nodes48[index].index[edge];
            if slot > 0 { children.push(ARTChild { key: edge, child: tree.nodes48[index].children[slot as i64 - 1] }); }
        }
        return children;
    }
    for edge in 256 {
        let child = tree.nodes256[index].children[edge];
        if child >= 0 { children.push(ARTChild { key: edge, child: child }); }
    }
    return children;
}

fn art_free_inner<V>(tree: ART<V>&, node: i64) {
    let index = art_node_index(node);
    if art_node_type(node) == ART_NODE4 {
        for i in 4 { tree.nodes4[index].children[i] = -1; tree.nodes4[index].keys[i] = 0; }
        tree.nodes4[index].prefix_start = 0; tree.nodes4[index].prefix_len = 0; tree.nodes4[index].child_count = 0; tree.nodes4[index].terminal = -1;
        tree.free_nodes4.push(index); return;
    }
    if art_node_type(node) == ART_NODE16 {
        for i in 16 { tree.nodes16[index].children[i] = -1; tree.nodes16[index].keys[i] = 0; }
        tree.nodes16[index].prefix_start = 0; tree.nodes16[index].prefix_len = 0; tree.nodes16[index].child_count = 0; tree.nodes16[index].terminal = -1;
        tree.free_nodes16.push(index); return;
    }
    if art_node_type(node) == ART_NODE48 {
        for i in 256 { tree.nodes48[index].index[i] = 0; }
        for i in 48 { tree.nodes48[index].children[i] = -1; }
        tree.nodes48[index].prefix_start = 0; tree.nodes48[index].prefix_len = 0; tree.nodes48[index].child_count = 0; tree.nodes48[index].terminal = -1;
        tree.free_nodes48.push(index); return;
    }
    for i in 256 { tree.nodes256[index].children[i] = -1; }
    tree.nodes256[index].prefix_start = 0; tree.nodes256[index].prefix_len = 0; tree.nodes256[index].child_count = 0; tree.nodes256[index].terminal = -1;
    tree.free_nodes256.push(index);
}

recursive fn art_put_child<V>(tree: ART<V>&, node: i64, edge: i64, child: i64) -> i64 {
    let index = art_node_index(node);
    let kind = art_node_type(node);
    if kind == ART_NODE4 {
        var position = 0;
        while position < tree.nodes4[index].child_count && tree.nodes4[index].keys[position] as i64 < edge { position += 1; }
        if position < tree.nodes4[index].child_count && tree.nodes4[index].keys[position] as i64 == edge {
            tree.nodes4[index].children[position] = child; return node;
        }
        if tree.nodes4[index].child_count == 4 {
            let bigger = art_new_node16(tree, tree.nodes4[index].prefix_start, tree.nodes4[index].prefix_len, tree.nodes4[index].terminal);
            for i in tree.nodes4[index].child_count { art_put_child(tree, bigger, tree.nodes4[index].keys[i] as i64, tree.nodes4[index].children[i]); }
            let result = art_put_child(tree, bigger, edge, child);
            art_free_inner(tree, node);
            return result;
        }
        var at = tree.nodes4[index].child_count;
        while at > position { tree.nodes4[index].keys[at] = tree.nodes4[index].keys[at - 1]; tree.nodes4[index].children[at] = tree.nodes4[index].children[at - 1]; at -= 1; }
        tree.nodes4[index].keys[position] = edge as u8; tree.nodes4[index].children[position] = child; tree.nodes4[index].child_count += 1;
        return node;
    }
    if kind == ART_NODE16 {
        var position = 0;
        while position < tree.nodes16[index].child_count && tree.nodes16[index].keys[position] as i64 < edge { position += 1; }
        if position < tree.nodes16[index].child_count && tree.nodes16[index].keys[position] as i64 == edge {
            tree.nodes16[index].children[position] = child; return node;
        }
        if tree.nodes16[index].child_count == 16 {
            let bigger = art_new_node48(tree, tree.nodes16[index].prefix_start, tree.nodes16[index].prefix_len, tree.nodes16[index].terminal);
            for i in tree.nodes16[index].child_count { art_put_child(tree, bigger, tree.nodes16[index].keys[i] as i64, tree.nodes16[index].children[i]); }
            let result = art_put_child(tree, bigger, edge, child);
            art_free_inner(tree, node);
            return result;
        }
        var at = tree.nodes16[index].child_count;
        while at > position { tree.nodes16[index].keys[at] = tree.nodes16[index].keys[at - 1]; tree.nodes16[index].children[at] = tree.nodes16[index].children[at - 1]; at -= 1; }
        tree.nodes16[index].keys[position] = edge as u8; tree.nodes16[index].children[position] = child; tree.nodes16[index].child_count += 1;
        return node;
    }
    if kind == ART_NODE48 {
        let slot = tree.nodes48[index].index[edge];
        if slot > 0 { tree.nodes48[index].children[slot as i64 - 1] = child; return node; }
        if tree.nodes48[index].child_count == 48 {
            let bigger = art_new_node256(tree, tree.nodes48[index].prefix_start, tree.nodes48[index].prefix_len, tree.nodes48[index].terminal);
            for current_edge in 256 {
                let current_slot = tree.nodes48[index].index[current_edge];
                if current_slot > 0 { art_put_child(tree, bigger, current_edge, tree.nodes48[index].children[current_slot as i64 - 1]); }
            }
            let result = art_put_child(tree, bigger, edge, child);
            art_free_inner(tree, node);
            return result;
        }
        let new_slot = tree.nodes48[index].child_count;
        tree.nodes48[index].children[new_slot] = child;
        tree.nodes48[index].index[edge] = (new_slot + 1) as u8;
        tree.nodes48[index].child_count += 1;
        return node;
    }
    if tree.nodes256[index].children[edge] < 0 { tree.nodes256[index].child_count += 1; }
    tree.nodes256[index].children[edge] = child;
    return node;
}

fn art_remove_child<V>(tree: ART<V>&, node: i64, edge: i64) -> i64 {
    let index = art_node_index(node);
    let kind = art_node_type(node);
    if kind == ART_NODE4 {
        var position = 0;
        while position < tree.nodes4[index].child_count && tree.nodes4[index].keys[position] as i64 != edge { position += 1; }
        if position == tree.nodes4[index].child_count { return node; }
        var at = position;
        while at < tree.nodes4[index].child_count - 1 { tree.nodes4[index].keys[at] = tree.nodes4[index].keys[at + 1]; tree.nodes4[index].children[at] = tree.nodes4[index].children[at + 1]; at += 1; }
        tree.nodes4[index].child_count -= 1; tree.nodes4[index].keys[tree.nodes4[index].child_count] = 0; tree.nodes4[index].children[tree.nodes4[index].child_count] = -1;
        return node;
    }
    if kind == ART_NODE16 {
        var position = 0;
        while position < tree.nodes16[index].child_count && tree.nodes16[index].keys[position] as i64 != edge { position += 1; }
        if position == tree.nodes16[index].child_count { return node; }
        var at = position;
        while at < tree.nodes16[index].child_count - 1 { tree.nodes16[index].keys[at] = tree.nodes16[index].keys[at + 1]; tree.nodes16[index].children[at] = tree.nodes16[index].children[at + 1]; at += 1; }
        tree.nodes16[index].child_count -= 1; tree.nodes16[index].keys[tree.nodes16[index].child_count] = 0; tree.nodes16[index].children[tree.nodes16[index].child_count] = -1;
        if tree.nodes16[index].child_count <= 4 {
            let smaller = art_new_node4(tree, tree.nodes16[index].prefix_start, tree.nodes16[index].prefix_len, tree.nodes16[index].terminal);
            let children = art_children(tree, node);
            for item in children { art_put_child(tree, smaller, item.key, item.child); }
            art_free_inner(tree, node);
            return smaller;
        }
        return node;
    }
    if kind == ART_NODE48 {
        let slot_value = tree.nodes48[index].index[edge];
        if slot_value == 0 { return node; }
        let slot = slot_value as i64 - 1;
        tree.nodes48[index].index[edge] = 0;
        for key in 256 { if tree.nodes48[index].index[key] as i64 > slot + 1 { tree.nodes48[index].index[key] -= 1 as u8; } }
        var at = slot;
        while at < tree.nodes48[index].child_count - 1 { tree.nodes48[index].children[at] = tree.nodes48[index].children[at + 1]; at += 1; }
        tree.nodes48[index].child_count -= 1; tree.nodes48[index].children[tree.nodes48[index].child_count] = -1;
        if tree.nodes48[index].child_count <= 16 {
            let smaller = art_new_node16(tree, tree.nodes48[index].prefix_start, tree.nodes48[index].prefix_len, tree.nodes48[index].terminal);
            let children = art_children(tree, node);
            for item in children { art_put_child(tree, smaller, item.key, item.child); }
            art_free_inner(tree, node);
            return smaller;
        }
        return node;
    }
    if tree.nodes256[index].children[edge] < 0 { return node; }
    tree.nodes256[index].children[edge] = -1;
    tree.nodes256[index].child_count -= 1;
    if tree.nodes256[index].child_count <= 48 {
        let smaller = art_new_node48(tree, tree.nodes256[index].prefix_start, tree.nodes256[index].prefix_len, tree.nodes256[index].terminal);
        let children = art_children(tree, node);
        for item in children { art_put_child(tree, smaller, item.key, item.child); }
        art_free_inner(tree, node);
        return smaller;
    }
    return node;
}

fn art_leaf_matches<V>(tree: ART<V>&, node: i64, key: u8[:]) -> bool {
    let index = art_node_index(node);
    if tree.leaves[index].key_len != key.len { return false; }
    for i in key.len { if tree.key_bytes[tree.leaves[index].key_start + i] != key[i] { return false; } }
    return true;
}

fn art_leaf_common<V>(tree: ART<V>&, node: i64, key: u8[:], position: i64) -> i64 {
    let leaf = tree.leaves[art_node_index(node)];
    var common = 0;
    while position + common < key.len && position + common < leaf.key_len && key[position + common] == tree.key_bytes[leaf.key_start + position + common] { common += 1; }
    return common;
}

fn art_prefix_common<V>(tree: ART<V>&, node: i64, key: u8[:], position: i64) -> i64 {
    let start = art_node_prefix_start(tree, node);
    let length = art_node_prefix_len(tree, node);
    var common = 0;
    while common < length && position + common < key.len && tree.key_bytes[start + common] == key[position + common] { common += 1; }
    return common;
}

recursive fn art_insert<V>(tree: ART<V>&, node: i64, key: u8[:], value: V, position: i64) -> ARTInsertResult {
    if art_node_type(node) == ART_LEAF {
        if art_leaf_matches(tree, node, key) {
            tree.values[tree.leaves[art_node_index(node)].value_slot] .= value;
            return ARTInsertResult { node: node, replaced: true };
        }
        let common = art_leaf_common(tree, node, key, position);
        let prefix_start = art_store_bytes(tree, key[position..position + common]);
        var parent = art_new_node4(tree, prefix_start, common, -1);
        let existing = tree.leaves[art_node_index(node)];
        let old_position = position + common;
        if old_position == existing.key_len {
            art_set_node_terminal(tree, parent, node);
        } else {
            let edge = tree.key_bytes[existing.key_start + old_position];
            parent = art_put_child(tree, parent, edge, node);
        }
        let new_leaf = art_new_leaf(tree, key, value);
        let new_position = position + common;
        if new_position == key.len { art_set_node_terminal(tree, parent, new_leaf); }
        else { parent = art_put_child(tree, parent, key[new_position], new_leaf); }
        return ARTInsertResult { node: parent, replaced: false };
    }

    let prefix_start = art_node_prefix_start(tree, node);
    let prefix_len = art_node_prefix_len(tree, node);
    let common = art_prefix_common(tree, node, key, position);
    if common < prefix_len {
        let parent_prefix = art_store_bytes(tree, key[position..position + common]);
        let parent = art_new_node4(tree, parent_prefix, common, -1);
        let old_edge = tree.key_bytes[prefix_start + common];
        let old_suffix = art_copy_bytes(tree, prefix_start + common + 1, prefix_len - common - 1);
        art_set_node_prefix(tree, node, old_suffix, prefix_len - common - 1);
        var new_parent = art_put_child(tree, parent, old_edge, node);
        let new_position = position + common;
        let new_leaf = art_new_leaf(tree, key, value);
        if new_position == key.len { art_set_node_terminal(tree, new_parent, new_leaf); }
        else { new_parent = art_put_child(tree, new_parent, key[new_position], new_leaf); }
        return ARTInsertResult { node: new_parent, replaced: false };
    }

    let next_position = position + prefix_len;
    if next_position == key.len {
        let terminal = art_node_terminal(tree, node);
        if terminal >= 0 {
            tree.values[tree.leaves[art_node_index(terminal)].value_slot] .= value;
            return ARTInsertResult { node: node, replaced: true };
        }
        art_set_node_terminal(tree, node, art_new_leaf(tree, key, value));
        return ARTInsertResult { node: node, replaced: false };
    }
    let edge = key[next_position];
    let child = art_get_child(tree, node, edge);
    if child < 0 { return ARTInsertResult { node: art_put_child(tree, node, edge, art_new_leaf(tree, key, value)), replaced: false }; }
    let inserted = art_insert(tree, child, key, value, next_position + 1);
    return ARTInsertResult { node: art_put_child(tree, node, edge, inserted.node), replaced: inserted.replaced };
}

fn art_set<V>(tree: ART<V>&, key: u8[:], value: V) -> bool {
    if tree.root_node < 0 {
        tree.root_node = art_new_leaf(tree, key, value);
        tree.length += 1;
        return false;
    }
    let inserted = art_insert(tree, tree.root_node, key, value, 0);
    tree.root_node = inserted.node;
    if !inserted.replaced { tree.length += 1; }
    return inserted.replaced;
}

fn art_find<V>(tree: ART<V>&, key: u8[:]) -> i64 {
    var node = tree.root_node;
    var position = 0;
    while node >= 0 && art_node_type(node) != ART_LEAF {
        let prefix_len = art_node_prefix_len(tree, node);
        if art_prefix_common(tree, node, key, position) != prefix_len { return -1; }
        position += prefix_len;
        if position == key.len { return art_node_terminal(tree, node); }
        node = art_get_child(tree, node, key[position]);
        position += 1;
    }
    if node < 0 || !art_leaf_matches(tree, node, key) { return -1; }
    return node;
}

fn art_get<V>(tree: ART<V>&, key: u8[:]) -> V? {
    let leaf = art_find(tree, key);
    if leaf < 0 { return null; }
    return tree.values[tree.leaves[art_node_index(leaf)].value_slot];
}

recursive fn art_delete_node<V>(tree: ART<V>&, node: i64, key: u8[:], position: i64) -> ARTDeleteResult {
    if art_node_type(node) == ART_LEAF {
        if !art_leaf_matches(tree, node, key) { return ARTDeleteResult { node: node, removed: false }; }
        art_free_leaf(tree, node);
        return ARTDeleteResult { node: -1, removed: true };
    }
    var current = node;
    let prefix_len = art_node_prefix_len(tree, current);
    if art_prefix_common(tree, current, key, position) != prefix_len { return ARTDeleteResult { node: current, removed: false }; }
    let next_position = position + prefix_len;
    if next_position == key.len {
        let terminal = art_node_terminal(tree, current);
        if terminal < 0 { return ARTDeleteResult { node: current, removed: false }; }
        art_set_node_terminal(tree, current, -1);
        art_free_leaf(tree, terminal);
    } else {
        let edge = key[next_position];
        let child = art_get_child(tree, current, edge);
        if child < 0 { return ARTDeleteResult { node: current, removed: false }; }
        let result = art_delete_node(tree, child, key, next_position + 1);
        if !result.removed { return ARTDeleteResult { node: current, removed: false }; }
        if result.node < 0 { current = art_remove_child(tree, current, edge); }
        else { current = art_put_child(tree, current, edge, result.node); }
    }

    let child_count = art_node_child_count(tree, current);
    let terminal = art_node_terminal(tree, current);
    if child_count == 0 {
        art_free_inner(tree, current);
        if terminal >= 0 { return ARTDeleteResult { node: terminal, removed: true }; }
        return ARTDeleteResult { node: -1, removed: true };
    }
    if child_count == 1 && terminal < 0 {
        let children = art_children(tree, current);
        let only_edge = children[0].key;
        let only_child = children[0].child;
        if art_node_type(only_child) != ART_LEAF {
            let old_start = art_node_prefix_start(tree, current);
            let old_len = art_node_prefix_len(tree, current);
            let child_start = art_node_prefix_start(tree, only_child);
            let child_len = art_node_prefix_len(tree, only_child);
            var merged: u8[>..] = [];
            for i in old_len { merged.push(tree.key_bytes[old_start + i]); }
            merged.push(only_edge as u8);
            for i in child_len { merged.push(tree.key_bytes[child_start + i]); }
            let merged_start = art_store_bytes(tree, merged[..]);
            art_set_node_prefix(tree, only_child, merged_start, merged.len);
        }
        art_free_inner(tree, current);
        return ARTDeleteResult { node: only_child, removed: true };
    }
    return ARTDeleteResult { node: current, removed: true };
}

fn art_delete<V>(tree: ART<V>&, key: u8[:]) -> bool {
    if tree.root_node < 0 { return false; }
    let result = art_delete_node(tree, tree.root_node, key, 0);
    if !result.removed { return false; }
    tree.root_node = result.node;
    tree.length -= 1;
    return true;
}

fn art_prefix_node<V>(tree: ART<V>&, prefix: u8[:]) -> i64 {
    var node = tree.root_node;
    var position = 0;
    while node >= 0 {
        if art_node_type(node) == ART_LEAF {
            let leaf = tree.leaves[art_node_index(node)];
            if prefix.len > leaf.key_len { return -1; }
            for i in prefix.len { if prefix[i] != tree.key_bytes[leaf.key_start + i] { return -1; } }
            return node;
        }
        let prefix_len = art_node_prefix_len(tree, node);
        var common = 0;
        while common < prefix_len && position + common < prefix.len && tree.key_bytes[art_node_prefix_start(tree, node) + common] == prefix[position + common] { common += 1; }
        let remaining = prefix.len - position;
        var limit = remaining;
        if prefix_len < limit { limit = prefix_len; }
        if common < limit { return -1; }
        if remaining <= prefix_len { return node; }
        position += prefix_len;
        if position == prefix.len { return node; }
        node = art_get_child(tree, node, prefix[position]);
        position += 1;
    }
    return -1;
}

fn art_entry<V>(tree: ART<V>&, leaf: i64) -> ARTEntry<V> {
    let item = tree.leaves[art_node_index(leaf)];
    return ARTEntry<V> { value: tree.values[item.value_slot], key_start: item.key_start, key_len: item.key_len };
}

fn art_entry_compare<V>(tree: ART<V>&, entry: ARTEntry<V>, key: u8[:]) -> i64 {
    var i = 0;
    while i < entry.key_len && i < key.len {
        if tree.key_bytes[entry.key_start + i] < key[i] { return -1; }
        if tree.key_bytes[entry.key_start + i] > key[i] { return 1; }
        i += 1;
    }
    if entry.key_len < key.len { return -1; }
    if entry.key_len > key.len { return 1; }
    return 0;
}

fn art_entries_compare<V>(tree: ART<V>&, left: ARTEntry<V>, right: ARTEntry<V>) -> i64 {
    var i = 0;
    while i < left.key_len && i < right.key_len {
        if tree.key_bytes[left.key_start + i] < tree.key_bytes[right.key_start + i] { return -1; }
        if tree.key_bytes[left.key_start + i] > tree.key_bytes[right.key_start + i] { return 1; }
        i += 1;
    }
    if left.key_len < right.key_len { return -1; }
    if left.key_len > right.key_len { return 1; }
    return 0;
}

recursive fn art_collect_entries<V>(tree: ART<V>&, node: i64, entries: ARTEntry<V>[>..]&) {
    if node < 0 { return; }
    if art_node_type(node) == ART_LEAF { entries.push(art_entry(tree, node)); return; }
    let terminal = art_node_terminal(tree, node);
    if terminal >= 0 { entries.push(art_entry(tree, terminal)); }
    let kind = art_node_type(node);
    let index = art_node_index(node);
    if kind == ART_NODE4 { for i in tree.nodes4[index].child_count { art_collect_entries(tree, tree.nodes4[index].children[i], entries); } return; }
    if kind == ART_NODE16 { for i in tree.nodes16[index].child_count { art_collect_entries(tree, tree.nodes16[index].children[i], entries); } return; }
    if kind == ART_NODE48 {
        for edge in 256 { let slot = tree.nodes48[index].index[edge]; if slot > 0 { art_collect_entries(tree, tree.nodes48[index].children[slot - 1], entries); } }
        return;
    }
    for edge in 256 { if tree.nodes256[index].children[edge] >= 0 { art_collect_entries(tree, tree.nodes256[index].children[edge], entries); } }
}

fn art_entries<V>(tree: ART<V>&) -> ARTEntry<V>[>..] {
    var entries: ARTEntry<V>[>..] = [];
    art_collect_entries(tree, tree.root_node, entries);
    return entries;
}

recursive fn art_count<V>(tree: ART<V>&, node: i64) -> i64 {
    if node < 0 { return 0; }
    if art_node_type(node) == ART_LEAF { return 1; }
    var count = 0;
    if art_node_terminal(tree, node) >= 0 { count += 1; }
    let kind = art_node_type(node);
    let index = art_node_index(node);
    if kind == ART_NODE4 { for i in tree.nodes4[index].child_count { count += art_count(tree, tree.nodes4[index].children[i]); } return count; }
    if kind == ART_NODE16 { for i in tree.nodes16[index].child_count { count += art_count(tree, tree.nodes16[index].children[i]); } return count; }
    if kind == ART_NODE48 {
        for edge in 256 { let slot = tree.nodes48[index].index[edge]; if slot > 0 { count += art_count(tree, tree.nodes48[index].children[slot - 1]); } }
        return count;
    }
    for edge in 256 { if tree.nodes256[index].children[edge] >= 0 { count += art_count(tree, tree.nodes256[index].children[edge]); } }
    return count;
}

fn art_prefix_count<V>(tree: ART<V>&, prefix: u8[:]) -> i64 {
    let node = art_prefix_node(tree, prefix);
    if node < 0 { return 0; }
    return art_count(tree, node);
}

fn art_compare_bytes(a: u8[:], b: u8[:]) -> i64 {
    var i = 0;
    while i < a.len && i < b.len {
        if a[i] < b[i] { return -1; }
        if a[i] > b[i] { return 1; }
        i += 1;
    }
    if a.len < b.len { return -1; }
    if a.len > b.len { return 1; }
    return 0;
}

fn art_range<V>(tree: ART<V>&, lower: u8[:], upper: u8[:]) -> ARTEntry<V>[>..] {
    var result: ARTEntry<V>[>..] = [];
    if art_compare_bytes(lower, upper) >= 0 { return result; }
    let all = art_entries(tree);
    for entry in all {
        if art_entry_compare(tree, entry, lower) >= 0 && art_entry_compare(tree, entry, upper) < 0 { result.push(entry); }
    }
    return result;
}

recursive fn art_check<V>(tree: ART<V>&, node: i64) -> i64 {
    if node < 0 { return 0; }
    if art_node_type(node) == ART_LEAF { return 1; }
    let kind = art_node_type(node);
    let count = art_node_child_count(tree, node);
    if kind == ART_NODE4 { assert(count <= 4); }
    if kind == ART_NODE16 { assert(count > 4 && count <= 16); }
    if kind == ART_NODE48 { assert(count > 16 && count <= 48); }
    if kind == ART_NODE256 { assert(count > 48 && count <= 256); }
    var leaves = 0;
    if art_node_terminal(tree, node) >= 0 { leaves += 1; }
    let index = art_node_index(node);
    if kind == ART_NODE4 {
        assert(tree.nodes4[index].child_count == count);
        for i in 1..count { assert(tree.nodes4[index].keys[i - 1] < tree.nodes4[index].keys[i]); }
        for i in count { leaves += art_check(tree, tree.nodes4[index].children[i]); }
        return leaves;
    }
    if kind == ART_NODE16 {
        assert(tree.nodes16[index].child_count == count);
        for i in 1..count { assert(tree.nodes16[index].keys[i - 1] < tree.nodes16[index].keys[i]); }
        for i in count { leaves += art_check(tree, tree.nodes16[index].children[i]); }
        return leaves;
    }
    var seen = 0;
    if kind == ART_NODE48 {
        for edge in 256 {
            let slot = tree.nodes48[index].index[edge];
            if slot > 0 { seen += 1; leaves += art_check(tree, tree.nodes48[index].children[slot - 1]); }
        }
        assert(seen == count);
        return leaves;
    }
    for edge in 256 { if tree.nodes256[index].children[edge] >= 0 { seen += 1; leaves += art_check(tree, tree.nodes256[index].children[edge]); } }
    assert(seen == count);
    return leaves;
}

fn main() {
    var tree = ART<i64> {};
    assert(!art_set(tree, "", 1));
    assert(!art_set(tree, "car", 2));
    assert(!art_set(tree, "cart", 3));
    assert(!art_set(tree, "cat", 4));
    assert(!art_set(tree, "café", 5));
    assert(art_set(tree, "car", 20));
    let car = art_get(tree, "car");
    assert(car && car == 20);
    assert(art_prefix_count(tree, "ca") == 4);
    assert(art_prefix_count(tree, "") == 5);
    let short_range = art_range(tree, "car", "dog");
    assert(short_range.len == 3);
    assert(art_delete(tree, "car"));
    assert(art_delete(tree, "cart"));
    assert(!art_delete(tree, "car"));
    assert(art_prefix_count(tree, "ca") == 2);
    assert(!art_get(tree, "car"));
    let remaining = art_entries(tree);
    assert(remaining.len == 3);
    assert(remaining[0].key_len == 0 && remaining[0].value == 1);
    assert(art_entry_compare(tree, remaining[1], "café") == 0 && remaining[1].value == 5);
    assert(art_entry_compare(tree, remaining[2], "cat") == 0 && remaining[2].value == 4);

    var fan = ART<i64> {};
    var edge: u8 = 0;
    for i in 256 {
        var key: u8[>..] = [];
        key.push(edge); key.push(1);
        assert(!art_set(fan, key[..], i));
        edge += 1;
    }
    assert(art_node_type(fan.root_node) == ART_NODE256);
    assert(art_check(fan, fan.root_node) == 256 && fan.length == 256);
    let ordered = art_entries(fan);
    assert(ordered.len == 256);
    for i in 1..256 { assert(art_entries_compare(fan, ordered[i - 1], ordered[i]) < 0); }
    var low: u8[>..] = []; low.push(64);
    var high: u8[>..] = []; high.push(80);
    let range = art_range(fan, low[..], high[..]);
    assert(range.len == 16);

    edge = 0;
    for i in 256 {
        if i < 208 {
            var key: u8[>..] = [];
            key.push(edge); key.push(1);
            assert(art_delete(fan, key[..]));
        }
        edge += 1;
    }
    assert(art_node_type(fan.root_node) == ART_NODE48 && art_check(fan, fan.root_node) == 48);
    edge = 0;
    for i in 256 {
        if i >= 208 && i < 240 {
            var key: u8[>..] = [];
            key.push(edge); key.push(1);
            assert(art_delete(fan, key[..]));
        }
        edge += 1;
    }
    assert(art_node_type(fan.root_node) == ART_NODE16 && art_check(fan, fan.root_node) == 16);
    edge = 0;
    for i in 256 {
        if i >= 240 && i < 252 {
            var key: u8[>..] = [];
            key.push(edge); key.push(1);
            assert(art_delete(fan, key[..]));
        }
        edge += 1;
    }
    assert(art_node_type(fan.root_node) == ART_NODE4 && art_check(fan, fan.root_node) == 4);
    edge = 0;
    for i in 256 {
        if i >= 252 {
            var key: u8[>..] = [];
            key.push(edge); key.push(1);
            assert(art_delete(fan, key[..]));
        }
        edge += 1;
    }
    assert(fan.root_node < 0 && fan.length == 0 && art_entries(fan).len == 0);
    for i in 256 {
        var key: u8[>..] = [];
        key.push(edge); key.push(1);
        assert(!art_set(fan, key[..], i));
        edge += 1;
    }
    assert(art_node_type(fan.root_node) == ART_NODE256 && art_check(fan, fan.root_node) == 256);
    print("Goose generic Adaptive Radix Tree: ok");
}
