import std;

const VEB_BASE_BITS: i64 = 6;
const VEB_MAX_BITS: i64 = 20;

struct VEBNode {
    bits: i64,
    count: u64,
    min: u64,
    max: u64,
    bitmap: u64,
    summary: i64,
    cluster_start: i64,
    cluster_count: i64,
}

root struct VanEmdeBoasSet {
    bits: i64 = 0,
    root: i64 = -1,
    nodes: VEBNode[>..] = [],
    cluster_slots: i64[>..] = [],
}

recursive fn veb_new_node(set: VanEmdeBoasSet&, width: i64) -> i64 {
    var summary = -1;
    var cluster_start = -1;
    var cluster_count = 0;
    if width > VEB_BASE_BITS {
        let low_bits = width / 2;
        let high_bits = width - low_bits;
        cluster_count = 1 << high_bits;
        summary = veb_new_node(set, high_bits);
        cluster_start = set.cluster_slots.len;
        for _ in cluster_count { set.cluster_slots.push(-1); }
    }
    set.nodes.push(VEBNode {
        bits: width,
        count: 0,
        min: 0,
        max: 0,
        bitmap: 0,
        summary: summary,
        cluster_start: cluster_start,
        cluster_count: cluster_count,
    });
    return set.nodes.len - 1;
}

fn veb_init(set: VanEmdeBoasSet&, bits: i64) -> bool {
    if bits < 1 || bits > VEB_MAX_BITS { return false; }
    set.bits = bits;
    set.root = -1;
    set.nodes = [];
    set.cluster_slots = [];
    set.root = veb_new_node(set, bits);
    return true;
}

fn veb_len(set: VanEmdeBoasSet&) -> u64 {
    if set.root < 0 { return 0; }
    return set.nodes[set.root].count;
}

recursive fn veb_contains_node(set: VanEmdeBoasSet&, node: i64, key: u64) -> bool {
    if set.nodes[node].count == 0 { return false; }
    if set.nodes[node].bits <= VEB_BASE_BITS {
        return set.nodes[node].bitmap & ((1 as! u64) << key) != 0;
    }
    if key == set.nodes[node].min || key == set.nodes[node].max { return true; }
    let low_bits = set.nodes[node].bits / 2;
    let high = (key >> low_bits) as! i64;
    let child = set.cluster_slots[set.nodes[node].cluster_start + high];
    if child < 0 { return false; }
    let low_mask = ((1 as! u64) << low_bits) - 1;
    return veb_contains_node(set, child, key & low_mask);
}

fn veb_contains(set: VanEmdeBoasSet&, key: u64) -> bool {
    if set.root < 0 || key >> set.bits != 0 { return false; }
    return veb_contains_node(set, set.root, key);
}

recursive fn veb_insert_node(set: VanEmdeBoasSet&, node: i64, key: u64) {
    if set.nodes[node].bits <= VEB_BASE_BITS {
        set.nodes[node].bitmap |= (1 as! u64) << key;
        set.nodes[node].count += 1;
        if set.nodes[node].count == 1 || key < set.nodes[node].min { set.nodes[node].min = key; }
        if set.nodes[node].count == 1 || key > set.nodes[node].max { set.nodes[node].max = key; }
        return;
    }
    if set.nodes[node].count == 0 {
        set.nodes[node].min = key;
        set.nodes[node].max = key;
        set.nodes[node].count = 1;
        return;
    }

    let original = key;
    var item = key;
    if item < set.nodes[node].min {
        let old_min = set.nodes[node].min;
        set.nodes[node].min = item;
        item = old_min;
    }
    let low_bits = set.nodes[node].bits / 2;
    let high = item >> low_bits;
    let high_index = high as! i64;
    let low_mask = ((1 as! u64) << low_bits) - 1;
    var child = set.cluster_slots[set.nodes[node].cluster_start + high_index];
    if child < 0 {
        child = veb_new_node(set, low_bits);
        set.cluster_slots[set.nodes[node].cluster_start + high_index] = child;
    }
    if set.nodes[child].count == 0 {
        let summary = set.nodes[node].summary;
        veb_insert_node(set, summary, high);
    }
    veb_insert_node(set, child, item & low_mask);
    set.nodes[node].count += 1;
    if original > set.nodes[node].max { set.nodes[node].max = original; }
}

