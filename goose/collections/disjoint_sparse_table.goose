import std;

const MAX_DISJOINT_SPARSE_TABLE_SIZE: i64 = 9223372036854775807;

root struct DisjointSparseTable<T> {
    length: i64 = 0,
    levels: i64 = 0,
    identity: T = default<T>(),
    values: T[>..] = [],
    table: T[>..] = [],
}

// Copies input and builds O(1) range folds. Combine must be associative and
// identity must be its identity element. Returns false on backing-size overflow.
fn disjoint_sparse_table_init<T, Combine: fn(T, T) -> T>(index: DisjointSparseTable<T>&, input: T[:], identity: T) -> bool {
    var levels = 0;
    var span = 1;
    while span < input.len {
        if span > MAX_DISJOINT_SPARSE_TABLE_SIZE / 2 { return false; }
        span *= 2;
        levels += 1;
    }
    if levels > 0 && input.len > MAX_DISJOINT_SPARSE_TABLE_SIZE / levels { return false; }
    let table_length = input.len * levels;
    var values: T[>..] = [];
    for value in input { values.push(value); }
    var table: T[>..] = [];
    for _ in table_length { table.push(identity); }

    var half = 1;
    var level = 0;
    while level < levels {
        let block_size = half * 2;
        var block_start = 0;
        while block_start < input.len {
            var middle = block_start + half;
            if middle > input.len { middle = input.len; }
            var end = block_start + block_size;
            if end > input.len { end = input.len; }
            if middle > block_start {
                table[level * input.len + middle - 1] = values[middle - 1];
                var cursor = middle - 1;
                while cursor > block_start {
                    cursor -= 1;
                    table[level * input.len + cursor] = Combine(values[cursor], table[level * input.len + cursor + 1]);
                }
            }
            if middle < end {
                table[level * input.len + middle] = values[middle];
                var cursor = middle + 1;
                while cursor < end {
                    table[level * input.len + cursor] = Combine(table[level * input.len + cursor - 1], values[cursor]);
                    cursor += 1;
                }
            }
            block_start = end;
        }
        half *= 2;
        level += 1;
    }
    index.length = input.len;
    index.levels = levels;
    index.identity = identity;
    index.values = copy(values);
    index.table = copy(table);
    return true;
}

fn disjoint_sparse_table_len<T>(index: DisjointSparseTable<T>&) -> i64 { return index.length; }

fn disjoint_sparse_table_query<T, Combine: fn(T, T) -> T>(index: DisjointSparseTable<T>&, start: i64, end: i64, result: T&) -> bool {
    if start < 0 || start > end || end > index.length { return false; }
    if start == end { result = index.identity; return true; }
    if end - start == 1 { result = index.values[start]; return true; }
    var value = start ^ (end - 1);
    var level = -1;
    while value > 0 { value >>= 1; level += 1; }
    result = Combine(index.table[level * index.length + start], index.table[level * index.length + end - 1]);
    return true;
}

struct Affine { multiplier: i64, shift: i64 }

fn dst_sum_i64(a: i64, b: i64) -> i64 { return a + b; }
fn dst_compose_affine(first: Affine, second: Affine) -> Affine {
    return Affine { multiplier: first.multiplier * second.multiplier, shift: first.shift * second.multiplier + second.shift };
}

fn main() {
    var sums = DisjointSparseTable<i64> {};
    let input: i64[>..] = [2, -1, 7, 4, 3, 8, -2];
    assert(disjoint_sparse_table_init(sums, input, 0, dst_sum_i64));
    assert(disjoint_sparse_table_len(sums) == input.len);
    for start in input.len + 1 {
        var expected = 0;
        for end in start..input.len + 1 {
            if end > start { expected += input[end - 1]; }
            var result = 99;
            assert(disjoint_sparse_table_query(sums, start, end, result, dst_sum_i64));
            assert(result == expected);
        }
    }
    var invalid_result = 77;
    assert(!disjoint_sparse_table_query(sums, -1, 2, invalid_result, dst_sum_i64));
    assert(!disjoint_sparse_table_query(sums, 4, 3, invalid_result, dst_sum_i64));
    assert(invalid_result == 77);

    let transformations: Affine[>..] = [
        Affine { multiplier: 1, shift: 2 },
        Affine { multiplier: 3, shift: 1 },
        Affine { multiplier: 2, shift: -4 },
        Affine { multiplier: 1, shift: 5 },
        Affine { multiplier: 4, shift: 0 },
    ];
    var transforms = DisjointSparseTable<Affine> {};
    let identity = Affine { multiplier: 1, shift: 0 };
    assert(disjoint_sparse_table_init(transforms, transformations, identity, dst_compose_affine));
    for start in transformations.len + 1 {
        var expected = identity;
        for end in start..transformations.len + 1 {
            if end > start { expected = dst_compose_affine(expected, transformations[end - 1]); }
            var result = Affine { multiplier: 0, shift: 0 };
            assert(disjoint_sparse_table_query(transforms, start, end, result, dst_compose_affine));
            assert(result.multiplier == expected.multiplier && result.shift == expected.shift);
        }
    }

    var empty = DisjointSparseTable<i64> {};
    let no_values: i64[>..] = [];
    assert(disjoint_sparse_table_init(empty, no_values, 17, dst_sum_i64));
    var empty_result = 0;
    assert(disjoint_sparse_table_query(empty, 0, 0, empty_result, dst_sum_i64) && empty_result == 17);
    print("Goose generic disjoint sparse table: ok");
}
