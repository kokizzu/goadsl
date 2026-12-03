import std;

const ROARING_ARRAY: i64 = 0;
const ROARING_BITMAP: i64 = 1;
const ROARING_ARRAY_LIMIT: i64 = 4096;
const ROARING_WORDS: i64 = 1024;

struct RoaringContainer { key: i64, kind: i64, cardinality: i64, array_start: i64, bitmap_start: i64 }

root struct RoaringBitmap {
    length: i64 = 0,
    containers: RoaringContainer[>..] = [],
    array_values: u16[>..] = [],
    bitmap_words: u64[>..] = [],
    free_bitmap_blocks: i64[>..<] = [],
}

fn roaring_lower_bound(bitmap: RoaringBitmap&, key: i64) -> i64 {
    var low = 0;
    var high = bitmap.containers.len;
    while low < high {
        let middle = low + (high - low) / 2;
        if bitmap.containers[middle].key < key { low = middle + 1; }
        else { high = middle; }
    }
    return low;
}

fn roaring_array_lower_bound(bitmap: RoaringBitmap&, start: i64, length: i64, value: u16) -> i64 {
    var low = 0;
    var high = length;
    while low < high {
        let middle = low + (high - low) / 2;
        if bitmap.array_values[start + middle] < value { low = middle + 1; }
        else { high = middle; }
    }
    return low;
}

fn roaring_insert_container(bitmap: RoaringBitmap&, index: i64, key: i64) {
    bitmap.containers.push(RoaringContainer { key: key, kind: ROARING_ARRAY, cardinality: 0, array_start: -1, bitmap_start: -1 });
    var at = bitmap.containers.len - 1;
    while at > index { bitmap.containers[at] = bitmap.containers[at - 1]; at -= 1; }
    bitmap.containers[index] = RoaringContainer { key: key, kind: ROARING_ARRAY, cardinality: 0, array_start: -1, bitmap_start: -1 };
}

fn roaring_array_insert(bitmap: RoaringBitmap&, container_index: i64, position: i64, value: u16) {
    let start = bitmap.containers[container_index].array_start;
    let absolute = start + position;
    bitmap.array_values.push(0);
    var at = bitmap.array_values.len - 1;
    while at > absolute { bitmap.array_values[at] = bitmap.array_values[at - 1]; at -= 1; }
    bitmap.array_values[absolute] = value;
    for i in bitmap.containers.len {
        if i != container_index && bitmap.containers[i].kind == ROARING_ARRAY && bitmap.containers[i].array_start >= absolute {
            bitmap.containers[i].array_start += 1;
        }
    }
    bitmap.containers[container_index].cardinality += 1;
}

fn roaring_array_remove_at(bitmap: RoaringBitmap&, container_index: i64, position: i64) {
    let start = bitmap.containers[container_index].array_start;
    let absolute = start + position;
    var at = absolute;
    while at < bitmap.array_values.len - 1 { bitmap.array_values[at] = bitmap.array_values[at + 1]; at += 1; }
    bitmap.array_values.pop();
    for i in bitmap.containers.len {
        if i != container_index && bitmap.containers[i].kind == ROARING_ARRAY && bitmap.containers[i].array_start > absolute {
            bitmap.containers[i].array_start -= 1;
        }
    }
    bitmap.containers[container_index].cardinality -= 1;
}

fn roaring_array_remove_block(bitmap: RoaringBitmap&, container_index: i64, start: i64, length: i64) {
    var at = start;
    while at < bitmap.array_values.len - length { bitmap.array_values[at] = bitmap.array_values[at + length]; at += 1; }
    for _ in length { bitmap.array_values.pop(); }
    for i in bitmap.containers.len {
        if i != container_index && bitmap.containers[i].kind == ROARING_ARRAY && bitmap.containers[i].array_start > start {
            bitmap.containers[i].array_start -= length;
        }
    }
}

fn roaring_alloc_bitmap_block(bitmap: RoaringBitmap&) -> i64 {
    if bitmap.free_bitmap_blocks.len > 0 {
        let start = bitmap.free_bitmap_blocks.pop();
        for i in ROARING_WORDS { bitmap.bitmap_words[start + i] = 0; }
        return start;
    }
    let start = bitmap.bitmap_words.len;
    for _ in ROARING_WORDS { bitmap.bitmap_words.push(0); }
    return start;
}

fn roaring_free_bitmap_block(bitmap: RoaringBitmap&, start: i64) {
    for i in ROARING_WORDS { bitmap.bitmap_words[start + i] = 0; }
    bitmap.free_bitmap_blocks.push(start);
}

