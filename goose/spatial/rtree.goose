import std;
import math;

const RTREE_MAX_ENTRIES: i64 = 8;
const RTREE_MIN_ENTRIES: i64 = 4;
const RTREE_NODE_CAPACITY: i64 = 9;
const RTREE_MAX_DIMENSIONS: i64 = 8;
const RTREE_COORDINATE_CAPACITY: i64 = 72;
const RTREE_MAX_FINITE: f64 = 1.7976931348623157e308;

struct RTreeNode<T> {
    parent: i64,
    count: i64,
    leaf: bool,
    children: i64[9],
    ids: i64[9],
    values: T[9],
    minimum: f64[72],
    maximum: f64[72],
}
root struct RTree<T> {
    dimensions: i64 = 0,
    length: i64 = 0,
    next_id: i64 = 1,
    root: i64 = -1,
    nodes: RTreeNode<T>[>..] = [],
    free_nodes: i64[>..] = [],
    location_node: i64[>..] = [],
    location_slot: i64[>..] = [],
}
struct RTreeEntry<T> { child: i64, id: i64, value: T, minimum: f64[8] = [0.0; 8], maximum: f64[8] = [0.0; 8] }
struct RTreeBounds { minimum: f64[8] = [0.0; 8], maximum: f64[8] = [0.0; 8] }
struct RTreeHit<T> { id: i64, value: T, minimum: f64[8] = [0.0; 8], maximum: f64[8] = [0.0; 8] }

fn rtree_init<T>(tree: RTree<T>&, dimensions: i64) -> bool {
    if dimensions <= 0 || dimensions > RTREE_MAX_DIMENSIONS { return false; }
    tree.dimensions = dimensions;
    tree.length = 0;
    tree.next_id = 1;
    tree.root = -1;
    tree.nodes = [];
    tree.free_nodes = [];
    tree.location_node = [-1];
    tree.location_slot = [-1];
    tree.root = rtree_alloc_node(tree, true, -1);
    return true;
}

fn rtree_alloc_node<T>(tree: RTree<T>&, leaf: bool, parent: i64) -> i64 {
    var index = 0;
    if tree.free_nodes.len > 0 {
        index = tree.free_nodes.pop();
        tree.nodes[index] = default<RTreeNode<T>>();
    } else {
        index = tree.nodes.len;
        tree.nodes.push(default<RTreeNode<T>>());
    }
    tree.nodes[index].parent = parent;
    tree.nodes[index].leaf = leaf;
    for slot in RTREE_NODE_CAPACITY {
        tree.nodes[index].children[slot] = -1;
        tree.nodes[index].ids[slot] = -1;
    }
    return index;
}

fn rtree_valid_rect<T>(tree: RTree<T>&, minimum: f64[>..]&, maximum: f64[>..]&) -> bool {
    if tree.dimensions <= 0 || minimum.len != tree.dimensions || maximum.len != tree.dimensions { return false; }
    for axis in tree.dimensions {
        let low = minimum[axis];
        let high = maximum[axis];
        if !(low == low && high == high && low >= -RTREE_MAX_FINITE && low <= RTREE_MAX_FINITE
            && high >= -RTREE_MAX_FINITE && high <= RTREE_MAX_FINITE && low <= high) { return false; }
    }
    return true;
}

fn rtree_entry_from_slot<T>(tree: RTree<T>&, node: i64, slot: i64) -> RTreeEntry<T> {
    var entry = RTreeEntry<T> { child: tree.nodes[node].children[slot], id: tree.nodes[node].ids[slot], value: tree.nodes[node].values[slot] };
    for axis in tree.dimensions {
        entry.minimum[axis] = tree.nodes[node].minimum[slot * RTREE_MAX_DIMENSIONS + axis];
        entry.maximum[axis] = tree.nodes[node].maximum[slot * RTREE_MAX_DIMENSIONS + axis];
    }
    return entry;
}

