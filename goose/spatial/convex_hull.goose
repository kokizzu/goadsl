import std;

const HULL_COORDINATE_LIMIT: i64 = 1000000000;

struct IntPoint2 { x: i64, y: i64 }
struct HullFarthestPair { first: IntPoint2, second: IntPoint2, squared_distance: i64 }

fn hull_point_valid(point: IntPoint2) -> bool {
    return point.x >= -HULL_COORDINATE_LIMIT && point.x <= HULL_COORDINATE_LIMIT
        && point.y >= -HULL_COORDINATE_LIMIT && point.y <= HULL_COORDINATE_LIMIT;
}

fn hull_point_less(left: IntPoint2, right: IntPoint2) -> bool {
    if left.x != right.x { return left.x < right.x; }
    return left.y < right.y;
}

fn hull_points_equal(left: IntPoint2, right: IntPoint2) -> bool {
    return left.x == right.x && left.y == right.y;
}

fn hull_cross(origin: IntPoint2, first: IntPoint2, second: IntPoint2) -> i64 {
    return (first.x - origin.x) * (second.y - origin.y) - (first.y - origin.y) * (second.x - origin.x);
}

fn hull_sift_down(points: IntPoint2[>..]&, root_start: i64, end: i64) {
    var root = root_start;
    loop {
        let left = root * 2 + 1;
        if left >= end { return; }
        var child = left;
        if left + 1 < end && hull_point_less(points[child], points[left + 1]) { child = left + 1; }
        if !hull_point_less(points[root], points[child]) { return; }
        swap(points[root], points[child]);
        root = child;
    }
}

fn hull_sort(points: IntPoint2[>..]&) {
    var root = points.len / 2;
    while root > 0 {
        root -= 1;
        hull_sift_down(points, root, points.len);
    }
    var end = points.len;
    while end > 1 {
        end -= 1;
        swap(points[0], points[end]);
        hull_sift_down(points, 0, end);
    }
}

// Returns a strict counterclockwise hull starting at the lexicographically
// smallest point. Duplicate and collinear boundary points are removed.
// Returns false without changing output when a coordinate is outside ±1e9.
// The bounded range keeps orientation determinants exact in signed 64-bit math.
fn convex_hull(points: IntPoint2[:], output: IntPoint2[>..]&) -> bool {
    var ordered: IntPoint2[>..] = [];
    for point in points {
        if !hull_point_valid(point) { return false; }
        ordered.push(point);
    }
    hull_sort(ordered);

    var unique: IntPoint2[>..] = [];
    for point in ordered {
        if unique.len == 0 || !hull_points_equal(unique[unique.len - 1], point) { unique.push(point); }
    }
    if unique.len <= 1 {
        output = copy(unique);
        return true;
    }

    var lower: IntPoint2[>..] = [];
    for point in unique {
        while lower.len >= 2 && hull_cross(lower[lower.len - 2], lower[lower.len - 1], point) <= 0 {
            lower.pop();
        }
        lower.push(point);
    }

    var upper: IntPoint2[>..] = [];
    var index = unique.len;
    while index > 0 {
        index -= 1;
        let point = unique[index];
        while upper.len >= 2 && hull_cross(upper[upper.len - 2], upper[upper.len - 1], point) <= 0 {
            upper.pop();
        }
        upper.push(point);
    }

    var result: IntPoint2[>..] = [];
    index = 0;
    while index < lower.len - 1 {
        result.push(lower[index]);
        index += 1;
    }
    index = 0;
    while index < upper.len - 1 {
        result.push(upper[index]);
        index += 1;
    }
    output = copy(result);
    return true;
}

fn hull_make_pair(first_start: IntPoint2, second_start: IntPoint2) -> HullFarthestPair {
    var first = first_start;
    var second = second_start;
    if hull_point_less(second, first) { swap(first, second); }
    let dx = second.x - first.x;
    let dy = second.y - first.y;
    return HullFarthestPair { first: first, second: second, squared_distance: dx * dx + dy * dy };
}

fn hull_pair_less(left: HullFarthestPair, right: HullFarthestPair) -> bool {
    if !hull_points_equal(left.first, right.first) { return hull_point_less(left.first, right.first); }
    return hull_point_less(left.second, right.second);
}

fn hull_consider_pair(first: IntPoint2, second: IntPoint2, best: HullFarthestPair&, found: bool&) {
    let candidate = hull_make_pair(first, second);
    if !found || candidate.squared_distance > best.squared_distance
        || (candidate.squared_distance == best.squared_distance && hull_pair_less(candidate, best)) {
        best = candidate;
        found = true;
    }
}

