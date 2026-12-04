import std;

const BINARY_XOR_TRIE_MAX_U64: u64 = 18446744073709551615;

struct BinaryXORNode { children: i64[2], count: u64, next_free: i64 }
root struct BinaryXORTrie {
    bits: i64 = 0,
    free_head: i64 = -1,
    nodes: BinaryXORNode[>..] = [],
}

fn binary_xor_trie_init(trie: BinaryXORTrie&, bits: i64) -> bool {
    if bits < 1 || bits > 64 { return false; }
    var nodes: BinaryXORNode[>..] = [];
    nodes.push(BinaryXORNode { children: [-1, -1], count: 0, next_free: -1 });
    trie.bits = bits;
    trie.free_head = -1;
    trie.nodes = copy(nodes);
    return true;
}

fn binary_xor_valid(trie: BinaryXORTrie&, value: u64) -> bool {
    if trie.bits == 64 { return true; }
    if trie.bits <= 0 { return false; }
    return value >> trie.bits == 0;
}

fn binary_xor_allocate(trie: BinaryXORTrie&) -> i64 {
    if trie.free_head >= 0 {
        let index = trie.free_head;
        trie.free_head = trie.nodes[index].next_free;
        trie.nodes[index] = BinaryXORNode { children: [-1, -1], count: 0, next_free: -1 };
        return index;
    }
    trie.nodes.push(BinaryXORNode { children: [-1, -1], count: 0, next_free: -1 });
    return trie.nodes.len - 1;
}

fn binary_xor_insert(trie: BinaryXORTrie&, value: u64) -> bool {
    if trie.bits <= 0 || trie.nodes.len == 0 || !binary_xor_valid(trie, value) || trie.nodes[0].count == BINARY_XOR_TRIE_MAX_U64 { return false; }
    trie.nodes[0].count += 1;
    var node: i64 = 0;
    var shift = trie.bits - 1;
    while shift >= 0 {
        let branch = ((value >> shift) & 1) as! i64;
        var child = trie.nodes[node].children[branch];
        if child < 0 {
            child = binary_xor_allocate(trie);
            trie.nodes[node].children[branch] = child;
        }
        node = child;
        trie.nodes[node].count += 1;
        shift -= 1;
    }
    return true;
}

fn binary_xor_remove(trie: BinaryXORTrie&, value: u64) -> bool {
    if trie.bits <= 0 || trie.nodes.len == 0 || !binary_xor_valid(trie, value) { return false; }
    var path: i64[>..] = [];
    var branches: i64[>..] = [];
    path.push(0);
    var node: i64 = 0;
    var shift = trie.bits - 1;
    while shift >= 0 {
        let branch = ((value >> shift) & 1) as! i64;
        let child = trie.nodes[node].children[branch];
        if child < 0 { return false; }
        branches.push(branch);
        path.push(child);
        node = child;
        shift -= 1;
    }
    if trie.nodes[node].count == 0 { return false; }
    for index in path.len { trie.nodes[path[index]].count -= 1; }
    var depth = trie.bits;
    while depth > 0 {
        let child = path[depth];
        if trie.nodes[child].count != 0 { break; }
        let parent = path[depth - 1];
        trie.nodes[parent].children[branches[depth - 1]] = -1;
        trie.nodes[child] = BinaryXORNode { children: [-1, -1], count: 0, next_free: trie.free_head };
        trie.free_head = child;
        depth -= 1;
    }
    return true;
}

fn binary_xor_count(trie: BinaryXORTrie&, value: u64) -> u64 {
    if trie.bits <= 0 || trie.nodes.len == 0 || !binary_xor_valid(trie, value) { return 0; }
    var node: i64 = 0;
    var shift = trie.bits - 1;
    while shift >= 0 {
        let branch = ((value >> shift) & 1) as! i64;
        node = trie.nodes[node].children[branch];
        if node < 0 { return 0; }
        shift -= 1;
    }
    return trie.nodes[node].count;
}

