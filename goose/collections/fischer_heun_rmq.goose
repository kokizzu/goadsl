import std;

const FHRMQ_MAX_I64: i64 = 9223372036854775807;

struct FischerHeunTypeSlot { signature: u64, length: i64, table_id: i64, used: bool }

root struct FischerHeunRMQ<T> {
    length: i64 = 0,
    block_size: i64 = 0,
    block_count: i64 = 0,
    values: T[>..] = [],
    block_type_ids: i64[>..] = [],
    micro_offsets: i64[>..] = [],
    micro_lengths: i64[>..] = [],
    micro_table: i64[>..] = [],
    macro_offsets: i64[>..] = [],
    macro_values: i64[>..] = [],
}

fn fhrmq_type_hash(signature: u64, length: i64) -> u64 {
    var hash = signature ^ ((length as! u64) << 32);
    hash ^= hash >> 16;
    hash ^= hash << 7;
    hash ^= hash >> 11;
    hash ^= hash << 13;
    return hash;
}

fn fhrmq_type_find(slots: FischerHeunTypeSlot[:], signature: u64, length: i64) -> i64 {
    if slots.len == 0 { return -1; }
    let mask = slots.len - 1;
    var position = (fhrmq_type_hash(signature, length) & (mask as! u64)) as! i64;
    while slots[position].used {
        if slots[position].signature == signature && slots[position].length == length { return position; }
        position = (position + 1) & mask;
    }
    return -1;
}

fn fhrmq_type_insert(slots: FischerHeunTypeSlot[>..]&, signature: u64, length: i64, table_id: i64) {
    let mask = slots.len - 1;
    var position = (fhrmq_type_hash(signature, length) & (mask as! u64)) as! i64;
    while slots[position].used {
        if slots[position].signature == signature && slots[position].length == length {
            slots[position].table_id = table_id;
            return;
        }
        position = (position + 1) & mask;
    }
    slots[position] = FischerHeunTypeSlot { signature: signature, length: length, table_id: table_id, used: true };
}

fn fhrmq_type_rehash(slots: FischerHeunTypeSlot[>..]&, capacity: i64) {
    let old = copy(slots);
    while slots.len > 0 { slots.pop(); }
    for _ in capacity { slots.push(default<FischerHeunTypeSlot>()); }
    for entry in old {
        if entry.used { fhrmq_type_insert(slots, entry.signature, entry.length, entry.table_id); }
    }
}

fn fhrmq_cartesian_signature<T, Less: fn(T, T) -> bool>(
    values: T[:], start: i64, length: i64,
    left_child: i64[>..]&, right_child: i64[>..]&, stack: i64[>..]&, pending: i64[>..]&
) -> u64 {
    while left_child.len > 0 { left_child.pop(); }
    while right_child.len > 0 { right_child.pop(); }
    while stack.len > 0 { stack.pop(); }
    for _ in length { left_child.push(-1); right_child.push(-1); }
    for index in length {
        var last = -1;
        while stack.len > 0 && Less(values[start + index], values[start + stack[stack.len - 1]]) { last = stack.pop(); }
        if stack.len > 0 { right_child[stack[stack.len - 1]] = index; }
        if last >= 0 { left_child[index] = last; }
        stack.push(index);
    }

    while pending.len > 0 { pending.pop(); }
    pending.push(stack[0]);
    var signature: u64 = 0;
    while pending.len > 0 {
        let node = pending.pop();
        signature <<= 1;
        if node < 0 { continue; }
        signature |= 1;
        pending.push(right_child[node]);
        pending.push(left_child[node]);
    }
    return signature;
}

fn fhrmq_better<T, Less: fn(T, T) -> bool>(values: T[:], left: i64, right: i64) -> i64 {
    if Less(values[right], values[left]) { return right; }
    if !Less(values[left], values[right]) && right < left { return right; }
    return left;
}

