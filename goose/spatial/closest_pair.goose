import std;

const CLOSEST_COORDINATE_LIMIT: i64 = 1000000000;

struct IntPoint2 { x: i64, y: i64 }
struct ClosestPairResult { found: bool, first: IntPoint2, second: IntPoint2, squared_distance: i64 }

fn closest_point_valid(point: IntPoint2) -> bool {
    return point.x >= -CLOSEST_COORDINATE_LIMIT && point.x <= CLOSEST_COORDINATE_LIMIT
        && point.y >= -CLOSEST_COORDINATE_LIMIT && point.y <= CLOSEST_COORDINATE_LIMIT;
}

fn closest_point_less(left: IntPoint2, right: IntPoint2) -> bool {
    if left.x != right.x { return left.x < right.x; }
    return left.y < right.y;
}

fn closest_point_equal(left: IntPoint2, right: IntPoint2) -> bool {
    return left.x == right.x && left.y == right.y;
}

fn closest_point_y_less(left: IntPoint2, right: IntPoint2) -> bool {
    if left.y != right.y { return left.y < right.y; }
    return left.x < right.x;
}

fn closest_sift_down(points: IntPoint2[>..]&, root_start: i64, end: i64) {
    var root = root_start;
    loop {
        let left = root * 2 + 1;
        if left >= end { return; }
        var child = left;
        if left + 1 < end && closest_point_less(points[child], points[left + 1]) { child = left + 1; }
        if !closest_point_less(points[root], points[child]) { return; }
        swap(points[root], points[child]);
        root = child;
    }
}

fn closest_sort_x(points: IntPoint2[>..]&) {
    var root = points.len / 2;
    while root > 0 {
        root -= 1;
        closest_sift_down(points, root, points.len);
    }
    var end = points.len;
    while end > 1 {
        end -= 1;
        swap(points[0], points[end]);
        closest_sift_down(points, 0, end);
    }
}

fn closest_make_pair(first_start: IntPoint2, second_start: IntPoint2) -> ClosestPairResult {
    var first = first_start;
    var second = second_start;
    if closest_point_less(second, first) { swap(first, second); }
    let dx = second.x - first.x;
    let dy = second.y - first.y;
    return ClosestPairResult { found: true, first: first, second: second, squared_distance: dx * dx + dy * dy };
}

fn closest_result_less(left: ClosestPairResult, right: ClosestPairResult) -> bool {
    if !closest_point_equal(left.first, right.first) { return closest_point_less(left.first, right.first); }
    return closest_point_less(left.second, right.second);
}

fn closest_better(left: ClosestPairResult, right: ClosestPairResult) -> ClosestPairResult {
    if !right.found { return left; }
    if !left.found || right.squared_distance < left.squared_distance
        || (right.squared_distance == left.squared_distance && closest_result_less(right, left)) {
        return right;
    }
    return left;
}

recursive fn closest_divide(points: IntPoint2[>..]&, scratch: IntPoint2[>..]&, low: i64, high: i64) -> ClosestPairResult {
    if high - low <= 3 {
        var best = ClosestPairResult { found: false, first: IntPoint2 { x: 0, y: 0 }, second: IntPoint2 { x: 0, y: 0 }, squared_distance: 0 };
        for i in low..high {
            for j in (i + 1)..high {
                best = closest_better(best, closest_make_pair(points[i], points[j]));
            }
        }
        var i = low + 1;
        while i < high {
            let point = points[i];
            var at = i;
            while at > low && closest_point_y_less(point, points[at - 1]) {
                points[at] = points[at - 1];
                at -= 1;
            }
            points[at] = point;
            i += 1;
        }
        return best;
    }

    let middle = low + (high - low) / 2;
    let middle_x = points[middle].x;
    let left = closest_divide(points, scratch, low, middle);
    let right = closest_divide(points, scratch, middle, high);
    var best = closest_better(left, right);

    var left_index = low;
    var right_index = middle;
    var output_index = low;
    while left_index < middle || right_index < high {
        if right_index >= high || (left_index < middle && closest_point_y_less(points[left_index], points[right_index])) {
            scratch[output_index] = points[left_index];
            left_index += 1;
        } else {
            scratch[output_index] = points[right_index];
            right_index += 1;
        }
        output_index += 1;
    }
    for index in low..high { points[index] = scratch[index]; }

    var strip_length = 0;
    for index in low..high {
        let dx = points[index].x - middle_x;
        if dx * dx <= best.squared_distance {
            scratch[low + strip_length] = points[index];
            strip_length += 1;
        }
    }
    for first_index in strip_length {
        var second_index = first_index + 1;
        while second_index < strip_length {
            let dy = scratch[low + second_index].y - scratch[low + first_index].y;
            if dy * dy > best.squared_distance { break; }
            best = closest_better(best, closest_make_pair(scratch[low + first_index], scratch[low + second_index]));
            second_index += 1;
        }
    }
    return best;
}

