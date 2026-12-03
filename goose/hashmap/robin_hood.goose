import std;

struct RobinHoodSlot<K, V> { key: K, value: V, hash: u64, distance: i64, used: bool }
struct RobinHoodMap<K, V> { length: i64, slots: RobinHoodSlot<K, V>[>..] }

fn new_robin_hood_map<K, V>() -> RobinHoodMap<K, V> {
    var map = RobinHoodMap<K, V> { length: 0, slots: [] };
    for _ in 8 { map.slots.push(default<RobinHoodSlot<K, V>>()); }
    return map;
}

fn robin_hood_len<K, V>(map: RobinHoodMap<K, V>&) -> i64 { return map.length; }
fn robin_hood_capacity<K, V>(map: RobinHoodMap<K, V>&) -> i64 { return map.slots.len; }

fn robin_hood_home(hash: u64, capacity: i64) -> i64 {
    return (hash % (capacity as! u64)) as! i64;
}

fn robin_hood_find<K, V, E: fn(K, K) -> bool>(map: RobinHoodMap<K, V>&, key: K, hash: u64) -> i64 {
    let mask = map.slots.len - 1;
    var index = robin_hood_home(hash, map.slots.len);
    var distance = 0;
    while map.slots[index].used && map.slots[index].distance >= distance {
        if map.slots[index].hash == hash && E(map.slots[index].key, key) { return index; }
        index = (index + 1) & mask;
        distance += 1;
    }
    return -1;
}

fn robin_hood_insert_slot<K, V>(map: RobinHoodMap<K, V>&, candidate: RobinHoodSlot<K, V>) {
    let mask = map.slots.len - 1;
    var index = robin_hood_home(candidate.hash, map.slots.len);
    var current = candidate;
    loop {
        if !map.slots[index].used {
            map.slots[index] .= current;
            return;
        }
        if map.slots[index].distance < current.distance { swap(map.slots[index], current); }
        index = (index + 1) & mask;
        current.distance += 1;
    }
}

fn robin_hood_resize<K, V>(map: RobinHoodMap<K, V>&, capacity: i64) {
    let old = copy(map.slots);
    while map.slots.len > 0 { map.slots.pop(); }
    for _ in capacity { map.slots.push(default<RobinHoodSlot<K, V>>()); }
    for entry in old {
        if entry.used {
            var candidate = entry;
            candidate.distance = 0;
            robin_hood_insert_slot(map, candidate);
        }
    }
}

fn robin_hood_set<K, V, H: fn(K) -> u64, E: fn(K, K) -> bool>(map: RobinHoodMap<K, V>&, key: K, value: V) -> bool {
    let hash = H(key);
    let found = robin_hood_find(map, key, hash, E);
    if found >= 0 {
        map.slots[found].value = value;
        return true;
    }
    if (map.length + 1) * 8 > map.slots.len * 7 {
        robin_hood_resize(map, map.slots.len * 2);
    }
    robin_hood_insert_slot(map, RobinHoodSlot<K, V> { key: key, value: value, hash: hash, distance: 0, used: true });
    map.length += 1;
    return false;
}

fn robin_hood_get<K, V, H: fn(K) -> u64, E: fn(K, K) -> bool>(map: RobinHoodMap<K, V>&, key: K, value: V&) -> bool {
    let index = robin_hood_find(map, key, H(key), E);
    if index < 0 { return false; }
    value = map.slots[index].value;
    return true;
}

fn robin_hood_delete<K, V, H: fn(K) -> u64, E: fn(K, K) -> bool>(map: RobinHoodMap<K, V>&, key: K) -> bool {
    var index = robin_hood_find(map, key, H(key), E);
    if index < 0 { return false; }
    let mask = map.slots.len - 1;
    var next = (index + 1) & mask;
    while map.slots[next].used && map.slots[next].distance > 0 {
        map.slots[index] .= map.slots[next];
        map.slots[index].distance -= 1;
        index = next;
        next = (index + 1) & mask;
    }
    map.slots[index] = default<RobinHoodSlot<K, V>>();
    map.length -= 1;
    return true;
}

fn hash_i64(key: i64) -> u64 { return key as! u64; }
fn hash_collision_i64(_: i64) -> u64 { return 7; }
fn equal_i64(a: i64, b: i64) -> bool { return a == b; }

fn verify_map<K, V, H: fn(K) -> u64, E: fn(K, K) -> bool>(map: RobinHoodMap<K, V>&) {
    var used = 0;
    let mask = map.slots.len - 1;
    for index in map.slots.len {
        if map.slots[index].used {
            used += 1;
            let home = robin_hood_home(map.slots[index].hash, map.slots.len);
            assert((index - home + map.slots.len) & mask == map.slots[index].distance);
            assert(robin_hood_find(map, map.slots[index].key, map.slots[index].hash, E) >= 0);
        }
    }
    assert(used == map.length);
}

fn main() {
    var map = new_robin_hood_map<i64, i64>();
    for key in -100..100 { assert(!robin_hood_set(map, key, key * 3, hash_i64, equal_i64)); }
    assert(robin_hood_len(map) == 200 && robin_hood_capacity(map) >= 256);
    for key in -100..100 {
        var value = 0;
        assert(robin_hood_get(map, key, value, hash_i64, equal_i64) && value == key * 3);
    }
    assert(robin_hood_set(map, 17, 999, hash_i64, equal_i64));
    for key in -100..100 {
        if key % 2 == 0 { assert(robin_hood_delete(map, key, hash_i64, equal_i64)); }
    }
    assert(!robin_hood_delete(map, 500, hash_i64, equal_i64));
    assert(robin_hood_len(map) == 100);
    var replaced_value = 0;
    assert(robin_hood_get(map, 17, replaced_value, hash_i64, equal_i64) && replaced_value == 999);
    verify_map(map, hash_i64, equal_i64);

    var collisions = new_robin_hood_map<i64, i64>();
    for key in 40 { assert(!robin_hood_set(collisions, key, key + 5, hash_collision_i64, equal_i64)); }
    for key in 0..40 {
        if key % 2 == 0 { assert(robin_hood_delete(collisions, key, hash_collision_i64, equal_i64)); }
    }
    for key in 0..40 {
        if key % 2 == 1 {
            var value = 0;
            assert(robin_hood_get(collisions, key, value, hash_collision_i64, equal_i64) && value == key + 5);
        }
    }
    assert(robin_hood_len(collisions) == 20 && robin_hood_capacity(collisions) >= 64);
    verify_map(collisions, hash_collision_i64, equal_i64);
    print("Goose generic Robin Hood map: ok");
}