// Builds an immutable static RMQ index. Equal values resolve to the leftmost
// index; false indicates invalid or unrepresentable dimensions. Queries must
// use this same compile-time Less function.
fn fhrmq_init<T, Less: fn(T, T) -> bool>(index: FischerHeunRMQ<T>&, input: T[:]) -> bool {
    if input.len == 0 {
        index.length = 0;
        index.block_size = 0;
        index.block_count = 0;
        index.values = [];
        index.block_type_ids = [];
        index.micro_offsets = [];
        index.micro_lengths = [];
        index.micro_table = [];
        index.macro_offsets = [];
        index.macro_values = [];
        return true;
    }

    var bit_length = 0;
    var remaining = input.len;
    while remaining > 0 { bit_length += 1; remaining >>= 1; }
    var block_size = bit_length / 4;
    if block_size < 1 { block_size = 1; }
    var block_count = input.len / block_size;
    if input.len % block_size != 0 { block_count += 1; }

    var block_type_ids: i64[>..] = [];
    var block_minima: i64[>..] = [];
    var micro_offsets: i64[>..] = [];
    var micro_lengths: i64[>..] = [];
    var micro_table: i64[>..] = [];
    var type_slots: FischerHeunTypeSlot[>..] = [];
    for _ in 8 { type_slots.push(default<FischerHeunTypeSlot>()); }
    var type_count = 0;
    var left_child: i64[>..] = [];
    var right_child: i64[>..] = [];
    var stack: i64[>..] = [];
    var pending: i64[>..] = [];

    for block_index in block_count {
        let start = block_index * block_size;
        var length = block_size;
        if input.len - start < length { length = input.len - start; }
        let signature = fhrmq_cartesian_signature(input, start, length, left_child, right_child, stack, pending, Less);
        var table_id = -1;
        let slot = fhrmq_type_find(type_slots, signature, length);
        if slot >= 0 {
            table_id = type_slots[slot].table_id;
        } else {
            if type_count + 1 > type_slots.len - type_slots.len / 8 {
                if type_slots.len > FHRMQ_MAX_I64 / 2 { return false; }
                fhrmq_type_rehash(type_slots, type_slots.len * 2);
            }
            let square = length * length;
            if micro_table.len > FHRMQ_MAX_I64 - square { return false; }
            let offset = micro_table.len;
            for _ in square { micro_table.push(0); }
            for left in length {
                var minimum = left;
                for right in left..length {
                    if Less(input[start + right], input[start + minimum]) { minimum = right; }
                    micro_table[offset + left * length + right] = minimum;
                }
            }
            table_id = micro_offsets.len;
            micro_offsets.push(offset);
            micro_lengths.push(length);
            type_count += 1;
            fhrmq_type_insert(type_slots, signature, length, table_id);
        }
        block_type_ids.push(table_id);
        let table_offset = micro_offsets[table_id];
        block_minima.push(start + micro_table[table_offset + length - 1]);
    }

    var macro_offsets: i64[>..] = [0];
    var macro_values: i64[>..] = [];
    for minimum in block_minima { macro_values.push(minimum); }
    var span = 1;
    while span <= block_count / 2 {
        if span > FHRMQ_MAX_I64 / 2 { return false; }
        span *= 2;
        let length = block_count - span + 1;
        if macro_values.len > FHRMQ_MAX_I64 - length { return false; }
        let half = span / 2;
        let previous_offset = macro_offsets[macro_offsets.len - 1];
        for start in length {
            let left = macro_values[previous_offset + start];
            let right = macro_values[previous_offset + start + half];
            macro_values.push(fhrmq_better(input, left, right, Less));
        }
        macro_offsets.push(macro_values.len - length);
    }

    var values: T[>..] = [];
    for value in input { values.push(value); }
    index.length = input.len;
    index.block_size = block_size;
    index.block_count = block_count;
    index.values = copy(values);
    index.block_type_ids = copy(block_type_ids);
    index.micro_offsets = copy(micro_offsets);
    index.micro_lengths = copy(micro_lengths);
    index.micro_table = copy(micro_table);
    index.macro_offsets = copy(macro_offsets);
    index.macro_values = copy(macro_values);
    return true;
}

fn fhrmq_len<T>(index: FischerHeunRMQ<T>&) -> i64 { return index.length; }

fn fhrmq_block_length<T>(index: FischerHeunRMQ<T>&, block_index: i64) -> i64 {
    let start = block_index * index.block_size;
    var length = index.block_size;
    if index.length - start < length { length = index.length - start; }
    return length;
}

fn fhrmq_micro_minimum<T>(index: FischerHeunRMQ<T>&, block_index: i64, left: i64, right: i64) -> i64 {
    let type_id = index.block_type_ids[block_index];
    let length = index.micro_lengths[type_id];
    let offset = index.micro_offsets[type_id];
    return block_index * index.block_size + index.micro_table[offset + left * length + right];
}

fn fhrmq_macro_minimum<T, Less: fn(T, T) -> bool>(index: FischerHeunRMQ<T>&, first_block: i64, last_block: i64) -> i64 {
    let count = last_block - first_block + 1;
    var width = 1;
    var level = 0;
    while width <= count / 2 { width *= 2; level += 1; }
    let offset = index.macro_offsets[level];
    let left = index.macro_values[offset + first_block];
    let right = index.macro_values[offset + last_block - width + 1];
    return fhrmq_better(index.values, left, right, Less);
}

