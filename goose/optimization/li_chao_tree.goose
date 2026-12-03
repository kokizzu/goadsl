import std;

const LI_CHAO_MAX_INT: i64 = 9223372036854775807;
const LI_CHAO_MIN_INT: i64 = -9223372036854775807 - 1;
const LI_CHAO_MAX_COORDINATES: i64 = 2305843009213693951;

struct LiChaoLine { slope: i64, intercept: i64 }

root struct MinLiChaoTree {
    coordinates: i64[>..] = [],
    lines: LiChaoLine[>..] = [],
    present: bool[>..] = [],
}

// Coordinates must be strictly increasing. The tree owns a copy. Empty
// coordinate sets are valid but cannot accept lines or answer queries.
fn li_chao_init(tree: MinLiChaoTree&, coordinates: i64[:]) -> bool {
    if coordinates.len > LI_CHAO_MAX_COORDINATES { return false; }
    for index in 1..coordinates.len {
        if coordinates[index - 1] >= coordinates[index] { return false; }
    }
    tree.coordinates = [];
    for coordinate in coordinates { tree.coordinates.push(coordinate); }
    tree.lines = [];
    tree.present = [];
    for _ in 4 * coordinates.len {
        tree.lines.push(LiChaoLine { slope: 0, intercept: 0 });
        tree.present.push(false);
    }
    return true;
}

fn li_chao_len(tree: MinLiChaoTree&) -> i64 { return tree.coordinates.len; }

fn li_chao_checked_multiply(first: i64, second: i64, result: i64&) -> bool {
    if first == 0 || second == 0 { result = 0; return true; }
    if first > 0 {
        if second > 0 && first > LI_CHAO_MAX_INT / second { return false; }
        if second < 0 && second < LI_CHAO_MIN_INT / first { return false; }
    } else if second > 0 {
        if first < LI_CHAO_MIN_INT / second { return false; }
    } else if first < LI_CHAO_MAX_INT / second {
        return false;
    }
    result = first * second;
    return true;
}

fn li_chao_checked_add(first: i64, second: i64, result: i64&) -> bool {
    if second > 0 && first > LI_CHAO_MAX_INT - second { return false; }
    if second < 0 && first < LI_CHAO_MIN_INT - second { return false; }
    result = first + second;
    return true;
}

fn li_chao_evaluate(line: LiChaoLine, x: i64, result: i64&) -> bool {
    var product = 0;
    if !li_chao_checked_multiply(line.slope, x, product) { return false; }
    return li_chao_checked_add(product, line.intercept, result);
}

fn li_chao_line_less_at(first: LiChaoLine, second: LiChaoLine, x: i64) -> bool {
    var first_value = 0;
    var second_value = 0;
    assert(li_chao_evaluate(first, x, first_value));
    assert(li_chao_evaluate(second, x, second_value));
    return first_value < second_value;
}

// Adds Slope*x+Intercept in O(log n). False means the domain is empty or
// endpoint evaluation would overflow i64; failed additions leave the tree
// unchanged.
fn li_chao_add_line(tree: MinLiChaoTree&, line: LiChaoLine) -> bool {
    if tree.coordinates.len == 0 { return false; }
    var endpoint = 0;
    if !li_chao_evaluate(line, tree.coordinates[0], endpoint) { return false; }
    if !li_chao_evaluate(line, tree.coordinates[tree.coordinates.len - 1], endpoint) { return false; }

    var candidate_line = line;
    var node = 1;
    var left = 0;
    var right = tree.coordinates.len;
    while true {
        if !tree.present[node] {
            tree.lines[node] = candidate_line;
            tree.present[node] = true;
            return true;
        }
        let middle = left + (right - left) / 2;
        let current = tree.lines[node];
        let left_better = li_chao_line_less_at(candidate_line, current, tree.coordinates[left]);
        let middle_better = li_chao_line_less_at(candidate_line, current, tree.coordinates[middle]);
        if middle_better {
            tree.lines[node] = candidate_line;
            candidate_line = current;
        }
        if right - left == 1 { return true; }
        if left_better != middle_better {
            node *= 2;
            right = middle;
        } else {
            node = node * 2 + 1;
            left = middle;
        }
    }
    return false;
}