fn rtree_set_entry<T>(tree: RTree<T>&, node: i64, slot: i64, entry: RTreeEntry<T>) {
    tree.nodes[node].children[slot] = entry.child;
    tree.nodes[node].ids[slot] = entry.id;
    tree.nodes[node].values[slot] = entry.value;
    for axis in tree.dimensions {
        tree.nodes[node].minimum[slot * RTREE_MAX_DIMENSIONS + axis] = entry.minimum[axis];
        tree.nodes[node].maximum[slot * RTREE_MAX_DIMENSIONS + axis] = entry.maximum[axis];
    }
}

fn rtree_add_entry<T>(tree: RTree<T>&, node: i64, entry: RTreeEntry<T>) {
    let slot = tree.nodes[node].count;
    rtree_set_entry(tree, node, slot, entry);
    tree.nodes[node].count += 1;
    if tree.nodes[node].leaf {
        tree.location_node[entry.id] = node;
        tree.location_slot[entry.id] = slot;
    } else {
        tree.nodes[entry.child].parent = node;
    }
}

fn rtree_volume(minimum: f64[8], maximum: f64[8], dimensions: i64) -> f64 {
    var volume = 1.0;
    for axis in dimensions {
        var extent = maximum[axis] - minimum[axis];
        if extent == 0.0 { return 0.0; }
        if extent > RTREE_MAX_FINITE { extent = RTREE_MAX_FINITE; }
        if volume > RTREE_MAX_FINITE / extent { return RTREE_MAX_FINITE; }
        volume *= extent;
    }
    return volume;
}

fn rtree_entry_volume<T>(entry: RTreeEntry<T>, dimensions: i64) -> f64 {
    return rtree_volume(entry.minimum, entry.maximum, dimensions);
}

fn rtree_entry_bounds<T>(entry: RTreeEntry<T>) -> RTreeBounds {
    return RTreeBounds { minimum: entry.minimum, maximum: entry.maximum };
}

fn rtree_union_bounds(left: RTreeBounds, right: RTreeBounds, dimensions: i64) -> RTreeBounds {
    var union = left;
    for axis in dimensions {
        if right.minimum[axis] < union.minimum[axis] { union.minimum[axis] = right.minimum[axis]; }
        if right.maximum[axis] > union.maximum[axis] { union.maximum[axis] = right.maximum[axis]; }
    }
    return union;
}

fn rtree_bounds_volume(bounds: RTreeBounds, dimensions: i64) -> f64 {
    return rtree_volume(bounds.minimum, bounds.maximum, dimensions);
}

fn rtree_enlargement<T>(bounds: RTreeBounds, entry: RTreeEntry<T>, dimensions: i64) -> f64 {
    let union = rtree_union_bounds(bounds, rtree_entry_bounds(entry), dimensions);
    let growth = rtree_bounds_volume(union, dimensions) - rtree_bounds_volume(bounds, dimensions);
    if growth < 0.0 { return 0.0; }
    return growth;
}

fn rtree_node_bounds<T>(tree: RTree<T>&, node: i64) -> RTreeBounds {
    var bounds = RTreeBounds {};
    if tree.nodes[node].count <= 0 { return bounds; }
    for axis in tree.dimensions {
        bounds.minimum[axis] = tree.nodes[node].minimum[axis];
        bounds.maximum[axis] = tree.nodes[node].maximum[axis];
    }
    for slot in 1..tree.nodes[node].count {
        let entry = rtree_entry_from_slot(tree, node, slot);
        for axis in tree.dimensions {
            if entry.minimum[axis] < bounds.minimum[axis] { bounds.minimum[axis] = entry.minimum[axis]; }
            if entry.maximum[axis] > bounds.maximum[axis] { bounds.maximum[axis] = entry.maximum[axis]; }
        }
    }
    return bounds;
}

fn rtree_node_entry<T>(tree: RTree<T>&, child: i64) -> RTreeEntry<T> {
    let bounds = rtree_node_bounds(tree, child);
    var entry = RTreeEntry<T> { child: child, id: -1, value: default<T>(), minimum: bounds.minimum, maximum: bounds.maximum };
    return entry;
}