fn veb_insert(set: VanEmdeBoasSet&, key: u64) -> bool {
    if set.root < 0 || key >> set.bits != 0 || veb_contains_node(set, set.root, key) { return false; }
    veb_insert_node(set, set.root, key);
    return true;
}

recursive fn veb_delete_node(set: VanEmdeBoasSet&, node: i64, key: u64) {
    if set.nodes[node].bits <= VEB_BASE_BITS {
        let bit = (1 as! u64) << key;
        set.nodes[node].bitmap ^= bit;
        set.nodes[node].count -= 1;
        if set.nodes[node].count == 0 {
            set.nodes[node].min = 0;
            set.nodes[node].max = 0;
            return;
        }
        var first: u64 = 0;
        var last: u64 = 0;
        var found = false;
        for position in 64 {
            if set.nodes[node].bitmap & ((1 as! u64) << position) != 0 {
                if !found { first = position as! u64; found = true; }
                last = position as! u64;
            }
        }
        set.nodes[node].min = first;
        set.nodes[node].max = last;
        return;
    }
    if set.nodes[node].count == 1 {
        set.nodes[node].count = 0;
        set.nodes[node].min = 0;
        set.nodes[node].max = 0;
        return;
    }

    let old_max = set.nodes[node].max;
    let low_bits = set.nodes[node].bits / 2;
    let low_mask = ((1 as! u64) << low_bits) - 1;
    var high: u64 = 0;
    var low: u64 = 0;
    if key == set.nodes[node].min {
        let summary = set.nodes[node].summary;
        high = set.nodes[summary].min;
        let child = set.cluster_slots[set.nodes[node].cluster_start + (high as! i64)];
        low = set.nodes[child].min;
        set.nodes[node].min = (high << low_bits) | low;
    } else {
        high = key >> low_bits;
        low = key & low_mask;
    }
    let high_index = high as! i64;
    let child = set.cluster_slots[set.nodes[node].cluster_start + high_index];
    veb_delete_node(set, child, low);
    set.nodes[node].count -= 1;
    if set.nodes[child].count == 0 {
        let summary = set.nodes[node].summary;
        veb_delete_node(set, summary, high);
    }
    if key == old_max {
        let summary = set.nodes[node].summary;
        if set.nodes[summary].count == 0 {
            set.nodes[node].max = set.nodes[node].min;
        } else {
            high = set.nodes[summary].max;
            let maximum_cluster = set.cluster_slots[set.nodes[node].cluster_start + (high as! i64)];
            set.nodes[node].max = (high << low_bits) | set.nodes[maximum_cluster].max;
        }
    }
}

fn veb_delete(set: VanEmdeBoasSet&, key: u64) -> bool {
    if set.root < 0 || key >> set.bits != 0 || !veb_contains_node(set, set.root, key) { return false; }
    veb_delete_node(set, set.root, key);
    return true;
}

fn veb_min(set: VanEmdeBoasSet&, value_out: u64&) -> bool {
    if set.root < 0 || set.nodes[set.root].count == 0 { return false; }
    value_out = set.nodes[set.root].min;
    return true;
}

fn veb_max(set: VanEmdeBoasSet&, value_out: u64&) -> bool {
    if set.root < 0 || set.nodes[set.root].count == 0 { return false; }
    value_out = set.nodes[set.root].max;
    return true;
}

recursive fn veb_predecessor_node(set: VanEmdeBoasSet&, node: i64, key: u64, value_out: u64&) -> bool {
    if set.nodes[node].count == 0 || key <= set.nodes[node].min { return false; }
    if key > set.nodes[node].max { value_out = set.nodes[node].max; return true; }
    if set.nodes[node].bits <= VEB_BASE_BITS {
        var found = false;
        for position in 64 {
            let candidate = position as! u64;
            if candidate < key && set.nodes[node].bitmap & ((1 as! u64) << candidate) != 0 {
                value_out = candidate;
                found = true;
            }
        }
        return found;
    }

    let low_bits = set.nodes[node].bits / 2;
    let low_mask = ((1 as! u64) << low_bits) - 1;
    let high = key >> low_bits;
    let low = key & low_mask;
    let child = set.cluster_slots[set.nodes[node].cluster_start + (high as! i64)];
    if child >= 0 && set.nodes[child].count > 0 && low > set.nodes[child].min {
        var previous_low: u64 = 0;
        if veb_predecessor_node(set, child, low, previous_low) {
            value_out = (high << low_bits) | previous_low;
            return true;
        }
    }
    let summary = set.nodes[node].summary;
    var previous_high: u64 = 0;
    if !veb_predecessor_node(set, summary, high, previous_high) {
        value_out = set.nodes[node].min;
        return true;
    }
    let previous_cluster = set.cluster_slots[set.nodes[node].cluster_start + (previous_high as! i64)];
    value_out = (previous_high << low_bits) | set.nodes[previous_cluster].max;
    return true;
}

