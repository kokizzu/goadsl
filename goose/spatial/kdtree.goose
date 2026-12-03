import std;
import math;

const KD_MAX_FINITE: f64 = 1.7976931348623157e308;

root struct KDTree<T> {
    dimensions: i64 = 0,
    length: i64 = 0,
    root: i64 = -1,
    values: T[>..] = [],
    coordinates: f64[>..] = [],
    axes: i64[>..] = [],
    left: i64[>..] = [],
    right: i64[>..] = [],
}
struct KDNearest { index: i64 = -1, distance: f64 = 0.0, found: bool = false }

fn kd_point_less<T>(tree: KDTree<T>&, left_index: i64, right_index: i64, axis: i64) -> bool {
    let left_coordinate = tree.coordinates[left_index * tree.dimensions + axis];
    let right_coordinate = tree.coordinates[right_index * tree.dimensions + axis];
    if left_coordinate != right_coordinate { return left_coordinate < right_coordinate; }
    return left_index < right_index;
}

fn kd_select<T>(tree: KDTree<T>&, order: i64[>..]&, start: i64, end: i64, nth: i64, axis: i64) {
    var low = start;
    var high = end;
    while high - low > 1 {
        let pivot = order[low + (high - low) / 2];
        var less_end = low;
        var current = low;
        var greater_start = high;
        while current < greater_start {
            if kd_point_less(tree, order[current], pivot, axis) {
                swap(order[less_end], order[current]);
                less_end += 1;
                current += 1;
            } else if kd_point_less(tree, pivot, order[current], axis) {
                greater_start -= 1;
                swap(order[current], order[greater_start]);
            } else {
                current += 1;
            }
        }
        if nth < less_end { high = less_end; }
        else if nth >= greater_start { low = greater_start; }
        else { return; }
    }
}

recursive fn kd_build<T>(tree: KDTree<T>&, order: i64[>..]&, start: i64, end: i64, depth: i64) -> i64 {
    if start >= end { return -1; }
    let axis = depth % tree.dimensions;
    let middle = start + (end - start) / 2;
    kd_select(tree, order, start, end, middle, axis);
    let index = order[middle];
    tree.axes[index] = axis;
    tree.left[index] = kd_build(tree, order, start, middle, depth + 1);
    tree.right[index] = kd_build(tree, order, middle + 1, end, depth + 1);
    return index;
}

fn kd_build_tree<T>(dimensions: i64, coordinates: f64[>..]&, values: T[>..]&, tree: KDTree<T>&) -> bool {
    if dimensions <= 0 || coordinates.len != values.len * dimensions { return false; }
    for coordinate in coordinates {
        if !(coordinate == coordinate && coordinate >= -KD_MAX_FINITE && coordinate <= KD_MAX_FINITE) { return false; }
    }
    tree.dimensions = dimensions;
    tree.length = values.len;
    tree.root = -1;
    tree.values = [];
    tree.coordinates = [];
    tree.axes = [];
    tree.left = [];
    tree.right = [];
    var order: i64[>..] = [];
    for index in values.len {
        tree.values.push(values[index]);
        tree.axes.push(0);
        tree.left.push(-1);
        tree.right.push(-1);
        order.push(index);
    }
    for coordinate in coordinates {
        tree.coordinates.push(coordinate);
    }
    tree.root = kd_build(tree, order, 0, order.len, 0);
    return true;
}

recursive fn kd_range_visit<T>(tree: KDTree<T>&, node_index: i64, minimum: f64[>..]&, maximum: f64[>..]&, output: i64[>..]&) {
    if node_index < 0 { return; }
    var inside = true;
    for axis in tree.dimensions {
        let coordinate = tree.coordinates[node_index * tree.dimensions + axis];
        if coordinate < minimum[axis] || coordinate > maximum[axis] { inside = false; break; }
    }
    if inside { output.push(node_index); }
    let axis = tree.axes[node_index];
    let split = tree.coordinates[node_index * tree.dimensions + axis];
    if minimum[axis] <= split { kd_range_visit(tree, tree.left[node_index], minimum, maximum, output); }
    if maximum[axis] >= split { kd_range_visit(tree, tree.right[node_index], minimum, maximum, output); }
}