fn rtree_child_slot<T>(tree: RTree<T>&, parent: i64, child: i64) -> i64 {
    for slot in tree.nodes[parent].count {
        if tree.nodes[parent].children[slot] == child { return slot; }
    }
    return -1;
}

fn rtree_refresh_child<T>(tree: RTree<T>&, child: i64) {
    let parent = tree.nodes[child].parent;
    if parent < 0 { return; }
    let slot = rtree_child_slot(tree, parent, child);
    assert(slot >= 0);
    let bounds = rtree_node_bounds(tree, child);
    for axis in tree.dimensions {
        tree.nodes[parent].minimum[slot * RTREE_MAX_DIMENSIONS + axis] = bounds.minimum[axis];
        tree.nodes[parent].maximum[slot * RTREE_MAX_DIMENSIONS + axis] = bounds.maximum[axis];
    }
}

fn rtree_choose_leaf<T>(tree: RTree<T>&, entry: RTreeEntry<T>) -> i64 {
    var node = tree.root;
    while !tree.nodes[node].leaf {
        var best_slot = 0;
        let first = rtree_entry_from_slot(tree, node, 0);
        var best_bounds = rtree_entry_bounds(first);
        var best_growth = rtree_enlargement(best_bounds, entry, tree.dimensions);
        var best_volume = rtree_bounds_volume(best_bounds, tree.dimensions);
        for slot in 1..tree.nodes[node].count {
            let candidate = rtree_entry_from_slot(tree, node, slot);
            let bounds = rtree_entry_bounds(candidate);
            let growth = rtree_enlargement(bounds, entry, tree.dimensions);
            let volume = rtree_bounds_volume(bounds, tree.dimensions);
            if growth < best_growth || (growth == best_growth && volume < best_volume)
                || (growth == best_growth && volume == best_volume && tree.nodes[candidate.child].count < tree.nodes[tree.nodes[node].children[best_slot]].count) {
                best_slot = slot;
                best_bounds = bounds;
                best_growth = growth;
                best_volume = volume;
            }
        }
        node = tree.nodes[node].children[best_slot];
    }
    return node;
}

fn rtree_insert_entry<T>(tree: RTree<T>&, entry: RTreeEntry<T>) {
    let leaf = rtree_choose_leaf(tree, entry);
    rtree_add_entry(tree, leaf, entry);
    rtree_adjust_after_insert(tree, leaf);
}

fn rtree_insert<T>(tree: RTree<T>&, minimum: f64[>..]&, maximum: f64[>..]&, value: T) -> i64 {
    if !rtree_valid_rect(tree, minimum, maximum) || tree.next_id <= 0 || tree.next_id == 9223372036854775807 { return -1; }
    let id = tree.next_id;
    tree.next_id += 1;
    tree.location_node.push(-1);
    tree.location_slot.push(-1);
    var entry = RTreeEntry<T> { child: -1, id: id, value: value };
    for axis in tree.dimensions {
        entry.minimum[axis] = minimum[axis];
        entry.maximum[axis] = maximum[axis];
    }
    rtree_insert_entry(tree, entry);
    tree.length += 1;
    return id;
}

fn rtree_adjust_after_insert<T>(tree: RTree<T>&, start: i64) {
    var node = start;
    loop {
        if tree.nodes[node].count > RTREE_MAX_ENTRIES {
            let sibling = rtree_split_node(tree, node);
            let parent = tree.nodes[node].parent;
            if parent < 0 {
                let new_root = rtree_alloc_node(tree, false, -1);
                tree.nodes[node].parent = new_root;
                tree.nodes[sibling].parent = new_root;
                rtree_add_entry(tree, new_root, rtree_node_entry(tree, node));
                rtree_add_entry(tree, new_root, rtree_node_entry(tree, sibling));
                tree.root = new_root;
                return;
            }
            rtree_refresh_child(tree, node);
            rtree_add_entry(tree, parent, rtree_node_entry(tree, sibling));
            node = parent;
            continue;
        }
        if tree.nodes[node].parent < 0 { return; }
        rtree_refresh_child(tree, node);
        node = tree.nodes[node].parent;
    }
}

