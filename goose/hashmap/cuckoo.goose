import std;

struct CuckooSlot<K, V> { key: K, value: V, hash1: u64, hash2: u64, used: bool }
root struct CuckooMap<K, V> {
    length: i64 = 0,
    occupied: i64 = 0,
    table1: CuckooSlot<K, V>[>..] = [],
    table2: CuckooSlot<K, V>[>..] = [],
    stash: CuckooSlot<K, V>[>..] = [],
}

fn cuckoo_init<K, V>(map: CuckooMap<K, V>&) {
    map.length = 0;
    map.occupied = 0;
    map.table1 = [];
    map.table2 = [];
    map.stash = [];
    for _ in 8 {
        map.table1.push(default<CuckooSlot<K, V>>());
        map.table2.push(default<CuckooSlot<K, V>>());
    }
}

fn cuckoo_len<K, V>(map: CuckooMap<K, V>&) -> i64 { return map.length; }
fn cuckoo_capacity<K, V>(map: CuckooMap<K, V>&) -> i64 { return map.table1.len + map.table2.len; }

fn cuckoo_insert<K, V>(map: CuckooMap<K, V>&, entry: CuckooSlot<K, V>, spill: CuckooSlot<K, V>&) -> bool {
    var current = entry;
    var which = 0;
    var index = (current.hash1 % (map.table1.len as! u64)) as! i64;
    var kicks = 0;
    while kicks < map.table1.len * 2 {
        if which == 0 {
            if !map.table1[index].used {
                map.table1[index] .= current;
                return true;
            }
            let displaced = map.table1[index];
            map.table1[index] .= current;
            current = displaced;
            which = 1;
            index = (current.hash2 % (map.table2.len as! u64)) as! i64;
        } else {
            if !map.table2[index].used {
                map.table2[index] .= current;
                return true;
            }
            let displaced = map.table2[index];
            map.table2[index] .= current;
            current = displaced;
            which = 0;
            index = (current.hash1 % (map.table1.len as! u64)) as! i64;
        }
        kicks += 1;
    }
    spill = current;
    return false;
}

fn cuckoo_resize<K, V>(map: CuckooMap<K, V>&, bucket_count: i64) {
    let old1 = copy(map.table1);
    let old2 = copy(map.table2);
    let old_stash = copy(map.stash);
    while map.table1.len > 0 { map.table1.pop(); }
    while map.table2.len > 0 { map.table2.pop(); }
    while map.stash.len > 0 { map.stash.pop(); }
    for _ in bucket_count {
        map.table1.push(default<CuckooSlot<K, V>>());
        map.table2.push(default<CuckooSlot<K, V>>());
    }
    map.occupied = 0;
    for entry in old1 {
        if entry.used {
            var spill = default<CuckooSlot<K, V>>();
            if cuckoo_insert(map, entry, spill) { map.occupied += 1; }
            else { map.stash.push(spill); }
        }
    }
    for entry in old2 {
        if entry.used {
            var spill = default<CuckooSlot<K, V>>();
            if cuckoo_insert(map, entry, spill) { map.occupied += 1; }
            else { map.stash.push(spill); }
        }
    }
    for entry in old_stash {
        var spill = default<CuckooSlot<K, V>>();
        if cuckoo_insert(map, entry, spill) { map.occupied += 1; }
        else { map.stash.push(spill); }
    }
}

fn cuckoo_restore_stash<K, V>(map: CuckooMap<K, V>&) {
    var index = 0;
    while index < map.stash.len {
        let entry = map.stash[index];
        var spill = default<CuckooSlot<K, V>>();
        if cuckoo_insert(map, entry, spill) {
            map.occupied += 1;
            let last = map.stash.len - 1;
            map.stash[index] .= map.stash[last];
            map.stash.pop();
        } else {
            map.stash[index] .= spill;
            index += 1;
        }
    }
}

fn cuckoo_get<K, V, H1: fn(K) -> u64, H2: fn(K) -> u64, E: fn(K, K) -> bool>(map: CuckooMap<K, V>&, key: K, value: V&) -> bool {
    let hash1 = H1(key);
    let hash2 = H2(key);
    let index1 = (hash1 % (map.table1.len as! u64)) as! i64;
    let index2 = (hash2 % (map.table2.len as! u64)) as! i64;
    let first = map.table1[index1];
    if first.used && first.hash1 == hash1 && first.hash2 == hash2 && E(first.key, key) {
        value = first.value;
        return true;
    }
    let second = map.table2[index2];
    if second.used && second.hash1 == hash1 && second.hash2 == hash2 && E(second.key, key) {
        value = second.value;
        return true;
    }
    for index in map.stash.len {
        let entry = map.stash[index];
        if entry.hash1 == hash1 && entry.hash2 == hash2 && E(entry.key, key) {
            value = entry.value;
            return true;
        }
    }
    return false;
}

