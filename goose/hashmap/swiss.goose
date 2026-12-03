import std;

const SWISS_GROUP_WIDTH: i64 = 16;
const SWISS_CTRL_EMPTY: u8 = 128;
const SWISS_CTRL_DELETED: u8 = 254;

struct SwissSlot<K, V> { key: K, value: V, hash: u64 }
root struct SwissMap<K, V> { length: i64 = 0, tombstones: i64 = 0, controls: u8[>..] = [], slots: SwissSlot<K, V>[>..] = [] }

fn new_swiss_map<K, V>(map: SwissMap<K, V>&) {
    map.length = 0;
    map.tombstones = 0;
    map.controls = [];
    map.slots = [];
    for _ in SWISS_GROUP_WIDTH {
        map.controls.push(SWISS_CTRL_EMPTY);
        map.slots.push(default<SwissSlot<K, V>>());
    }
}

fn swiss_len<K, V>(map: SwissMap<K, V>&) -> i64 { return map.length; }
fn swiss_capacity<K, V>(map: SwissMap<K, V>&) -> i64 { return map.slots.len; }

fn swiss_fingerprint(hash: u64) -> u8 { return (hash >> 57) as! u8; }

simd fn swiss_control_scan(controls: u8[:], fingerprint: u8, flags: u8[16]&) {
    for lane in SWISS_GROUP_WIDTH {
        var flag: u8 = 0;
        if controls[lane] == fingerprint { flag |= 1; }
        if controls[lane] == SWISS_CTRL_EMPTY { flag |= 2; }
        flags[lane] = flag;
    }
}

fn swiss_control_masks(controls: u8[:], fingerprint: u8) -> u32 {
    var flags: u8[16] = [0; 16];
    swiss_control_scan(controls, fingerprint, flags);
    var result: u32 = 0;
    for lane in SWISS_GROUP_WIDTH {
        if flags[lane] & 1 != 0 { result |= (1 as! u32) << lane; }
        if flags[lane] & 2 != 0 { result |= (1 as! u32) << (lane + 16); }
    }
    return result;
}

fn swiss_home_group(hash: u64, capacity: i64) -> i64 {
    let home = (hash as! i64) & (capacity - 1);
    return home / SWISS_GROUP_WIDTH * SWISS_GROUP_WIDTH;
}

fn swiss_find<K, V, E: fn(K, K) -> bool>(map: SwissMap<K, V>&, key: K, hash: u64) -> i64 {
    let mask = map.slots.len - 1;
    let start = swiss_home_group(hash, map.slots.len);
    let fingerprint = swiss_fingerprint(hash);
    let groups = map.slots.len / SWISS_GROUP_WIDTH;
    var offset = 0;
    for probe in groups {
        let group_start = (start + offset) & mask;
        let group_masks = swiss_control_masks(map.controls[group_start..group_start + SWISS_GROUP_WIDTH], fingerprint);
        for lane in SWISS_GROUP_WIDTH {
            if group_masks & ((1 as! u32) << lane) == 0 { continue; }
            let index = group_start + lane;
            if map.slots[index].hash == hash && E(map.slots[index].key, key) { return index; }
        }
        if group_masks >> 16 != 0 { return -1; }
        offset += (probe + 1) * SWISS_GROUP_WIDTH;
    }
    return -1;
}

fn swiss_insertion_index<K, V>(map: SwissMap<K, V>&, hash: u64) -> i64 {
    let mask = map.slots.len - 1;
    let start = swiss_home_group(hash, map.slots.len);
    let groups = map.slots.len / SWISS_GROUP_WIDTH;
    var offset = 0;
    var first_deleted = -1;
    for probe in groups {
        let group_start = (start + offset) & mask;
        let group_masks = swiss_control_masks(map.controls[group_start..group_start + SWISS_GROUP_WIDTH], SWISS_CTRL_DELETED);
        var first_empty = -1;
        for lane in SWISS_GROUP_WIDTH {
            let index = group_start + lane;
            if group_masks & ((1 as! u32) << lane) != 0 && first_deleted < 0 { first_deleted = index; }
            if group_masks & ((1 as! u32) << (lane + 16)) != 0 && first_empty < 0 { first_empty = index; }
        }
        if first_empty >= 0 {
            if first_deleted >= 0 { return first_deleted; }
            return first_empty;
        }
        offset += (probe + 1) * SWISS_GROUP_WIDTH;
    }
    return first_deleted;
}

fn swiss_resize<K, V>(map: SwissMap<K, V>&, capacity: i64) {
    let old_controls = copy(map.controls);
    let old = copy(map.slots);
    while map.controls.len > 0 { map.controls.pop(); }
    while map.slots.len > 0 { map.slots.pop(); }
    for _ in capacity {
        map.controls.push(SWISS_CTRL_EMPTY);
        map.slots.push(default<SwissSlot<K, V>>());
    }
    map.length = 0;
    map.tombstones = 0;
    for old_index in old.len {
        let entry = old[old_index];
        if old_controls[old_index] < SWISS_CTRL_EMPTY {
            let index = swiss_insertion_index(map, entry.hash);
            map.slots[index] .= entry;
            map.controls[index] = swiss_fingerprint(entry.hash);
            map.length += 1;
        }
    }
}

