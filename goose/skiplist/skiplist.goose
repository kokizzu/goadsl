import std;

const MAX_LEVEL = 16;

struct SkipNode<K, V> { key: K, value: V, next: i64[16] }
root struct SkipList<K, V> {
    size: i64 = 0,
    level: i64 = 1,
    rng: u64 = 11400714819323198485,
    heads: i64[16] = [0; 16],
    nodes: SkipNode<K, V>[>..] = [],
}

fn skip_next<K, V>(list: SkipList<K, V>&, current: i64, level: i64) -> i64 {
    if current < 0 { return list.heads[level] - 1; }
    return list.nodes[current].next[level] - 1;
}

fn skip_random_level<K, V>(list: SkipList<K, V>&) -> i64 {
    list.rng ^= list.rng << 13;
    list.rng ^= list.rng >> 7;
    list.rng ^= list.rng << 17;
    var height = 1;
    while height < MAX_LEVEL && list.rng & 3 == 0 {
        height += 1;
        list.rng ^= list.rng << 13;
        list.rng ^= list.rng >> 7;
        list.rng ^= list.rng << 17;
    }
    return height;
}

fn skip_find<K, V, F: fn(K, K) -> bool>(list: SkipList<K, V>&, key: K) -> i64 {
    var current = -1;
    var level = list.level - 1;
    while level >= 0 {
        var next = skip_next(list, current, level);
        while next >= 0 && F(list.nodes[next].key, key) {
            current = next;
            next = skip_next(list, current, level);
        }
        level -= 1;
    }
    let candidate = skip_next(list, current, 0);
    if candidate >= 0 && !F(key, list.nodes[candidate].key) { return candidate; }
    return -1;
}

fn skip_set<K, V, F: fn(K, K) -> bool>(list: SkipList<K, V>&, key: K, value: V) -> bool {
    var update: i64[16] = [-1; 16];
    var current = -1;
    var level = list.level - 1;
    while level >= 0 {
        var next = skip_next(list, current, level);
        while next >= 0 && F(list.nodes[next].key, key) {
            current = next;
            next = skip_next(list, current, level);
        }
        update[level] = current;
        level -= 1;
    }
    let candidate = skip_next(list, update[0], 0);
    if candidate >= 0 && !F(key, list.nodes[candidate].key) {
        list.nodes[candidate].value = value;
        return true;
    }
    let height = skip_random_level(list);
    if height > list.level {
        for i in list.level..height { update[i] = -1; }
        list.level = height;
    }
    list.nodes.push(SkipNode<K, V> { key: key, value: value, next: [0; 16] });
    let added = list.nodes.len - 1;
    for i in height {
        let successor = if update[i] < 0 { list.heads[i] } else { list.nodes[update[i]].next[i] };
        list.nodes[added].next[i] = successor;
        if update[i] < 0 { list.heads[i] = added + 1; }
        else { list.nodes[update[i]].next[i] = added + 1; }
    }
    list.size += 1;
    return false;
}

fn skip_delete<K, V, F: fn(K, K) -> bool>(list: SkipList<K, V>&, key: K) -> bool {
    var update: i64[16] = [-1; 16];
    var current = -1;
    var level = list.level - 1;
    while level >= 0 {
        var next = skip_next(list, current, level);
        while next >= 0 && F(list.nodes[next].key, key) {
            current = next;
            next = skip_next(list, current, level);
        }
        update[level] = current;
        level -= 1;
    }
    let target = skip_next(list, update[0], 0);
    if target < 0 || F(key, list.nodes[target].key) { return false; }
    for i in list.level {
        let successor = list.nodes[target].next[i];
        if update[i] < 0 { list.heads[i] = successor; }
        else if list.nodes[update[i]].next[i] == target + 1 { list.nodes[update[i]].next[i] = successor; }
    }
    list.size -= 1;
    while list.level > 1 && list.heads[list.level - 1] == 0 { list.level -= 1; }
    return true;
}

fn skip_keys<K, V>(list: SkipList<K, V>&) -> K[>..] {
    var keys: K[>..] = [];
    var node = list.heads[0] - 1;
    while node >= 0 { keys.push(list.nodes[node].key); node = list.nodes[node].next[0] - 1; }
    return keys;
}

fn less_i64(a: i64, b: i64) -> bool { a < b }

fn main() {
    var list = SkipList<i64, i64> {};
    for key in [5, 3, 7, 1, 4, 6, 8] { assert(!skip_set(list, key, key * 10, less_i64)); }
    assert(list.size == 7);
    assert(skip_set(list, 4, 444, less_i64));
    let found = skip_find(list, 4, less_i64);
    assert(found >= 0 && list.nodes[found].value == 444);
    assert(skip_delete(list, 5, less_i64));
    assert(!skip_delete(list, 5, less_i64));
    let keys = skip_keys(list);
    assert(keys.len == 6);
    assert(keys[0] == 1 && keys[1] == 3 && keys[2] == 4);
    assert(keys[3] == 6 && keys[4] == 7 && keys[5] == 8);
    print("Goose generic skip list: ok");
}