fn cuckoo_set<K, V, H1: fn(K) -> u64, H2: fn(K) -> u64, E: fn(K, K) -> bool>(map: CuckooMap<K, V>&, key: K, value: V) -> bool {
    let hash1 = H1(key);
    let hash2 = H2(key);
    let index1 = (hash1 % (map.table1.len as! u64)) as! i64;
    let index2 = (hash2 % (map.table2.len as! u64)) as! i64;
    if map.table1[index1].used && map.table1[index1].hash1 == hash1 && map.table1[index1].hash2 == hash2 && E(map.table1[index1].key, key) {
        map.table1[index1].value = value;
        return true;
    }
    if map.table2[index2].used && map.table2[index2].hash1 == hash1 && map.table2[index2].hash2 == hash2 && E(map.table2[index2].key, key) {
        map.table2[index2].value = value;
        return true;
    }
    for index in map.stash.len {
        if map.stash[index].hash1 == hash1 && map.stash[index].hash2 == hash2 && E(map.stash[index].key, key) {
            map.stash[index].value = value;
            return true;
        }
    }
    if (map.occupied + 1) * 10 > (map.table1.len + map.table2.len) * 4 {
        cuckoo_resize(map, map.table1.len * 2);
    }
    let candidate = CuckooSlot<K, V> { key: key, value: value, hash1: hash1, hash2: hash2, used: true };
    var spill = default<CuckooSlot<K, V>>();
    if cuckoo_insert(map, candidate, spill) { map.occupied += 1; }
    else { map.stash.push(spill); }
    map.length += 1;
    return false;
}

fn cuckoo_delete<K, V, H1: fn(K) -> u64, H2: fn(K) -> u64, E: fn(K, K) -> bool>(map: CuckooMap<K, V>&, key: K) -> bool {
    let hash1 = H1(key);
    let hash2 = H2(key);
    let index1 = (hash1 % (map.table1.len as! u64)) as! i64;
    let index2 = (hash2 % (map.table2.len as! u64)) as! i64;
    if map.table1[index1].used && map.table1[index1].hash1 == hash1 && map.table1[index1].hash2 == hash2 && E(map.table1[index1].key, key) {
        map.table1[index1] = default<CuckooSlot<K, V>>();
        map.occupied -= 1;
        map.length -= 1;
        cuckoo_restore_stash(map);
        return true;
    }
    if map.table2[index2].used && map.table2[index2].hash1 == hash1 && map.table2[index2].hash2 == hash2 && E(map.table2[index2].key, key) {
        map.table2[index2] = default<CuckooSlot<K, V>>();
        map.occupied -= 1;
        map.length -= 1;
        cuckoo_restore_stash(map);
        return true;
    }
    for index in map.stash.len {
        if map.stash[index].hash1 == hash1 && map.stash[index].hash2 == hash2 && E(map.stash[index].key, key) {
            let last = map.stash.len - 1;
            map.stash[index] .= map.stash[last];
            map.stash.pop();
            map.length -= 1;
            return true;
        }
    }
    return false;
}

fn cuckoo_clear<K, V>(map: CuckooMap<K, V>&) {
    for index in map.table1.len { map.table1[index] = default<CuckooSlot<K, V>>(); }
    for index in map.table2.len { map.table2[index] = default<CuckooSlot<K, V>>(); }
    while map.stash.len > 0 { map.stash.pop(); }
    map.length = 0;
    map.occupied = 0;
}

fn hash_cuckoo_1(key: i64) -> u64 {
    var value = key as! u64;
    value ^= value >> 30;
    value ^= value << 17;
    value ^= value >> 23;
    value ^= value << 9;
    return value;
}

fn hash_cuckoo_2(key: i64) -> u64 {
    var value = (key as! u64) ^ 0x9e3779b97f4a7c15;
    value ^= value >> 27;
    value ^= value << 21;
    value ^= value >> 19;
    value ^= value << 13;
    return value;
}

fn hash_cuckoo_collision(_: i64) -> u64 { return 5; }
fn equal_cuckoo_i64(a: i64, b: i64) -> bool { return a == b; }

fn verify_cuckoo<K, V, H1: fn(K) -> u64, H2: fn(K) -> u64, E: fn(K, K) -> bool>(map: CuckooMap<K, V>&) {
    var occupied = 0;
    for index in map.table1.len {
        let entry = map.table1[index];
        if entry.used {
            occupied += 1;
            assert((entry.hash1 % (map.table1.len as! u64)) as! i64 == index);
            var value = default<V>();
            assert(cuckoo_get(map, entry.key, value, H1, H2, E));
        }
    }
    for index in map.table2.len {
        let entry = map.table2[index];
        if entry.used {
            occupied += 1;
            assert((entry.hash2 % (map.table2.len as! u64)) as! i64 == index);
            var value = default<V>();
            assert(cuckoo_get(map, entry.key, value, H1, H2, E));
        }
    }
    for index in map.stash.len {
        var value = default<V>();
        assert(cuckoo_get(map, map.stash[index].key, value, H1, H2, E));
    }
    assert(occupied == map.occupied);
    assert(occupied + map.stash.len == map.length);
}