// Returns false when x is not one of the configured coordinates or no line
// has been inserted. On failure, result is unchanged.
fn li_chao_query(tree: MinLiChaoTree&, x: i64, result: i64&) -> bool {
    var low = 0;
    var high = tree.coordinates.len;
    while low < high {
        let middle = low + (high - low) / 2;
        if tree.coordinates[middle] < x { low = middle + 1; }
        else { high = middle; }
    }
    if low >= tree.coordinates.len || tree.coordinates[low] != x { return false; }
    let query_index = low;

    var node = 1;
    var left = 0;
    var right = tree.coordinates.len;
    var found = false;
    var minimum = 0;
    while true {
        if tree.present[node] {
            var value = 0;
            assert(li_chao_evaluate(tree.lines[node], x, value));
            if !found || value < minimum { minimum = value; found = true; }
        }
        if right - left == 1 { break; }
        let middle = left + (right - left) / 2;
        if query_index < middle { node *= 2; right = middle; }
        else { node = node * 2 + 1; left = middle; }
    }
    if !found { return false; }
    result = minimum;
    return true;
}

fn main() {
    let coordinates: i64[>..] = [-10, -3, 0, 2, 11];
    var tree = MinLiChaoTree {};
    assert(li_chao_init(tree, coordinates) && li_chao_len(tree) == 5);
    let lines: LiChaoLine[>..] = [
        LiChaoLine { slope: 1, intercept: 0 },
        LiChaoLine { slope: -1, intercept: 0 },
        LiChaoLine { slope: 2, intercept: -10 },
        LiChaoLine { slope: 0, intercept: -4 },
    ];
    for line in lines { assert(li_chao_add_line(tree, line)); }
    for x in coordinates {
        var expected = 0;
        var has_expected = false;
        for line in lines {
            var value = 0;
            assert(li_chao_evaluate(line, x, value));
            if !has_expected || value < expected { expected = value; has_expected = true; }
        }
        var result = 99;
        assert(li_chao_query(tree, x, result) && result == expected);
    }
    var retained = 77;
    assert(!li_chao_query(tree, 1, retained) && retained == 77);

    let overflow_coordinates: i64[>..] = [0, 1, 2];
    var overflow_tree = MinLiChaoTree {};
    assert(li_chao_init(overflow_tree, overflow_coordinates));
    assert(li_chao_add_line(overflow_tree, LiChaoLine { slope: 0, intercept: 7 }));
    assert(!li_chao_add_line(overflow_tree, LiChaoLine { slope: LI_CHAO_MAX_INT, intercept: 0 }));
    assert(!li_chao_add_line(overflow_tree, LiChaoLine { slope: 1, intercept: LI_CHAO_MAX_INT }));
    assert(li_chao_query(overflow_tree, 2, retained) && retained == 7);

    let invalid_coordinates: i64[>..] = [1, 1];
    assert(!li_chao_init(overflow_tree, invalid_coordinates));
    assert(li_chao_query(overflow_tree, 2, retained) && retained == 7);
    let empty_coordinates: i64[>..] = [];
    var empty = MinLiChaoTree {};
    assert(li_chao_init(empty, empty_coordinates));
    assert(!li_chao_add_line(empty, LiChaoLine { slope: 1, intercept: 0 }));
    assert(!li_chao_query(empty, 0, retained) && retained == 7);

    for trial in 32 {
        var sample_coordinates: i64[>..] = [];
        var x = -40;
        for index in 25 {
            x += (trial + index) % 4 + 1;
            sample_coordinates.push(x);
        }
        var sample_tree = MinLiChaoTree {};
        assert(li_chao_init(sample_tree, sample_coordinates));
        var sample_lines: LiChaoLine[>..] = [];
        for index in 40 {
            let slope = (trial * 37 + index * 19) % 401 - 200;
            let intercept = (trial * 53 + index * 29) % 2001 - 1000;
            let line = LiChaoLine { slope: slope, intercept: intercept };
            assert(li_chao_add_line(sample_tree, line));
            sample_lines.push(line);
            for coordinate in sample_coordinates {
                var expected = 0;
                var has_expected = false;
                for candidate in sample_lines {
                    var value = 0;
                    assert(li_chao_evaluate(candidate, coordinate, value));
                    if !has_expected || value < expected { expected = value; has_expected = true; }
                }
                var result = 123;
                assert(li_chao_query(sample_tree, coordinate, result) && result == expected);
            }
        }
    }
    print("Goose discrete minimum Li Chao tree: ok");
}