fn binary_xor_best(trie: BinaryXORTrie&, query: u64, maximize: bool, value_out: u64&, xor_out: u64&) -> bool {
    if trie.bits <= 0 || trie.nodes.len == 0 || !binary_xor_valid(trie, query) || trie.nodes[0].count == 0 { return false; }
    var value: u64 = 0;
    var node: i64 = 0;
    var shift = trie.bits - 1;
    while shift >= 0 {
        let query_bit = ((query >> shift) & 1) as! i64;
        var branch = query_bit;
        if maximize { branch ^= 1; }
        var child = trie.nodes[node].children[branch];
        if child < 0 || trie.nodes[child].count == 0 {
            branch ^= 1;
            child = trie.nodes[node].children[branch];
        }
        if child < 0 || trie.nodes[child].count == 0 { return false; }
        if branch == 1 { value |= (1 as! u64) << shift; }
        node = child;
        shift -= 1;
    }
    value_out = value;
    xor_out = value ^ query;
    return true;
}

fn binary_xor_min_xor(trie: BinaryXORTrie&, query: u64, value_out: u64&, xor_out: u64&) -> bool {
    return binary_xor_best(trie, query, false, value_out, xor_out);
}

fn binary_xor_max_xor(trie: BinaryXORTrie&, query: u64, value_out: u64&, xor_out: u64&) -> bool {
    return binary_xor_best(trie, query, true, value_out, xor_out);
}

fn binary_xor_kth(trie: BinaryXORTrie&, rank: u64, value_out: u64&) -> bool {
    if trie.bits <= 0 || trie.nodes.len == 0 || rank >= trie.nodes[0].count { return false; }
    var remaining = rank;
    var value: u64 = 0;
    var node: i64 = 0;
    var shift = trie.bits - 1;
    while shift >= 0 {
        let zero = trie.nodes[node].children[0];
        var zero_count: u64 = 0;
        if zero >= 0 { zero_count = trie.nodes[zero].count; }
        if remaining < zero_count {
            node = zero;
        } else {
            remaining -= zero_count;
            node = trie.nodes[node].children[1];
            if node < 0 { return false; }
            value |= (1 as! u64) << shift;
        }
        shift -= 1;
    }
    value_out = value;
    return true;
}

fn binary_xor_len(trie: BinaryXORTrie&) -> u64 {
    if trie.nodes.len == 0 { return 0; }
    return trie.nodes[0].count;
}

fn binary_xor_bit_width(trie: BinaryXORTrie&) -> i64 { return trie.bits; }

fn binary_xor_clear(trie: BinaryXORTrie&) {
    if trie.bits <= 0 { return; }
    while trie.nodes.len > 1 { trie.nodes.pop(); }
    trie.nodes[0] = BinaryXORNode { children: [-1, -1], count: 0, next_free: -1 };
    trie.free_head = -1;
}

fn binary_xor_brute(values: u64[:], query: u64, maximize: bool, value_out: u64&, xor_out: u64&) -> bool {
    if values.len == 0 { return false; }
    var best_value = values[0];
    var best_xor = values[0] ^ query;
    for index in 1 .. values.len {
        let candidate = values[index];
        let candidate_xor = candidate ^ query;
        if (maximize && candidate_xor > best_xor) || (!maximize && candidate_xor < best_xor) || (candidate_xor == best_xor && candidate < best_value) {
            best_value = candidate;
            best_xor = candidate_xor;
        }
    }
    value_out = best_value;
    xor_out = best_xor;
    return true;
}