fn main() {
    var map = CuckooMap<i64, i64> {};
    cuckoo_init(map);
    for key in -100..100 { assert(!cuckoo_set(map, key, key * 13, hash_cuckoo_1, hash_cuckoo_2, equal_cuckoo_i64)); }
    assert(cuckoo_len(map) == 200 && cuckoo_capacity(map) >= 256);
    for key in -100..100 {
        var value = 0;
        assert(cuckoo_get(map, key, value, hash_cuckoo_1, hash_cuckoo_2, equal_cuckoo_i64) && value == key * 13);
    }
    assert(cuckoo_set(map, 17, 999, hash_cuckoo_1, hash_cuckoo_2, equal_cuckoo_i64));
    for key in -100..100 {
        if key % 2 == 0 { assert(cuckoo_delete(map, key, hash_cuckoo_1, hash_cuckoo_2, equal_cuckoo_i64)); }
    }
    assert(!cuckoo_delete(map, 500, hash_cuckoo_1, hash_cuckoo_2, equal_cuckoo_i64));
    assert(cuckoo_len(map) == 100);
    var replaced = 0;
    assert(cuckoo_get(map, 17, replaced, hash_cuckoo_1, hash_cuckoo_2, equal_cuckoo_i64) && replaced == 999);
    verify_cuckoo(map, hash_cuckoo_1, hash_cuckoo_2, equal_cuckoo_i64);

    var random_map = CuckooMap<i64, i64> {};
    cuckoo_init(random_map);
    var present: bool[>..] = [];
    var expected: i64[>..] = [];
    for _ in 200 { present.push(false); expected.push(0); }
    for step in 1000 {
        let index = (step * 37 + 13) % 200;
        let key = index - 100;
        if step % 3 == 0 {
            assert(cuckoo_delete(random_map, key, hash_cuckoo_1, hash_cuckoo_2, equal_cuckoo_i64) == present[index]);
            present[index] = false;
        } else {
            let value = step * 19 - index;
            assert(cuckoo_set(random_map, key, value, hash_cuckoo_1, hash_cuckoo_2, equal_cuckoo_i64) == present[index]);
            present[index] = true;
            expected[index] = value;
        }
        for check in 200 {
            var value = 0;
            let found = cuckoo_get(random_map, check - 100, value, hash_cuckoo_1, hash_cuckoo_2, equal_cuckoo_i64);
            assert(found == present[check]);
            if found { assert(value == expected[check]); }
        }
        verify_cuckoo(random_map, hash_cuckoo_1, hash_cuckoo_2, equal_cuckoo_i64);
    }

    var collisions = CuckooMap<i64, i64> {};
    cuckoo_init(collisions);
    for key in 40 { assert(!cuckoo_set(collisions, key, key * 7, hash_cuckoo_collision, hash_cuckoo_collision, equal_cuckoo_i64)); }
    assert(cuckoo_capacity(collisions) == 16 && collisions.stash.len == 38);
    for key in 40 {
        var value = 0;
        assert(cuckoo_get(collisions, key, value, hash_cuckoo_collision, hash_cuckoo_collision, equal_cuckoo_i64) && value == key * 7);
    }
    assert(cuckoo_set(collisions, 17, -17, hash_cuckoo_collision, hash_cuckoo_collision, equal_cuckoo_i64));
    assert(cuckoo_delete(collisions, 17, hash_cuckoo_collision, hash_cuckoo_collision, equal_cuckoo_i64));
    assert(!cuckoo_delete(collisions, 17, hash_cuckoo_collision, hash_cuckoo_collision, equal_cuckoo_i64));
    assert(cuckoo_delete(collisions, 0, hash_cuckoo_collision, hash_cuckoo_collision, equal_cuckoo_i64));
    assert(collisions.occupied == 2 && collisions.stash.len == 36 && collisions.length == 38);
    verify_cuckoo(collisions, hash_cuckoo_collision, hash_cuckoo_collision, equal_cuckoo_i64);
    let before = cuckoo_capacity(collisions);
    cuckoo_clear(collisions);
    assert(cuckoo_len(collisions) == 0 && cuckoo_capacity(collisions) == before && collisions.stash.len == 0);
    print("Goose generic two-choice cuckoo map: ok");
}