fn rtree_split_node<T>(tree: RTree<T>&, node: i64) -> i64 {
    var entries: RTreeEntry<T>[>..] = [];
    for slot in tree.nodes[node].count { entries.push(rtree_entry_from_slot(tree, node, slot)); }
    var seed_left = 0;
    var seed_right = 1;
    var worst_waste = 0.0;
    var have_seeds = false;
    for i in entries.len {
        for j in (i + 1)..entries.len {
            let union = rtree_union_bounds(rtree_entry_bounds(entries[i]), rtree_entry_bounds(entries[j]), tree.dimensions);
            let waste = rtree_bounds_volume(union, tree.dimensions) - rtree_entry_volume(entries[i], tree.dimensions) - rtree_entry_volume(entries[j], tree.dimensions);
            if !have_seeds || waste > worst_waste {
                seed_left = i;
                seed_right = j;
                worst_waste = waste;
                have_seeds = true;
            }
        }
    }
    let sibling = rtree_alloc_node(tree, tree.nodes[node].leaf, tree.nodes[node].parent);
    tree.nodes[node].count = 0;
    var assigned: bool[>..] = [];
    for _ in entries.len { assigned.push(false); }
    assigned[seed_left] = true;
    assigned[seed_right] = true;
    rtree_add_entry(tree, node, entries[seed_left]);
    rtree_add_entry(tree, sibling, entries[seed_right]);
    var left_bounds = rtree_entry_bounds(entries[seed_left]);
    var right_bounds = rtree_entry_bounds(entries[seed_right]);
    var remaining = entries.len - 2;
    while remaining > 0 {
        if tree.nodes[node].count + remaining == RTREE_MIN_ENTRIES {
            for i in entries.len {
                if !assigned[i] {
                    rtree_add_entry(tree, node, entries[i]);
                    left_bounds = rtree_union_bounds(left_bounds, rtree_entry_bounds(entries[i]), tree.dimensions);
                    assigned[i] = true;
                }
            }
            break;
        }
        if tree.nodes[sibling].count + remaining == RTREE_MIN_ENTRIES {
            for i in entries.len {
                if !assigned[i] {
                    rtree_add_entry(tree, sibling, entries[i]);
                    right_bounds = rtree_union_bounds(right_bounds, rtree_entry_bounds(entries[i]), tree.dimensions);
                    assigned[i] = true;
                }
            }
            break;
        }
        var choice = -1;
        var greatest_difference = -1.0;
        for i in entries.len {
            if assigned[i] { continue; }
            let left_growth = rtree_enlargement(left_bounds, entries[i], tree.dimensions);
            let right_growth = rtree_enlargement(right_bounds, entries[i], tree.dimensions);
            let difference = abs(left_growth - right_growth);
            if difference > greatest_difference { choice = i; greatest_difference = difference; }
        }
        assert(choice >= 0);
        let left_growth = rtree_enlargement(left_bounds, entries[choice], tree.dimensions);
        let right_growth = rtree_enlargement(right_bounds, entries[choice], tree.dimensions);
        let left_volume = rtree_bounds_volume(left_bounds, tree.dimensions);
        let right_volume = rtree_bounds_volume(right_bounds, tree.dimensions);
        let to_left = left_growth < right_growth
            || (left_growth == right_growth && left_volume < right_volume)
            || (left_growth == right_growth && left_volume == right_volume && tree.nodes[node].count <= tree.nodes[sibling].count);
        if to_left {
            rtree_add_entry(tree, node, entries[choice]);
            left_bounds = rtree_union_bounds(left_bounds, rtree_entry_bounds(entries[choice]), tree.dimensions);
        } else {
            rtree_add_entry(tree, sibling, entries[choice]);
            right_bounds = rtree_union_bounds(right_bounds, rtree_entry_bounds(entries[choice]), tree.dimensions);
        }
        assigned[choice] = true;
        remaining -= 1;
    }
    return sibling;
}