fn roaring_promote(bitmap: RoaringBitmap&, container_index: i64) {
    let array_start = bitmap.containers[container_index].array_start;
    let cardinality = bitmap.containers[container_index].cardinality;
    let bitmap_start = roaring_alloc_bitmap_block(bitmap);
    for i in cardinality {
        let value = bitmap.array_values[array_start + i] as! i64;
        let word = bitmap_start + value / 64;
        let bit = value % 64;
        bitmap.bitmap_words[word] |= (1 as! u64) << bit;
    }
    roaring_array_remove_block(bitmap, container_index, array_start, cardinality);
    bitmap.containers[container_index].kind = ROARING_BITMAP;
    bitmap.containers[container_index].array_start = -1;
    bitmap.containers[container_index].bitmap_start = bitmap_start;
}

fn roaring_demote(bitmap: RoaringBitmap&, container_index: i64) {
    let bitmap_start = bitmap.containers[container_index].bitmap_start;
    let cardinality = bitmap.containers[container_index].cardinality;
    let array_start = bitmap.array_values.len;
    for _ in cardinality { bitmap.array_values.push(0); }
    var output = 0;
    for word_index in ROARING_WORDS {
        let word = bitmap.bitmap_words[bitmap_start + word_index];
        for bit in 64 {
            if word & ((1 as! u64) << bit) != 0 {
                bitmap.array_values[array_start + output] = (word_index * 64 + bit) as! u16;
                output += 1;
            }
        }
    }
    roaring_free_bitmap_block(bitmap, bitmap_start);
    bitmap.containers[container_index].kind = ROARING_ARRAY;
    bitmap.containers[container_index].array_start = array_start;
    bitmap.containers[container_index].bitmap_start = -1;
}

fn roaring_drop_container(bitmap: RoaringBitmap&, index: i64) {
    if bitmap.containers[index].kind == ROARING_BITMAP {
        roaring_free_bitmap_block(bitmap, bitmap.containers[index].bitmap_start);
    }
    var at = index;
    while at < bitmap.containers.len - 1 { bitmap.containers[at] = bitmap.containers[at + 1]; at += 1; }
    bitmap.containers.pop();
}

fn roaring_add(bitmap: RoaringBitmap&, value: i64) -> bool {
    if value < 0 || value > 4294967295 { return false; }
    let key = value >> 16;
    let low = (value & 65535) as! u16;
    let index = roaring_lower_bound(bitmap, key);
    if index == bitmap.containers.len || bitmap.containers[index].key != key {
        roaring_insert_container(bitmap, index, key);
        let start = bitmap.array_values.len;
        bitmap.array_values.push(low);
        bitmap.containers[index].array_start = start;
        bitmap.containers[index].cardinality = 1;
        bitmap.length += 1;
        return true;
    }
    if bitmap.containers[index].kind == ROARING_ARRAY {
        let start = bitmap.containers[index].array_start;
        let count = bitmap.containers[index].cardinality;
        let position = roaring_array_lower_bound(bitmap, start, count, low);
        if position < count && bitmap.array_values[start + position] == low { return false; }
        roaring_array_insert(bitmap, index, position, low);
        if bitmap.containers[index].cardinality > ROARING_ARRAY_LIMIT { roaring_promote(bitmap, index); }
    } else {
        let low_value = low as! i64;
        let word = bitmap.containers[index].bitmap_start + low_value / 64;
        let mask = (1 as! u64) << (low_value % 64);
        if bitmap.bitmap_words[word] & mask != 0 { return false; }
        bitmap.bitmap_words[word] |= mask;
        bitmap.containers[index].cardinality += 1;
    }
    bitmap.length += 1;
    return true;
}

fn roaring_contains(bitmap: RoaringBitmap&, value: i64) -> bool {
    if value < 0 || value > 4294967295 { return false; }
    let key = value >> 16;
    let low = (value & 65535) as! u16;
    let index = roaring_lower_bound(bitmap, key);
    if index == bitmap.containers.len || bitmap.containers[index].key != key { return false; }
    if bitmap.containers[index].kind == ROARING_ARRAY {
        let start = bitmap.containers[index].array_start;
        let count = bitmap.containers[index].cardinality;
        let position = roaring_array_lower_bound(bitmap, start, count, low);
        return position < count && bitmap.array_values[start + position] == low;
    }
    let low_value = low as! i64;
    let word = bitmap.containers[index].bitmap_start + low_value / 64;
    let mask = (1 as! u64) << (low_value % 64);
    return bitmap.bitmap_words[word] & mask != 0;
}