fn kd_range<T>(tree: KDTree<T>&, minimum: f64[>..]&, maximum: f64[>..]&, output: i64[>..]&) -> bool {
    output = [];
    if tree.dimensions <= 0 || minimum.len != tree.dimensions || maximum.len != tree.dimensions { return false; }
    for axis in tree.dimensions {
        if !(minimum[axis] == minimum[axis] && maximum[axis] == maximum[axis]
            && minimum[axis] >= -KD_MAX_FINITE && minimum[axis] <= KD_MAX_FINITE
            && maximum[axis] >= -KD_MAX_FINITE && maximum[axis] <= KD_MAX_FINITE
            && minimum[axis] <= maximum[axis]) { return false; }
    }
    kd_range_visit(tree, tree.root, minimum, maximum, output);
    return true;
}

fn kd_distance<T>(tree: KDTree<T>&, index: i64, query: f64[>..]&) -> f64 {
    var distance = 0.0;
    for axis in tree.dimensions {
        distance = hypot(distance, tree.coordinates[index * tree.dimensions + axis] - query[axis]);
    }
    return distance;
}

recursive fn kd_nearest_visit<T>(tree: KDTree<T>&, node_index: i64, query: f64[>..]&, result: KDNearest&) {
    if node_index < 0 { return; }
    let distance = kd_distance(tree, node_index, query);
    if !result.found || distance < result.distance || (distance == result.distance && node_index < result.index) {
        result.index = node_index;
        result.distance = distance;
        result.found = true;
    }
    let axis = tree.axes[node_index];
    let split = tree.coordinates[node_index * tree.dimensions + axis];
    let delta = query[axis] - split;
    var near = tree.left[node_index];
    var far = tree.right[node_index];
    if delta > 0.0 { near = tree.right[node_index]; far = tree.left[node_index]; }
    kd_nearest_visit(tree, near, query, result);
    if abs(delta) <= result.distance { kd_nearest_visit(tree, far, query, result); }
}

fn kd_nearest<T>(tree: KDTree<T>&, query: f64[>..]&, result: KDNearest&) -> bool {
    result = KDNearest {};
    if tree.dimensions <= 0 || query.len != tree.dimensions { return false; }
    for coordinate in query {
        if !(coordinate == coordinate && coordinate >= -KD_MAX_FINITE && coordinate <= KD_MAX_FINITE) { return false; }
    }
    result = KDNearest { index: -1, distance: 0.0, found: false };
    kd_nearest_visit(tree, tree.root, query, result);
    return true;
}