// Returns the leftmost minimum index in the non-empty half-open range [start,end).
// Use the same Less function passed to initialization. A failed query leaves
// result unchanged.
fn fhrmq_min_index<T, Less: fn(T, T) -> bool>(index: FischerHeunRMQ<T>&, start: i64, end: i64, result: i64&) -> bool {
    if index.block_size <= 0 || start < 0 || start >= end || end > index.length { return false; }
    let left_block = start / index.block_size;
    let right_block = (end - 1) / index.block_size;
    if left_block == right_block {
        result = fhrmq_micro_minimum(index, left_block, start % index.block_size, (end - 1) % index.block_size);
        return true;
    }
    let left_length = fhrmq_block_length(index, left_block);
    var best = fhrmq_micro_minimum(index, left_block, start % index.block_size, left_length - 1);
    let right = fhrmq_micro_minimum(index, right_block, 0, (end - 1) % index.block_size);
    best = fhrmq_better(index.values, best, right, Less);
    if left_block + 1 < right_block {
        let middle = fhrmq_macro_minimum(index, left_block + 1, right_block - 1, Less);
        best = fhrmq_better(index.values, best, middle, Less);
    }
    result = best;
    return true;
}

fn fhrmq_less_i64(a: i64, b: i64) -> bool { return a < b; }

struct FHRMQScore { cost: i64, id: i64 }
fn fhrmq_less_score(a: FHRMQScore, b: FHRMQScore) -> bool { return a.cost < b.cost; }

fn fhrmq_naive(values: i64[:], start: i64, end: i64) -> i64 {
    var minimum = start;
    for position in start + 1..end {
        if values[position] < values[minimum] { minimum = position; }
    }
    return minimum;
}

fn main() {
    for length in 1..129 {
        var values: i64[>..] = [];
        for position in length { values.push((position * 37 + position / 3 + length * 11) % 17 - 8); }
        var index = FischerHeunRMQ<i64> {};
        assert(fhrmq_init(index, values, fhrmq_less_i64));
        assert(fhrmq_len(index) == length);
        for start in length {
            for end in start + 1..length + 1 {
                var result = -99;
                assert(fhrmq_min_index(index, start, end, result, fhrmq_less_i64));
                assert(result == fhrmq_naive(values, start, end));
            }
        }
    }

    var randomized: i64[>..] = [];
    var seed: i64 = 91234567;
    for position in 70000 {
        seed = (seed * 1103515245 + 12345) % 2147483647;
        randomized.push(seed % 101 - 50);
    }
    var random_index = FischerHeunRMQ<i64> {};
    assert(fhrmq_init(random_index, randomized, fhrmq_less_i64));
    assert(random_index.micro_offsets.len > 7);
    for _ in 2500 {
        seed = (seed * 1103515245 + 12345) % 2147483647;
        let start = seed % randomized.len;
        seed = (seed * 1103515245 + 12345) % 2147483647;
        var width = seed % 401 + 1;
        if width > randomized.len - start { width = randomized.len - start; }
        let end = start + width;
        var result = -1;
        assert(fhrmq_min_index(random_index, start, end, result, fhrmq_less_i64));
        assert(result == fhrmq_naive(randomized, start, end));
    }

    let scores: FHRMQScore[>..] = [
        FHRMQScore { cost: 7, id: 0 }, FHRMQScore { cost: -3, id: 1 },
        FHRMQScore { cost: -3, id: 2 }, FHRMQScore { cost: 9, id: 3 },
    ];
    var score_index = FischerHeunRMQ<FHRMQScore> {};
    assert(fhrmq_init(score_index, scores, fhrmq_less_score));
    var score_result = -1;
    assert(fhrmq_min_index(score_index, 1, 4, score_result, fhrmq_less_score) && score_result == 1);

    let empty_values: i64[>..] = [];
    var empty = FischerHeunRMQ<i64> {};
    assert(fhrmq_init(empty, empty_values, fhrmq_less_i64));
    var unchanged = 77;
    assert(!fhrmq_min_index(empty, 0, 0, unchanged, fhrmq_less_i64) && unchanged == 77);
    assert(!fhrmq_min_index(random_index, -1, 2, unchanged, fhrmq_less_i64) && unchanged == 77);
    assert(!fhrmq_min_index(random_index, 4, 3, unchanged, fhrmq_less_i64) && unchanged == 77);
    assert(!fhrmq_min_index(random_index, 0, randomized.len + 1, unchanged, fhrmq_less_i64) && unchanged == 77);
    print("Goose Fischer-Heun static RMQ: ok");
}
