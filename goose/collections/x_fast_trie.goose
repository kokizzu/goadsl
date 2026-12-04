import std;
import .x_fast_core;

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