recursive fn rtree_search_visit<T>(tree: RTree<T>&, node: i64, minimum: f64[>..]&, maximum: f64[>..]&, output: RTreeHit<T>[>..]&) {
    for slot in tree.nodes[node].count {
        var intersects = true;
        for axis in tree.dimensions {
            let entry_min = tree.nodes[node].minimum[slot * RTREE_MAX_DIMENSIONS + axis];
            let entry_max = tree.nodes[node].maximum[slot * RTREE_MAX_DIMENSIONS + axis];
            if entry_max < minimum[axis] || maximum[axis] < entry_min { intersects = false; break; }
        }
        if !intersects { continue; }
        if tree.nodes[node].leaf {
            var hit = RTreeHit<T> { id: tree.nodes[node].ids[slot], value: tree.nodes[node].values[slot] };
            for axis in tree.dimensions {
                hit.minimum[axis] = tree.nodes[node].minimum[slot * RTREE_MAX_DIMENSIONS + axis];
                hit.maximum[axis] = tree.nodes[node].maximum[slot * RTREE_MAX_DIMENSIONS + axis];
            }
            output.push(hit);
        } else {
            rtree_search_visit(tree, tree.nodes[node].children[slot], minimum, maximum, output);
        }
    }
}

fn rtree_search<T>(tree: RTree<T>&, minimum: f64[>..]&, maximum: f64[>..]&, output: RTreeHit<T>[>..]&) -> bool {
    output = [];
    if !rtree_valid_rect(tree, minimum, maximum) { return false; }
    rtree_search_visit(tree, tree.root, minimum, maximum, output);
    return true;
}

fn rtree_remove_entry<T>(tree: RTree<T>&, node: i64, slot: i64) {
    let last = tree.nodes[node].count - 1;
    var at = slot;
    while at < last {
        let entry = rtree_entry_from_slot(tree, node, at + 1);
        rtree_set_entry(tree, node, at, entry);
        at += 1;
    }
    tree.nodes[node].count -= 1;
    tree.nodes[node].children[last] = -1;
    tree.nodes[node].ids[last] = -1;
    tree.nodes[node].values[last] = default<T>();
    if tree.nodes[node].leaf {
        for at in slot..tree.nodes[node].count {
            let moved_id = tree.nodes[node].ids[at];
            tree.location_slot[moved_id] = at;
        }
    }
}

recursive fn rtree_collect_leaf_entries<T>(tree: RTree<T>&, node: i64, output: RTreeEntry<T>[>..]&) {
    for slot in tree.nodes[node].count {
        if tree.nodes[node].leaf { output.push(rtree_entry_from_slot(tree, node, slot)); }
        else { rtree_collect_leaf_entries(tree, tree.nodes[node].children[slot], output); }
    }
}

recursive fn rtree_free_subtree<T>(tree: RTree<T>&, node: i64) {
    if !tree.nodes[node].leaf {
        for slot in tree.nodes[node].count { rtree_free_subtree(tree, tree.nodes[node].children[slot]); }
    }
    tree.nodes[node].count = 0;
    tree.nodes[node].parent = -1;
    tree.free_nodes.push(node);
}

fn rtree_shrink_root<T>(tree: RTree<T>&) {
    while !tree.nodes[tree.root].leaf && tree.nodes[tree.root].count == 1 {
        let old_root = tree.root;
        tree.root = tree.nodes[old_root].children[0];
        tree.nodes[tree.root].parent = -1;
        tree.nodes[old_root].count = 0;
        tree.nodes[old_root].parent = -1;
        tree.free_nodes.push(old_root);
    }
    if !tree.nodes[tree.root].leaf && tree.nodes[tree.root].count == 0 {
        let old_root = tree.root;
        tree.root = rtree_alloc_node(tree, true, -1);
        tree.nodes[old_root].count = 0;
        tree.nodes[old_root].parent = -1;
        tree.free_nodes.push(old_root);
    }
}