fn roaring_remove(bitmap: RoaringBitmap&, value: i64) -> bool {
    if value < 0 || value > 4294967295 { return false; }
    let key = value >> 16;
    let low = (value & 65535) as! u16;
    let index = roaring_lower_bound(bitmap, key);
    if index == bitmap.containers.len || bitmap.containers[index].key != key { return false; }
    if bitmap.containers[index].kind == ROARING_ARRAY {
        let start = bitmap.containers[index].array_start;
        let count = bitmap.containers[index].cardinality;
        let position = roaring_array_lower_bound(bitmap, start, count, low);
        if position == count || bitmap.array_values[start + position] != low { return false; }
        roaring_array_remove_at(bitmap, index, position);
        bitmap.length -= 1;
        if bitmap.containers[index].cardinality == 0 { roaring_drop_container(bitmap, index); }
        return true;
    }
    let low_value = low as! i64;
    let word = bitmap.containers[index].bitmap_start + low_value / 64;
    let mask = (1 as! u64) << (low_value % 64);
    if bitmap.bitmap_words[word] & mask == 0 { return false; }
    bitmap.bitmap_words[word] ^= mask;
    bitmap.containers[index].cardinality -= 1;
    bitmap.length -= 1;
    if bitmap.containers[index].cardinality == 0 { roaring_drop_container(bitmap, index); }
    else if bitmap.containers[index].cardinality <= ROARING_ARRAY_LIMIT { roaring_demote(bitmap, index); }
    return true;
}

fn roaring_len(bitmap: RoaringBitmap&) -> i64 { return bitmap.length; }

fn roaring_values(bitmap: RoaringBitmap&) -> i64[>..] {
    var values: i64[>..] = [];
    for i in bitmap.containers.len {
        let container = bitmap.containers[i];
        let base = container.key * 65536;
        if container.kind == ROARING_ARRAY {
            for j in container.cardinality { values.push(base + bitmap.array_values[container.array_start + j]); }
        } else {
            for word_index in ROARING_WORDS {
                let word = bitmap.bitmap_words[container.bitmap_start + word_index];
                for bit in 64 {
                    if word & ((1 as! u64) << bit) != 0 { values.push(base + word_index * 64 + bit); }
                }
            }
        }
    }
    return values;
}

fn roaring_reset(bitmap: RoaringBitmap&) {
    bitmap.length = 0;
    bitmap.containers = [];
    bitmap.array_values = [];
    bitmap.bitmap_words = [];
    bitmap.free_bitmap_blocks = [];
}

fn roaring_union(left: RoaringBitmap&, right: RoaringBitmap&, result: RoaringBitmap&) {
    let left_values = roaring_values(left);
    let right_values = roaring_values(right);
    roaring_reset(result);
    for value in left_values { roaring_add(result, value); }
    for value in right_values { roaring_add(result, value); }
}

fn roaring_intersection(left: RoaringBitmap&, right: RoaringBitmap&, result: RoaringBitmap&) {
    var matches: i64[>..] = [];
    if left.length <= right.length {
        let values = roaring_values(left);
        for value in values { if roaring_contains(right, value) { matches.push(value); } }
    } else {
        let values = roaring_values(right);
        for value in values { if roaring_contains(left, value) { matches.push(value); } }
    }
    roaring_reset(result);
    for value in matches { roaring_add(result, value); }
}

fn roaring_difference(left: RoaringBitmap&, right: RoaringBitmap&, result: RoaringBitmap&) {
    let values = roaring_values(left);
    var difference: i64[>..] = [];
    for value in values { if !roaring_contains(right, value) { difference.push(value); } }
    roaring_reset(result);
    for value in difference { roaring_add(result, value); }
}

fn roaring_check(bitmap: RoaringBitmap&) -> i64 {
    var total = 0;
    var previous_key = -1;
    for i in bitmap.containers.len {
        let container = bitmap.containers[i];
        assert(container.key > previous_key && container.cardinality > 0);
        previous_key = container.key;
        if container.kind == ROARING_ARRAY {
            assert(container.cardinality <= ROARING_ARRAY_LIMIT);
            var previous_value: i64 = -1;
            for j in container.cardinality {
                let value = bitmap.array_values[container.array_start + j] as! i64;
                assert(value > previous_value);
                previous_value = value;
            }
        } else {
            assert(container.cardinality > ROARING_ARRAY_LIMIT);
            var count = 0;
            for word_index in ROARING_WORDS {
                let word = bitmap.bitmap_words[container.bitmap_start + word_index];
                for bit in 64 { if word & ((1 as! u64) << bit) != 0 { count += 1; } }
            }
            assert(count == container.cardinality);
        }
        total += container.cardinality;
    }
    assert(total == bitmap.length);
    return total;
}

