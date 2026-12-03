import std;

const MAX_SEGMENT_TREE_SIZE: i64 = 4611686018427387903;

root struct SegmentTree<T> {
    length: i64 = 0,
    size: i64 = 1,
    zero: T = default<T>(),
    values: T[>..] = [],
}

fn segment_tree_init<T, Combine: fn(T, T) -> T>(tree: SegmentTree<T>&, input: T[:], zero: T) -> bool {
    var size = 1;
    while size < input.len {
        if size > MAX_SEGMENT_TREE_SIZE / 2 { return false; }
        size *= 2;
    }
    if size > MAX_SEGMENT_TREE_SIZE / 2 { return false; }
    tree.length = input.len;
    tree.size = size;
    tree.zero = zero;
    tree.values = [];
    var index = 0;
    while index < size * 2 {
        tree.values.push(zero);
        index += 1;
    }
    for i in input.len { tree.values[size + i] = input[i]; }
    var node = size - 1;
    while node > 0 {
        tree.values[node] = Combine(tree.values[node * 2], tree.values[node * 2 + 1]);
        node -= 1;
    }
    return true;
}

fn segment_tree_len<T>(tree: SegmentTree<T>&) -> i64 { return tree.length; }

fn segment_tree_set<T, Combine: fn(T, T) -> T>(tree: SegmentTree<T>&, index: i64, value: T) -> bool {
    if index < 0 || index >= tree.length { return false; }
    var node = index + tree.size;
    tree.values[node] = value;
    node /= 2;
    while node > 0 {
        tree.values[node] = Combine(tree.values[node * 2], tree.values[node * 2 + 1]);
        node /= 2;
    }
    return true;
}

fn segment_tree_get<T>(tree: SegmentTree<T>&, index: i64, value: T&) -> bool {
    if index < 0 || index >= tree.length { return false; }
    value = tree.values[index + tree.size];
    return true;
}

fn segment_tree_prod<T, Combine: fn(T, T) -> T>(tree: SegmentTree<T>&, start: i64, end: i64, result: T&) -> bool {
    if start < 0 || start > end || end > tree.length { return false; }
    var left_value = tree.zero;
    var right_value = tree.zero;
    var left = start + tree.size;
    var right = end + tree.size;
    while left < right {
        if (left & 1) != 0 {
            left_value = Combine(left_value, tree.values[left]);
            left += 1;
        }
        if (right & 1) != 0 {
            right -= 1;
            right_value = Combine(tree.values[right], right_value);
        }
        left /= 2;
        right /= 2;
    }
    result = Combine(left_value, right_value);
    return true;
}

fn segment_tree_all<T>(tree: SegmentTree<T>&) -> T { return tree.values[1]; }

fn segment_tree_max_right<T, Combine: fn(T, T) -> T, Predicate: fn(T) -> bool>(tree: SegmentTree<T>&, start: i64) -> i64 {
    assert(start >= 0 && start <= tree.length && Predicate(tree.zero));
    if start == tree.length { return tree.length; }
    var position = start + tree.size;
    var aggregate = tree.zero;
    loop {
        while (position & 1) == 0 { position /= 2; }
        let candidate = Combine(aggregate, tree.values[position]);
        if !Predicate(candidate) {
            while position < tree.size {
                position *= 2;
                let left_candidate = Combine(aggregate, tree.values[position]);
                if Predicate(left_candidate) { aggregate = left_candidate; position += 1; }
            }
            return position - tree.size;
        }
        aggregate = candidate;
        position += 1;
        if (position & -position) == position { break; }
    }
    return tree.length;
}

fn segment_tree_min_left<T, Combine: fn(T, T) -> T, Predicate: fn(T) -> bool>(tree: SegmentTree<T>&, end: i64) -> i64 {
    assert(end >= 0 && end <= tree.length && Predicate(tree.zero));
    if end == 0 { return 0; }
    var position = end + tree.size;
    var aggregate = tree.zero;
    loop {
        position -= 1;
        while position > 1 && (position & 1) != 0 { position /= 2; }
        let candidate = Combine(tree.values[position], aggregate);
        if !Predicate(candidate) {
            while position < tree.size {
                position = position * 2 + 1;
                let right_candidate = Combine(tree.values[position], aggregate);
                if Predicate(right_candidate) { aggregate = right_candidate; position -= 1; }
            }
            return position + 1 - tree.size;
        }
        aggregate = candidate;
        if (position & -position) == position { break; }
    }
    return 0;
}

struct Affine { multiplier: i64, shift: i64 }

fn sum_i64(a: i64, b: i64) -> i64 { return a + b; }
fn sum_around_seven_i64(a: i64, b: i64) -> i64 { return a + b - 7; }
fn sum_at_most_four(sum: i64) -> bool { return sum <= 4; }
fn compose_affine(first: Affine, second: Affine) -> Affine {
    return Affine { multiplier: first.multiplier * second.multiplier, shift: first.shift * second.multiplier + second.shift };
}

fn main() {
    var sums = SegmentTree<i64> {};
    let input: i64[>..] = [2, 1, 3, 0, 4, 2];
    assert(segment_tree_init(sums, input, 0, sum_i64));
    var result = -1;
    assert(segment_tree_prod(sums, 0, 6, result, sum_i64) && result == 12);
    assert(segment_tree_prod(sums, 2, 5, result, sum_i64) && result == 7);
    assert(segment_tree_prod(sums, 4, 4, result, sum_i64) && result == 0);
    assert(segment_tree_all(sums) == 12 && segment_tree_len(sums) == 6);
    assert(segment_tree_max_right(sums, 1, sum_i64, sum_at_most_four) == 4);
    assert(segment_tree_min_left(sums, 5, sum_i64, sum_at_most_four) == 3);
    var point = -1;
    assert(segment_tree_get(sums, 2, point) && point == 3);
    assert(segment_tree_set(sums, 2, 1, sum_i64));
    assert(segment_tree_get(sums, 2, point) && point == 1);
    assert(!segment_tree_set(sums, 6, 0, sum_i64));
    assert(!segment_tree_prod(sums, -1, 2, result, sum_i64));

    var transforms = SegmentTree<Affine> {};
    let functions: Affine[>..] = [
        Affine { multiplier: 1, shift: 1 },
        Affine { multiplier: 2, shift: 0 },
        Affine { multiplier: 1, shift: 3 },
    ];
    assert(segment_tree_init(transforms, functions, Affine { multiplier: 1, shift: 0 }, compose_affine));
    var composed = Affine { multiplier: 0, shift: 0 };
    assert(segment_tree_prod(transforms, 0, 2, composed, compose_affine));
    assert(composed.multiplier == 2 && composed.shift == 2);
    let total = segment_tree_all(transforms);
    assert(total.multiplier == 2 && total.shift == 5);

    var empty = SegmentTree<i64> {};
    let none: i64[>..] = [];
    assert(segment_tree_init(empty, none, 7, sum_around_seven_i64));
    assert(segment_tree_all(empty) == 7);
    assert(segment_tree_prod(empty, 0, 0, result, sum_around_seven_i64) && result == 7);
    assert(!segment_tree_set(empty, 0, 1, sum_i64));
    print("Goose generic segment tree: ok");
}