fn veb_predecessor(set: VanEmdeBoasSet&, key: u64, value_out: u64&) -> bool {
    if set.root < 0 || set.nodes[set.root].count == 0 { return false; }
    if key >> set.bits != 0 {
        value_out = set.nodes[set.root].max;
        return true;
    }
    return veb_predecessor_node(set, set.root, key, value_out);
}

recursive fn veb_successor_node(set: VanEmdeBoasSet&, node: i64, key: u64, value_out: u64&) -> bool {
    if set.nodes[node].count == 0 || key >= set.nodes[node].max { return false; }
    if key < set.nodes[node].min { value_out = set.nodes[node].min; return true; }
    if set.nodes[node].bits <= VEB_BASE_BITS {
        var found = false;
        for position in 64 {
            let candidate = position as! u64;
            if !found && candidate > key && set.nodes[node].bitmap & ((1 as! u64) << candidate) != 0 {
                value_out = candidate;
                found = true;
            }
        }
        return found;
    }

    let low_bits = set.nodes[node].bits / 2;
    let low_mask = ((1 as! u64) << low_bits) - 1;
    let high = key >> low_bits;
    let low = key & low_mask;
    let child = set.cluster_slots[set.nodes[node].cluster_start + (high as! i64)];
    if child >= 0 && set.nodes[child].count > 0 && low < set.nodes[child].max {
        var next_low: u64 = 0;
        if veb_successor_node(set, child, low, next_low) {
            value_out = (high << low_bits) | next_low;
            return true;
        }
    }
    let summary = set.nodes[node].summary;
    var next_high: u64 = 0;
    if !veb_successor_node(set, summary, high, next_high) {
        value_out = set.nodes[node].max;
        return true;
    }
    let next_cluster = set.cluster_slots[set.nodes[node].cluster_start + (next_high as! i64)];
    value_out = (next_high << low_bits) | set.nodes[next_cluster].min;
    return true;
}

fn veb_successor(set: VanEmdeBoasSet&, key: u64, value_out: u64&) -> bool {
    if set.root < 0 || set.nodes[set.root].count == 0 || key >> set.bits != 0 { return false; }
    return veb_successor_node(set, set.root, key, value_out);
}

recursive fn veb_verify_node(set: VanEmdeBoasSet&, node: i64) -> bool {
    let width = set.nodes[node].bits;
    if width <= VEB_BASE_BITS {
        var bitmap_count: u64 = 0;
        var first: u64 = 0;
        var last: u64 = 0;
        var found = false;
        for position in 64 {
            if set.nodes[node].bitmap & ((1 as! u64) << position) != 0 {
                bitmap_count += 1;
                if !found { first = position as! u64; found = true; }
                last = position as! u64;
            }
        }
        if bitmap_count != set.nodes[node].count { return false; }
        if bitmap_count == 0 { return set.nodes[node].min == 0 && set.nodes[node].max == 0; }
        return set.nodes[node].min == first && set.nodes[node].max == last;
    }

    let summary = set.nodes[node].summary;
    if !veb_verify_node(set, summary) { return false; }
    let low_bits = width / 2;
    var total: u64 = 1;
    var active: u64 = 0;
    var maximum: u64 = 0;
    for high in set.nodes[node].cluster_count {
        let child = set.cluster_slots[set.nodes[node].cluster_start + high];
        if child < 0 { continue; }
        if !veb_verify_node(set, child) { return false; }
        if set.nodes[child].count == 0 {
            if veb_contains_node(set, summary, high as! u64) { return false; }
            continue;
        }
        if !veb_contains_node(set, summary, high as! u64) { return false; }
        active += 1;
        total += set.nodes[child].count;
        let cluster_max = ((high as! u64) << low_bits) | set.nodes[child].max;
        let cluster_min = ((high as! u64) << low_bits) | set.nodes[child].min;
        if cluster_min <= set.nodes[node].min { return false; }
        if cluster_max > maximum { maximum = cluster_max; }
    }
    if active != set.nodes[summary].count { return false; }
    if set.nodes[node].count == 0 {
        return total == 1 && active == 0 && set.nodes[node].min == 0 && set.nodes[node].max == 0;
    }
    if total != set.nodes[node].count { return false; }
    if set.nodes[node].count == 1 {
        return active == 0 && set.nodes[node].min == set.nodes[node].max;
    }
    return set.nodes[node].max == maximum;
}