fn binary_xor_test_random(state: u64&) -> u64 {
    state += 0x9e3779b97f4a7c15;
    var value = state;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn main() {
    var trie = BinaryXORTrie {};
    assert(binary_xor_trie_init(trie, 8));
    let values: u64[6] = [0, 3, 3, 7, 128, 255];
    for value in values { assert(binary_xor_insert(trie, value)); }
    assert(binary_xor_len(trie) == 6 && binary_xor_count(trie, 3) == 2);
    assert(binary_xor_bit_width(trie) == 8);
    let ordered: u64[6] = [0, 3, 3, 7, 128, 255];
    for index in 6 {
        var value: u64 = 0;
        assert(binary_xor_kth(trie, index as! u64, value) && value == ordered[index]);
    }
    var invalid_rank: u64 = 0;
    assert(!binary_xor_kth(trie, binary_xor_len(trie), invalid_rank));
    let queries: u64[4] = [0, 1, 42, 255];
    for query in queries {
        var want_value: u64 = 0;
        var want_xor: u64 = 0;
        var got_value: u64 = 0;
        var got_xor: u64 = 0;
        assert(binary_xor_brute(values, query, false, want_value, want_xor));
        assert(binary_xor_min_xor(trie, query, got_value, got_xor));
        assert(got_value == want_value && got_xor == want_xor);
        assert(binary_xor_brute(values, query, true, want_value, want_xor));
        assert(binary_xor_max_xor(trie, query, got_value, got_xor));
        assert(got_value == want_value && got_xor == want_xor);
    }
    assert(!binary_xor_insert(trie, 256));
    assert(binary_xor_count(trie, 256) == 0);
    assert(binary_xor_remove(trie, 3) && binary_xor_count(trie, 3) == 1);
    assert(binary_xor_remove(trie, 3) && binary_xor_count(trie, 3) == 0);
    assert(!binary_xor_remove(trie, 3));

    var model_trie = BinaryXORTrie {};
    assert(binary_xor_trie_init(model_trie, 8));
    var model: u64[256] = [0; 256];
    var random: u64 = 120424;
    var total: u64 = 0;
    for step in 3000 {
        let value = (binary_xor_test_random(random) % 256) as! i64;
        if binary_xor_test_random(random) % 3 != 0 {
            assert(binary_xor_insert(model_trie, value as! u64));
            model[value] += 1;
            total += 1;
        } else if model[value] == 0 {
            assert(!binary_xor_remove(model_trie, value as! u64));
        } else {
            assert(binary_xor_remove(model_trie, value as! u64));
            model[value] -= 1;
            total -= 1;
        }
        if step % 25 == 0 {
            assert(binary_xor_len(model_trie) == total);
            for item in 256 { assert(binary_xor_count(model_trie, item as! u64) == model[item]); }
            if total > 0 {
                var expected_min_value: u64 = 0;
                var expected_min_xor: u64 = 0;
                var expected_max_value: u64 = 0;
                var expected_max_xor: u64 = 0;
                var found = false;
                let query = binary_xor_test_random(random) % 256;
                for item in 256 {
                    if model[item] == 0 { continue; }
                    let candidate_xor = (item as! u64) ^ query;
                    if !found || candidate_xor < expected_min_xor || (candidate_xor == expected_min_xor && (item as! u64) < expected_min_value) {
                        expected_min_value = item as! u64;
                        expected_min_xor = candidate_xor;
                    }
                    if !found || candidate_xor > expected_max_xor || (candidate_xor == expected_max_xor && (item as! u64) < expected_max_value) {
                        expected_max_value = item as! u64;
                        expected_max_xor = candidate_xor;
                    }
                    found = true;
                }
                var actual_value: u64 = 0;
                var actual_xor: u64 = 0;
                assert(binary_xor_min_xor(model_trie, query, actual_value, actual_xor));
                assert(actual_value == expected_min_value && actual_xor == expected_min_xor);
                assert(binary_xor_max_xor(model_trie, query, actual_value, actual_xor));
                assert(actual_value == expected_max_value && actual_xor == expected_max_xor);
            }
        }
    }

    var wide = BinaryXORTrie {};
    assert(binary_xor_trie_init(wide, 64));
    let wide_values: u64[4] = [0, 1, 9223372036854775808, 18446744073709551615];
    for value in wide_values { assert(binary_xor_insert(wide, value)); }
    for query in wide_values {
        var want_value: u64 = 0;
        var want_xor: u64 = 0;
        var got_value: u64 = 0;
        var got_xor: u64 = 0;
        assert(binary_xor_brute(wide_values, query, true, want_value, want_xor));
        assert(binary_xor_max_xor(wide, query, got_value, got_xor));
        assert(got_value == want_value && got_xor == want_xor);
    }

    var churn = BinaryXORTrie {};
    assert(binary_xor_trie_init(churn, 16));
    for value in 1000 {
        assert(binary_xor_insert(churn, value as! u64));
        assert(binary_xor_remove(churn, value as! u64));
        assert(binary_xor_len(churn) == 0 && churn.nodes.len <= 17);
    }
    binary_xor_clear(trie);
    assert(binary_xor_len(trie) == 0 && trie.nodes.len == 1);
    assert(!binary_xor_trie_init(wide, 0) && binary_xor_bit_width(wide) == 64);
    print("Goose binary XOR trie multiset, xor, and rank queries: ok");
}
