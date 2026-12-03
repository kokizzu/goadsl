import std;

root struct Fenwick<T> {
    length: i64 = 0,
    zero: T = default<T>(),
    values: T[>..] = [],
}

fn fenwick_init<T>(tree: Fenwick<T>&, length: i64, zero: T) -> bool {
    if length < 0 { return false; }
    tree.length = length;
    tree.zero = zero;
    tree.values = [];
    var index = 0;
    while index <= length {
        tree.values.push(zero);
        index += 1;
    }
    return true;
}

fn fenwick_len<T>(tree: Fenwick<T>&) -> i64 { return tree.length; }

fn fenwick_add<T, Add: fn(T, T) -> T>(tree: Fenwick<T>&, index: i64, delta: T) -> bool {
    if index < 0 || index >= tree.length { return false; }
    var cursor = index + 1;
    while cursor <= tree.length {
        tree.values[cursor] = Add(tree.values[cursor], delta);
        cursor += cursor & -cursor;
    }
    return true;
}

fn fenwick_prefix<T, Add: fn(T, T) -> T>(tree: Fenwick<T>&, end: i64) -> T {
    assert(end >= 0 && end <= tree.length);
    var result = tree.zero;
    var cursor = end;
    while cursor > 0 {
        result = Add(result, tree.values[cursor]);
        cursor -= cursor & -cursor;
    }
    return result;
}

fn fenwick_range<T, Add: fn(T, T) -> T, Sub: fn(T, T) -> T>(tree: Fenwick<T>&, start: i64, end: i64) -> T {
    assert(start >= 0 && start <= end && end <= tree.length);
    return Sub(fenwick_prefix(tree, end, Add), fenwick_prefix(tree, start, Add));
}

fn add_i64(a: i64, b: i64) -> i64 { return a + b; }
fn subtract_i64(a: i64, b: i64) -> i64 { return a - b; }

fn main() {
    var frequencies = Fenwick<i64> {};
    assert(fenwick_init(frequencies, 8, 0));
    for index in 8 { assert(fenwick_add(frequencies, index, index + 1, add_i64)); }
    assert(fenwick_len(frequencies) == 8);
    assert(fenwick_prefix(frequencies, 0, add_i64) == 0);
    assert(fenwick_prefix(frequencies, 3, add_i64) == 6);
    assert(fenwick_prefix(frequencies, 8, add_i64) == 36);
    assert(fenwick_range(frequencies, 2, 5, add_i64, subtract_i64) == 12);
    assert(fenwick_range(frequencies, 5, 5, add_i64, subtract_i64) == 0);
    assert(fenwick_add(frequencies, 1, -2, add_i64));
    assert(fenwick_range(frequencies, 1, 3, add_i64, subtract_i64) == 3);
    assert(!fenwick_add(frequencies, -1, 1, add_i64));
    assert(!fenwick_add(frequencies, 8, 1, add_i64));

    var empty = Fenwick<i64> {};
    assert(!fenwick_init(empty, -1, 0));
    assert(fenwick_init(empty, 0, 0));
    assert(fenwick_prefix(empty, 0, add_i64) == 0);
    assert(!fenwick_add(empty, 0, 1, add_i64));
    print("Goose generic Fenwick tree: ok");
}