fn main() {
    var bitmap = RoaringBitmap {};
    assert(roaring_add(bitmap, 0));
    assert(!roaring_add(bitmap, 0));
    assert(roaring_add(bitmap, 65535));
    assert(roaring_add(bitmap, 65536));
    assert(roaring_add(bitmap, 4294967295));
    assert(!roaring_add(bitmap, 4294967296));
    assert(roaring_contains(bitmap, 65536) && !roaring_contains(bitmap, 65537));
    assert(roaring_len(bitmap) == 4 && roaring_check(bitmap) == 4);
    let boundary_values = roaring_values(bitmap);
    assert(boundary_values[0] == 0 && boundary_values[1] == 65535 && boundary_values[2] == 65536 && boundary_values[3] == 4294967295);
    assert(roaring_remove(bitmap, 65535) && !roaring_remove(bitmap, 65535));
    assert(roaring_len(bitmap) == 3);

    var pooled = RoaringBitmap {};
    assert(roaring_add(pooled, 0));
    assert(roaring_add(pooled, 65536));
    assert(roaring_add(pooled, 2));
    let pooled_values = roaring_values(pooled);
    assert(pooled_values.len == 3 && pooled_values[0] == 0 && pooled_values[1] == 2 && pooled_values[2] == 65536);
    assert(roaring_check(pooled) == 3);
    assert(roaring_remove(pooled, 0));
    let after_pool_shift = roaring_values(pooled);
    assert(after_pool_shift.len == 2 && after_pool_shift[0] == 2 && after_pool_shift[1] == 65536);
    assert(roaring_remove(pooled, 2) && roaring_len(pooled) == 1 && roaring_contains(pooled, 65536));

    var dense = RoaringBitmap {};
    for value in 4097 { assert(roaring_add(dense, value)); }
    assert(dense.containers[0].kind == ROARING_BITMAP && roaring_len(dense) == 4097);
    assert(roaring_remove(dense, 0));
    assert(dense.containers[0].kind == ROARING_ARRAY && dense.containers[0].cardinality == 4096);
    assert(roaring_contains(dense, 4096) && !roaring_contains(dense, 0));
    assert(roaring_check(dense) == 4096);

    var left = RoaringBitmap {};
    var right = RoaringBitmap {};
    for value in 7200 {
        if value % 3 != 0 { roaring_add(left, value); }
        if value % 5 != 0 { roaring_add(right, value); }
    }
    var union = RoaringBitmap {};
    var intersection = RoaringBitmap {};
    var difference = RoaringBitmap {};
    roaring_union(left, right, union);
    roaring_intersection(left, right, intersection);
    roaring_difference(left, right, difference);
    assert(roaring_check(union) == 6720);
    assert(roaring_check(intersection) == 3840);
    assert(roaring_check(difference) == 960);
    assert(roaring_contains(union, 7199) && !roaring_contains(intersection, 0));
    assert(roaring_contains(intersection, 1) && roaring_contains(difference, 5));
    let union_values = roaring_values(union);
    assert(union_values[0] == 1 && union_values[union_values.len - 1] == 7199);

    var sparse = RoaringBitmap {};
    var mixed_dense = RoaringBitmap {};
    for value in 200 { roaring_add(sparse, value * 2); }
    for value in 6001 { roaring_add(mixed_dense, value); }
    var mixed_union = RoaringBitmap {};
    var mixed_intersection = RoaringBitmap {};
    var mixed_difference = RoaringBitmap {};
    roaring_union(sparse, mixed_dense, mixed_union);
    roaring_intersection(sparse, mixed_dense, mixed_intersection);
    roaring_difference(mixed_dense, sparse, mixed_difference);
    assert(roaring_check(mixed_union) == 6001);
    assert(roaring_check(mixed_intersection) == 200);
    assert(roaring_check(mixed_difference) == 5801);

    roaring_union(left, right, left);
    assert(roaring_check(left) == 6720);
    roaring_intersection(right, left, left);
    assert(roaring_check(left) == 5760);
    roaring_difference(union, right, right);
    assert(roaring_check(right) == 960);
    print("Goose Roaring bitmap: ok");
}