// Returns the closest coordinate pair in O(n log n) time and O(n) space.
// Equal-distance pairs use lexicographic endpoint order. Returns false without
// changing output if a coordinate is outside ±1e9. Fewer than two inputs
// succeed with found=false. Identical coordinates produce distance zero.
fn closest_pair(points: IntPoint2[:], output: ClosestPairResult&) -> bool {
    var ordered: IntPoint2[>..] = [];
    for point in points {
        if !closest_point_valid(point) { return false; }
        ordered.push(point);
    }
    if ordered.len < 2 {
        output = ClosestPairResult { found: false, first: IntPoint2 { x: 0, y: 0 }, second: IntPoint2 { x: 0, y: 0 }, squared_distance: 0 };
        return true;
    }
    closest_sort_x(ordered);
    for i in 1..ordered.len {
        if closest_point_equal(ordered[i], ordered[i - 1]) {
            output = closest_make_pair(ordered[i], ordered[i]);
            return true;
        }
    }
    var scratch: IntPoint2[>..] = [];
    scratch.resize(ordered.len, IntPoint2 { x: 0, y: 0 });
    let result = closest_divide(ordered, scratch, 0, ordered.len);
    output = result;
    return true;
}

fn main() {
    let square: IntPoint2[>..] = [
        IntPoint2 { x: 1, y: 1 }, IntPoint2 { x: 0, y: 1 },
        IntPoint2 { x: 1, y: 0 }, IntPoint2 { x: 0, y: 0 },
    ];
    var result = ClosestPairResult { found: false, first: IntPoint2 { x: 9, y: 9 }, second: IntPoint2 { x: 9, y: 9 }, squared_distance: 9 };
    assert(closest_pair(square, result));
    assert(result.found && result.first.x == 0 && result.first.y == 0);
    assert(result.second.x == 0 && result.second.y == 1 && result.squared_distance == 1);

    let duplicates: IntPoint2[>..] = [
        IntPoint2 { x: 5, y: 5 }, IntPoint2 { x: -2, y: 0 },
        IntPoint2 { x: 5, y: 5 }, IntPoint2 { x: -2, y: 0 },
    ];
    assert(closest_pair(duplicates, result));
    assert(result.found && result.first.x == -2 && result.second.x == -2 && result.squared_distance == 0);

    let none: IntPoint2[>..] = [];
    assert(closest_pair(none, result) && !result.found);
    let one: IntPoint2[>..] = [IntPoint2 { x: 1, y: 2 }];
    assert(closest_pair(one, result) && !result.found);

    let extreme: IntPoint2[>..] = [
        IntPoint2 { x: -CLOSEST_COORDINATE_LIMIT, y: -CLOSEST_COORDINATE_LIMIT },
        IntPoint2 { x: CLOSEST_COORDINATE_LIMIT, y: -CLOSEST_COORDINATE_LIMIT },
        IntPoint2 { x: CLOSEST_COORDINATE_LIMIT, y: CLOSEST_COORDINATE_LIMIT },
        IntPoint2 { x: -CLOSEST_COORDINATE_LIMIT, y: CLOSEST_COORDINATE_LIMIT },
    ];
    assert(closest_pair(extreme, result) && result.squared_distance == 4000000000000000000);
    let invalid: IntPoint2[>..] = [IntPoint2 { x: CLOSEST_COORDINATE_LIMIT + 1, y: 0 }];
    let prior_distance = result.squared_distance;
    assert(!closest_pair(invalid, result) && result.squared_distance == prior_distance);

    var state: u64 = 0x123456789abcdef;
    for _ in 500 {
        state ^= state << 13;
        state ^= state >> 7;
        state ^= state << 17;
        let count = (state % 41) as i64;
        var points: IntPoint2[>..] = [];
        for _ in count {
            state ^= state << 13;
            state ^= state >> 7;
            state ^= state << 17;
            let x = (state % 81) as i64 - 40;
            state ^= state << 13;
            state ^= state >> 7;
            state ^= state << 17;
            let y = (state % 81) as i64 - 40;
            points.push(IntPoint2 { x: x, y: y });
        }
        assert(closest_pair(points, result));
        var brute = ClosestPairResult { found: false, first: IntPoint2 { x: 0, y: 0 }, second: IntPoint2 { x: 0, y: 0 }, squared_distance: 0 };
        for left in points.len {
            for right in (left + 1)..points.len {
                brute = closest_better(brute, closest_make_pair(points[left], points[right]));
            }
        }
        assert(result.found == brute.found);
        if result.found {
            assert(result.squared_distance == brute.squared_distance);
            assert(closest_point_equal(result.first, brute.first) && closest_point_equal(result.second, brute.second));
        }
    }
    print("Goose exact closest pair by divide and conquer: ok");
}