fn main() {
    var coordinates: f64[>..] = [];
    var values: i64[>..] = [];
    var state: i64 = 1975;
    for i in 600 {
        state = (state * 1103515245 + 12345) & 2147483647;
        coordinates.push((state % 81) - 40);
        state = (state * 1103515245 + 12345) & 2147483647;
        coordinates.push((state % 81) - 40);
        state = (state * 1103515245 + 12345) & 2147483647;
        coordinates.push((state % 81) - 40);
        values.push(i);
    }
    var tree = KDTree<i64> {};
    assert(kd_build_tree(3, coordinates, values, tree));
    assert(tree.length == 600 && tree.dimensions == 3);

    let minimum: f64[>..] = [-10.0, -15.0, -8.0];
    let maximum: f64[>..] = [12.0, 9.0, 20.0];
    var ranged: i64[>..] = [];
    assert(kd_range(tree, minimum, maximum, ranged));
    var expected_count = 0;
    var seen: bool[>..] = [];
    for _ in values.len { seen.push(false); }
    for point in values.len {
        let x = coordinates[point * 3];
        let y = coordinates[point * 3 + 1];
        let z = coordinates[point * 3 + 2];
        if x >= minimum[0] && x <= maximum[0] && y >= minimum[1] && y <= maximum[1] && z >= minimum[2] && z <= maximum[2] { expected_count += 1; }
    }
    assert(ranged.len == expected_count);
    for point in ranged {
        assert(!seen[point]);
        seen[point] = true;
        assert(tree.coordinates[point * 3] >= minimum[0] && tree.coordinates[point * 3] <= maximum[0]);
        assert(tree.coordinates[point * 3 + 1] >= minimum[1] && tree.coordinates[point * 3 + 1] <= maximum[1]);
        assert(tree.coordinates[point * 3 + 2] >= minimum[2] && tree.coordinates[point * 3 + 2] <= maximum[2]);
    }
    for point in values.len {
        let x = coordinates[point * 3];
        let y = coordinates[point * 3 + 1];
        let z = coordinates[point * 3 + 2];
        let expected = x >= minimum[0] && x <= maximum[0] && y >= minimum[1] && y <= maximum[1] && z >= minimum[2] && z <= maximum[2];
        assert(seen[point] == expected);
    }

    for _ in 100 {
        state = (state * 1103515245 + 12345) & 2147483647;
        let qx = ((state % 121) - 60) as! f64;
        state = (state * 1103515245 + 12345) & 2147483647;
        let qy = ((state % 121) - 60) as! f64;
        state = (state * 1103515245 + 12345) & 2147483647;
        let qz = ((state % 121) - 60) as! f64;
        let query: f64[>..] = [qx, qy, qz];
        var nearest = KDNearest {};
        assert(kd_nearest(tree, query, nearest) && nearest.found);
        var brute = 1.0e300;
        for point in values.len {
            var distance = 0.0;
            distance = hypot(distance, coordinates[point * 3] - qx);
            distance = hypot(distance, coordinates[point * 3 + 1] - qy);
            distance = hypot(distance, coordinates[point * 3 + 2] - qz);
            if distance < brute { brute = distance; }
        }
        assert(nearest.distance == brute);
    }
    let duplicate_coordinates: f64[>..] = [0.0, 0.0, 0.0, 0.0, 1.0, 1.0];
    let duplicate_values: i64[>..] = [10, 11, 12];
    var duplicate_tree = KDTree<i64> {};
    assert(kd_build_tree(2, duplicate_coordinates, duplicate_values, duplicate_tree));
    let duplicate_minimum: f64[>..] = [0.0, 0.0];
    let duplicate_maximum: f64[>..] = [0.0, 0.0];
    let duplicate_query: f64[>..] = [0.0, 0.0];
    let reversed_minimum: f64[>..] = [2.0, 0.0];
    let reversed_maximum: f64[>..] = [1.0, 1.0];
    let wrong_query: f64[>..] = [0.0];
    assert(kd_range(duplicate_tree, duplicate_minimum, duplicate_maximum, ranged) && ranged.len == 2);
    var exact = KDNearest {};
    assert(kd_nearest(duplicate_tree, duplicate_query, exact));
    assert(exact.found && exact.distance == 0.0 && duplicate_tree.values[exact.index] == 10);
    assert(!kd_range(duplicate_tree, reversed_minimum, reversed_maximum, ranged));
    assert(!kd_nearest(duplicate_tree, wrong_query, exact));

    var copied_coordinates: f64[>..] = [1.0, 2.0];
    var copied_values: i64[>..] = [42];
    var copied_tree = KDTree<i64> {};
    assert(kd_build_tree(2, copied_coordinates, copied_values, copied_tree));
    copied_coordinates[0] = 99.0;
    copied_values[0] = 9;
    let original_query: f64[>..] = [1.0, 2.0];
    assert(kd_nearest(copied_tree, original_query, exact));
    assert(copied_tree.values[exact.index] == 42 && copied_tree.coordinates[exact.index * 2] == 1.0);
    let nan_coordinate = sqrt(-1.0);
    let invalid_coordinates: f64[>..] = [nan_coordinate, 2.0];
    let one_value: i64[>..] = [7];
    assert(!kd_build_tree(2, invalid_coordinates, one_value, copied_tree));
    assert(copied_tree.length == 1 && copied_tree.values[0] == 42);
    let invalid_query: f64[>..] = [nan_coordinate, 2.0];
    assert(!kd_nearest(copied_tree, invalid_query, exact));

    var empty = KDTree<i64> {};
    var empty_coordinates: f64[>..] = [];
    var empty_values: i64[>..] = [];
    assert(kd_build_tree(2, empty_coordinates, empty_values, empty));
    assert(kd_nearest(empty, duplicate_query, exact) && !exact.found);
    assert(!kd_build_tree(0, empty_coordinates, empty_values, empty));
    print("Goose generic k-d tree: ok");
}