fn rtree_delete<T>(tree: RTree<T>&, id: i64) -> bool {
    if id <= 0 || id >= tree.location_node.len { return false; }
    let leaf = tree.location_node[id];
    let slot = tree.location_slot[id];
    if leaf < 0 || slot < 0 || slot >= tree.nodes[leaf].count || tree.nodes[leaf].ids[slot] != id { return false; }
    rtree_remove_entry(tree, leaf, slot);
    tree.location_node[id] = -1;
    tree.location_slot[id] = -1;
    tree.length -= 1;
    var orphans: RTreeEntry<T>[>..] = [];
    var node = leaf;
    while node != tree.root {
        let parent = tree.nodes[node].parent;
        if tree.nodes[node].count < RTREE_MIN_ENTRIES {
            let parent_slot = rtree_child_slot(tree, parent, node);
            assert(parent_slot >= 0);
            rtree_remove_entry(tree, parent, parent_slot);
            rtree_collect_leaf_entries(tree, node, orphans);
            rtree_free_subtree(tree, node);
        } else {
            rtree_refresh_child(tree, node);
        }
        node = parent;
    }
    rtree_shrink_root(tree);
    for entry in orphans { rtree_insert_entry(tree, entry); }
    return true;
}

fn rtree_len<T>(tree: RTree<T>&) -> i64 { return tree.length; }

recursive fn rtree_check_node<T>(tree: RTree<T>&, node: i64, root: bool, depth: i64, leaf_depth: i64&) -> bool {
    if node < 0 || tree.nodes[node].count > RTREE_MAX_ENTRIES { return false; }
    if !root && tree.nodes[node].count < RTREE_MIN_ENTRIES { return false; }
    if root && !tree.nodes[node].leaf && tree.nodes[node].count < 2 { return false; }
    if tree.nodes[node].leaf {
        if leaf_depth < 0 { leaf_depth = depth; }
        else if leaf_depth != depth { return false; }
        for slot in tree.nodes[node].count {
            let id = tree.nodes[node].ids[slot];
            if id <= 0 || id >= tree.location_node.len || tree.location_node[id] != node || tree.location_slot[id] != slot { return false; }
        }
        return true;
    }
    for slot in tree.nodes[node].count {
        let child = tree.nodes[node].children[slot];
        if child < 0 || tree.nodes[child].parent != node { return false; }
        let bounds = rtree_node_bounds(tree, child);
        for axis in tree.dimensions {
            if bounds.minimum[axis] != tree.nodes[node].minimum[slot * RTREE_MAX_DIMENSIONS + axis]
                || bounds.maximum[axis] != tree.nodes[node].maximum[slot * RTREE_MAX_DIMENSIONS + axis] { return false; }
        }
        if !rtree_check_node(tree, child, false, depth + 1, leaf_depth) { return false; }
    }
    return true;
}

fn rtree_check<T>(tree: RTree<T>&) -> bool {
    var leaf_depth: i64 = -1;
    return rtree_check_node(tree, tree.root, true, 0, leaf_depth);
}