fn veb_check_edges(width: i64) {
    var set = VanEmdeBoasSet {};
    assert(veb_init(set, width));
    let maximum = ((1 as! u64) << width) - 1;
    let values: u64[4] = [maximum, 0, maximum / 2, 1];
    for index in values.len {
        let key = values[index];
        let existed = veb_contains(set, key);
        assert(veb_insert(set, key) == !existed);
        assert(!veb_insert(set, key));
    }
    var result: u64 = 0;
    assert(veb_min(set, result) && result == 0);
    assert(veb_max(set, result) && result == maximum);
    assert(veb_predecessor(set, maximum + 1, result) && result == maximum);
    assert(!veb_successor(set, maximum, result));
    assert(veb_verify_node(set, set.root));
    for index in values.len {
        if veb_contains(set, values[index]) { assert(veb_delete(set, values[index])); }
    }
    assert(veb_len(set) == 0);
    assert(veb_insert(set, maximum) && veb_insert(set, 0));
    assert(veb_verify_node(set, set.root));
}

fn veb_next_random(state: u64&) -> u64 {
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return state;
}

fn main() {
    var invalid_low = VanEmdeBoasSet {};
    var invalid_high = VanEmdeBoasSet {};
    assert(!veb_init(invalid_low, 0));
    assert(!veb_init(invalid_high, VEB_MAX_BITS + 1));
    veb_check_edges(1);
    veb_check_edges(6);
    veb_check_edges(7);
    veb_check_edges(12);
    veb_check_edges(13);
    veb_check_edges(20);

    var set = VanEmdeBoasSet {};
    assert(veb_init(set, 12));
    var present: bool[4096] = [false; 4096];
    var expected_count: i64 = 0;
    var state: u64 = 88172645463325252;
    for step in 5000 {
        let random = veb_next_random(state);
        let key = random & 4095;
        let index = key as! i64;
        if random % 3 != 0 {
            let expected_insert = !present[index];
            assert(veb_insert(set, key) == expected_insert);
            if expected_insert { present[index] = true; expected_count += 1; }
        } else {
            let expected_delete = present[index];
            assert(veb_delete(set, key) == expected_delete);
            if expected_delete { present[index] = false; expected_count -= 1; }
        }
        if step % 83 == 0 || step == 4999 {
            assert(veb_len(set) == expected_count as! u64);
            assert(veb_verify_node(set, set.root));
            var expected_min: i64 = -1;
            var expected_max: i64 = -1;
            for candidate in 4096 {
                if present[candidate] {
                    if expected_min < 0 { expected_min = candidate; }
                    expected_max = candidate;
                }
            }
            var result: u64 = 0;
            assert(veb_min(set, result) == (expected_min >= 0));
            if expected_min >= 0 { assert(result == expected_min as! u64); }
            assert(veb_max(set, result) == (expected_max >= 0));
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
                let query_key = query as! u64;
                let has_pred = veb_predecessor(set, query_key, result);
                assert(has_pred == (expected_pred >= 0));
                if expected_pred >= 0 { assert(result == expected_pred as! u64); }
                let has_succ = veb_successor(set, query_key, result);
                assert(has_succ == (expected_succ >= 0));
                if expected_succ >= 0 { assert(result == expected_succ as! u64); }
            }
        }
    }
    print("Goose van Emde Boas set: ok");
}