fn swiss_set<K, V, H: fn(K) -> u64, E: fn(K, K) -> bool>(map: SwissMap<K, V>&, key: K, value: V) -> bool {
    let hash = H(key);
    let found = swiss_find(map, key, hash, E);
    if found >= 0 {
        map.slots[found].value = value;
        return true;
    }
    if (map.length + map.tombstones + 1) * 8 > map.slots.len * 7 {
        var capacity = map.slots.len;
        if (map.length + 1) * 8 > map.slots.len * 7 { capacity *= 2; }
        swiss_resize(map, capacity);
    }
    let index = swiss_insertion_index(map, hash);
    if map.controls[index] == SWISS_CTRL_DELETED { map.tombstones -= 1; }
    map.slots[index] = SwissSlot<K, V> { key: key, value: value, hash: hash };
    map.controls[index] = swiss_fingerprint(hash);
    map.length += 1;
    return false;
}

fn swiss_get<K, V, H: fn(K) -> u64, E: fn(K, K) -> bool>(map: SwissMap<K, V>&, key: K, value: V&) -> bool {
    let index = swiss_find(map, key, H(key), E);
    if index < 0 { return false; }
    value = map.slots[index].value;
    return true;
}

fn swiss_delete<K, V, H: fn(K) -> u64, E: fn(K, K) -> bool>(map: SwissMap<K, V>&, key: K) -> bool {
    let index = swiss_find(map, key, H(key), E);
    if index < 0 { return false; }
    map.slots[index].key = default<K>();
    map.slots[index].value = default<V>();
    map.slots[index].hash = 0;
    map.controls[index] = SWISS_CTRL_DELETED;
    map.length -= 1;
    map.tombstones += 1;
    return true;
}

fn swiss_hash_i64(key: i64) -> u64 { return key as! u64; }
fn swiss_hash_collision(_: i64) -> u64 { return 18446744073709551615; }
fn swiss_equal_i64(a: i64, b: i64) -> bool { return a == b; }

fn verify_swiss<K, V, H: fn(K) -> u64, E: fn(K, K) -> bool>(map: SwissMap<K, V>&) {
    var used = 0;
    var tombstones = 0;
    for index in map.slots.len {
        let control = map.controls[index];
        if control < SWISS_CTRL_EMPTY {
            used += 1;
            assert(control == swiss_fingerprint(map.slots[index].hash));
            assert(swiss_find(map, map.slots[index].key, map.slots[index].hash, E) >= 0);
        } else if control == SWISS_CTRL_DELETED { tombstones += 1; }
        else { assert(control == SWISS_CTRL_EMPTY); }
    }
    assert(used == map.length && tombstones == map.tombstones);
}

fn main() {
    var map = SwissMap<i64, i64> {};
    new_swiss_map(map);
    for key in -100..100 { assert(!swiss_set(map, key, key * 3, swiss_hash_i64, swiss_equal_i64)); }
    assert(swiss_len(map) == 200 && swiss_capacity(map) >= 256);
    for key in -100..100 {
        var value = 0;
        assert(swiss_get(map, key, value, swiss_hash_i64, swiss_equal_i64) && value == key * 3);
    }
    assert(swiss_set(map, 17, 999, swiss_hash_i64, swiss_equal_i64));
    for key in -100..100 { if key % 2 == 0 { assert(swiss_delete(map, key, swiss_hash_i64, swiss_equal_i64)); } }
    var replaced_value = 0;
    assert(swiss_get(map, 17, replaced_value, swiss_hash_i64, swiss_equal_i64) && replaced_value == 999);
    verify_swiss(map, swiss_hash_i64, swiss_equal_i64);

    var collisions = SwissMap<i64, i64> {};
    new_swiss_map(collisions);
    for key in 80 { assert(!swiss_set(collisions, key, key * 7, swiss_hash_collision, swiss_equal_i64)); }
    for key in 0..80 { if key % 2 == 0 { assert(swiss_delete(collisions, key, swiss_hash_collision, swiss_equal_i64)); } }
    for key in 100..140 { assert(!swiss_set(collisions, key, key * 7, swiss_hash_collision, swiss_equal_i64)); }
    for key in 1..80 {
        if key % 2 == 1 {
            var value = 0;
            assert(swiss_get(collisions, key, value, swiss_hash_collision, swiss_equal_i64) && value == key * 7);
        }
    }
    assert(swiss_len(collisions) == 80 && swiss_capacity(collisions) >= 128);
    verify_swiss(collisions, swiss_hash_collision, swiss_equal_i64);
    print("Goose generic Swiss-inspired map: ok");
}