fn main() {
    var tree = RTree<i64> {};
    assert(rtree_init(tree, 2));
    var input_minimum: f64[>..] = [];
    var input_maximum: f64[>..] = [];
    var identifiers: i64[>..] = [];
    var state: i64 = 1984;
    for value in 125 {
        state = (state * 1103515245 + 12345) & 2147483647;
        let x = (state % 101) - 50;
        state = (state * 1103515245 + 12345) & 2147483647;
        let y = (state % 101) - 50;
        state = (state * 1103515245 + 12345) & 2147483647;
        let width = state % 4;
        state = (state * 1103515245 + 12345) & 2147483647;
        let height = state % 4;
        let minimum: f64[>..] = [x, y];
        let maximum: f64[>..] = [x + width, y + height];
        input_minimum.push(x);
        input_minimum.push(y);
        input_maximum.push(x + width);
        input_maximum.push(y + height);
        let id = rtree_insert(tree, minimum, maximum, value);
        assert(id > 0);
        identifiers.push(id);
    }
    assert(rtree_len(tree) == 125 && rtree_check(tree));

    for _ in 50 {
        state = (state * 1103515245 + 12345) & 2147483647;
        let x = (state % 101) - 50;
        state = (state * 1103515245 + 12345) & 2147483647;
        let y = (state % 101) - 50;
        state = (state * 1103515245 + 12345) & 2147483647;
        let width = state % 20;
        state = (state * 1103515245 + 12345) & 2147483647;
        let height = state % 20;
        let minimum: f64[>..] = [x, y];
        let maximum: f64[>..] = [x + width, y + height];
        var hits: RTreeHit<i64>[>..] = [];
        assert(rtree_search(tree, minimum, maximum, hits));
        var seen: bool[>..] = [];
        for _ in identifiers.len { seen.push(false); }
        for hit in hits {
            assert(hit.value >= 0 && hit.value < identifiers.len);
            let index = hit.value;
            assert(!seen[index] && hit.id == identifiers[index]);
            seen[index] = true;
        }
        for index in identifiers.len {
            let intersects = input_maximum[index * 2] >= minimum[0] && maximum[0] >= input_minimum[index * 2]
                && input_maximum[index * 2 + 1] >= minimum[1] && maximum[1] >= input_minimum[index * 2 + 1];
            assert(seen[index] == intersects);
        }
    }

    for index in identifiers.len {
        if index % 3 == 0 {
            assert(rtree_delete(tree, identifiers[index]));
            assert(!rtree_delete(tree, identifiers[index]));
            assert(rtree_check(tree));
        }
    }
    assert(rtree_len(tree) == 83);
    let full_minimum: f64[>..] = [-1000.0, -1000.0];
    let full_maximum: f64[>..] = [1000.0, 1000.0];
    var all_hits: RTreeHit<i64>[>..] = [];
    assert(rtree_search(tree, full_minimum, full_maximum, all_hits) && all_hits.len == 83);
    for hit in all_hits { assert(hit.value % 3 != 0); }
    for index in identifiers.len {
        if index % 3 != 0 {
            assert(rtree_delete(tree, identifiers[index]));
            assert(rtree_check(tree));
        }
    }
    assert(rtree_len(tree) == 0 && rtree_check(tree));
    assert(rtree_search(tree, full_minimum, full_maximum, all_hits) && all_hits.len == 0);
    let reused_id = rtree_insert(tree, full_minimum, full_maximum, 1000);
    assert(reused_id > identifiers[identifiers.len - 1] && rtree_len(tree) == 1 && rtree_check(tree));

    let bad_minimum: f64[>..] = [2.0, 0.0];
    let bad_maximum: f64[>..] = [1.0, 1.0];
    assert(rtree_insert(tree, bad_minimum, bad_maximum, 999) == -1);
    var invalid_hits: RTreeHit<i64>[>..] = [];
    assert(!rtree_search(tree, bad_minimum, bad_maximum, invalid_hits));
    assert(invalid_hits.len == 0);
    var empty = RTree<i64> {};
    assert(rtree_init(empty, 2));
    assert(!rtree_delete(empty, 1));
    assert(rtree_len(empty) == 0 && rtree_check(empty));
    assert(!rtree_init(empty, 0));

    var extreme = RTree<i64> {};
    assert(rtree_init(extreme, 2));
    let extreme_minimum: f64[>..] = [-RTREE_MAX_FINITE, -1.0];
    let extreme_maximum: f64[>..] = [RTREE_MAX_FINITE, 1.0];
    assert(rtree_insert(extreme, extreme_minimum, extreme_maximum, 77) > 0);
    assert(rtree_search(extreme, extreme_minimum, extreme_maximum, invalid_hits) && invalid_hits.len == 1);
    assert(rtree_check(extreme));
    print("Goose generic R-tree: ok");
}