// Computes the farthest pair of a strict counterclockwise hull produced by
// convex_hull in O(n) time with rotating calipers. Equal-distance pairs use
// lexicographic endpoint order. Invalid coordinates leave output unchanged.
fn hull_diameter(hull: IntPoint2[:], output: HullFarthestPair&) -> bool {
    for point in hull {
        if !hull_point_valid(point) { return false; }
    }
    if hull.len == 0 {
        output = HullFarthestPair { first: IntPoint2 { x: 0, y: 0 }, second: IntPoint2 { x: 0, y: 0 }, squared_distance: 0 };
        return true;
    }
    if hull.len == 1 {
        output = HullFarthestPair { first: hull[0], second: hull[0], squared_distance: 0 };
        return true;
    }
    if hull.len == 2 {
        output = hull_make_pair(hull[0], hull[1]);
        return true;
    }

    var best = HullFarthestPair { first: IntPoint2 { x: 0, y: 0 }, second: IntPoint2 { x: 0, y: 0 }, squared_distance: 0 };
    var found = false;
    var j = 1;
    for i in hull.len {
        let next_i = (i + 1) % hull.len;
        loop {
            let next_j = (j + 1) % hull.len;
            if hull_cross(hull[i], hull[next_i], hull[next_j]) <= hull_cross(hull[i], hull[next_i], hull[j]) { break; }
            j = next_j;
        }
        hull_consider_pair(hull[i], hull[j], best, found);
        hull_consider_pair(hull[next_i], hull[j], best, found);
        let next_j = (j + 1) % hull.len;
        if hull_cross(hull[i], hull[next_i], hull[next_j]) == hull_cross(hull[i], hull[next_i], hull[j]) {
            hull_consider_pair(hull[i], hull[next_j], best, found);
            hull_consider_pair(hull[next_i], hull[next_j], best, found);
        }
    }
    output = best;
    return true;
}

fn main() {
    let square: IntPoint2[>..] = [
        IntPoint2 { x: 1, y: 1 }, IntPoint2 { x: 0, y: 1 }, IntPoint2 { x: 1, y: 0 },
        IntPoint2 { x: 0, y: 0 }, IntPoint2 { x: 0, y: 2 }, IntPoint2 { x: 0, y: 1 },
        IntPoint2 { x: 2, y: 0 }, IntPoint2 { x: 2, y: 2 }, IntPoint2 { x: 1, y: 2 },
        IntPoint2 { x: 1, y: 1 },
    ];
    var hull: IntPoint2[>..] = [];
    assert(convex_hull(square, hull));
    let expected_square: IntPoint2[>..] = [
        IntPoint2 { x: 0, y: 0 }, IntPoint2 { x: 2, y: 0 },
        IntPoint2 { x: 2, y: 2 }, IntPoint2 { x: 0, y: 2 },
    ];
    assert(hull.len == expected_square.len);
    for i in expected_square.len { assert(hull_points_equal(hull[i], expected_square[i])); }

    var diameter = HullFarthestPair { first: IntPoint2 { x: 9, y: 9 }, second: IntPoint2 { x: 9, y: 9 }, squared_distance: 1 };
    assert(hull_diameter(hull, diameter));
    assert(diameter.first.x == 0 && diameter.first.y == 0);
    assert(diameter.second.x == 2 && diameter.second.y == 2 && diameter.squared_distance == 8);

    let collinear: IntPoint2[>..] = [IntPoint2 { x: 3, y: 3 }, IntPoint2 { x: -2, y: -2 }, IntPoint2 { x: 0, y: 0 }];
    assert(convex_hull(collinear, hull));
    assert(hull.len == 2 && hull[0].x == -2 && hull[1].x == 3);

    let empty: IntPoint2[>..] = [];
    assert(convex_hull(empty, hull) && hull.len == 0);
    assert(hull_diameter(hull, diameter) && diameter.squared_distance == 0);
    let singleton: IntPoint2[>..] = [IntPoint2 { x: 4, y: -1 }];
    assert(convex_hull(singleton, hull) && hull.len == 1);
    assert(hull_diameter(hull, diameter) && diameter.first.x == 4 && diameter.second.x == 4);

    let extreme: IntPoint2[>..] = [
        IntPoint2 { x: -HULL_COORDINATE_LIMIT, y: -HULL_COORDINATE_LIMIT },
        IntPoint2 { x: HULL_COORDINATE_LIMIT, y: -HULL_COORDINATE_LIMIT },
        IntPoint2 { x: HULL_COORDINATE_LIMIT, y: HULL_COORDINATE_LIMIT },
        IntPoint2 { x: -HULL_COORDINATE_LIMIT, y: HULL_COORDINATE_LIMIT },
    ];
    assert(convex_hull(extreme, hull) && hull_diameter(hull, diameter));
    assert(diameter.squared_distance == 8000000000000000000);

    let invalid: IntPoint2[>..] = [IntPoint2 { x: HULL_COORDINATE_LIMIT + 1, y: 0 }];
    assert(!convex_hull(invalid, hull) && hull.len == 4);
    let invalid_hull: IntPoint2[>..] = [IntPoint2 { x: 0, y: HULL_COORDINATE_LIMIT + 1 }];
    let unchanged = diameter.squared_distance;
    assert(!hull_diameter(invalid_hull, diameter) && diameter.squared_distance == unchanged);

    var state: u64 = 0x123456789abcdef;
    for _ in 500 {
        state ^= state << 13;
        state ^= state >> 7;
        state ^= state << 17;
        let count = (state % 31) as i64;
        var points: IntPoint2[>..] = [];
        for _ in count {
            state ^= state << 13;
            state ^= state >> 7;
            state ^= state << 17;
            let x = (state % 61) as i64 - 30;
            state ^= state << 13;
            state ^= state >> 7;
            state ^= state << 17;
            let y = (state % 61) as i64 - 30;
            points.push(IntPoint2 { x: x, y: y });
        }
        assert(convex_hull(points, hull));
        assert(hull_diameter(hull, diameter));
        var brute: i64 = 0;
        for left in points.len {
            for right in left..points.len {
                let dx = points[left].x - points[right].x;
                let dy = points[left].y - points[right].y;
                let distance = dx * dx + dy * dy;
                if distance > brute { brute = distance; }
            }
        }
        assert(diameter.squared_distance == brute);
    }
    print("Goose monotone-chain hull and rotating-calipers diameter: ok");
}
