import std;

const MAX_SEGMENT_TREE_BEATS_SIZE: i64 = 4611686018427387903;

struct BeatsNode {
    length: i64 = 0,
    maximum: i64 = 0,
    second_maximum: i64 = 0,
    maximum_count: i64 = 0,
    has_second_maximum: bool = false,
    minimum: i64 = 0,
    second_minimum: i64 = 0,
    minimum_count: i64 = 0,
    has_second_minimum: bool = false,
}

struct BeatsExtrema { has_value: bool = false, minimum: i64 = 0, maximum: i64 = 0 }

fn beats_offer_maximum(candidate: i64, has_second: bool&, second: i64&) {
    if !has_second || candidate > second { second = candidate; has_second = true; }
}

fn beats_offer_minimum(candidate: i64, has_second: bool&, second: i64&) {
    if !has_second || candidate < second { second = candidate; has_second = true; }
}

fn beats_merge(first: BeatsNode, second: BeatsNode) -> BeatsNode {
    if first.length == 0 { return second; }
    if second.length == 0 { return first; }
    var merged = BeatsNode { length: first.length + second.length };
    if first.maximum > second.maximum {
        merged.maximum = first.maximum;
        merged.maximum_count = first.maximum_count;
    } else if second.maximum > first.maximum {
        merged.maximum = second.maximum;
        merged.maximum_count = second.maximum_count;
    } else {
        merged.maximum = first.maximum;
        merged.maximum_count = first.maximum_count + second.maximum_count;
    }
    if first.maximum < merged.maximum { beats_offer_maximum(first.maximum, merged.has_second_maximum, merged.second_maximum); }
    else if first.has_second_maximum { beats_offer_maximum(first.second_maximum, merged.has_second_maximum, merged.second_maximum); }
    if second.maximum < merged.maximum { beats_offer_maximum(second.maximum, merged.has_second_maximum, merged.second_maximum); }
    else if second.has_second_maximum { beats_offer_maximum(second.second_maximum, merged.has_second_maximum, merged.second_maximum); }

    if first.minimum < second.minimum {
        merged.minimum = first.minimum;
        merged.minimum_count = first.minimum_count;
    } else if second.minimum < first.minimum {
        merged.minimum = second.minimum;
        merged.minimum_count = second.minimum_count;
    } else {
        merged.minimum = first.minimum;
        merged.minimum_count = first.minimum_count + second.minimum_count;
    }
    if first.minimum > merged.minimum { beats_offer_minimum(first.minimum, merged.has_second_minimum, merged.second_minimum); }
    else if first.has_second_minimum { beats_offer_minimum(first.second_minimum, merged.has_second_minimum, merged.second_minimum); }
    if second.minimum > merged.minimum { beats_offer_minimum(second.minimum, merged.has_second_minimum, merged.second_minimum); }
    else if second.has_second_minimum { beats_offer_minimum(second.second_minimum, merged.has_second_minimum, merged.second_minimum); }
    return merged;
}

// Initializes a clamp tree. Outputs are replaced only on success.
fn beats_init(input: i64[:], size_out: i64&, nodes_out: BeatsNode[>..]&) -> bool {
    var size: i64 = 1;
    while size < input.len {
        if size > MAX_SEGMENT_TREE_BEATS_SIZE / 2 { return false; }
        size *= 2;
    }
    if size > MAX_SEGMENT_TREE_BEATS_SIZE / 2 { return false; }
    var nodes: BeatsNode[>..] = [];
    for _ in size * 2 { nodes.push(BeatsNode {}); }
    for index in input.len {
        let value = input[index];
        nodes[size + index] = BeatsNode {
            length: 1, maximum: value, maximum_count: 1,
            minimum: value, minimum_count: 1,
        };
    }
    var node = size;
    while node > 1 {
        node -= 1;
        nodes[node] = beats_merge(nodes[node * 2], nodes[node * 2 + 1]);
    }
    while nodes_out.len > 0 { nodes_out.pop(); }
    for value in nodes { nodes_out.push(value); }
    size_out = size;
    return true;
}

fn beats_apply_chmin(nodes: BeatsNode[>..]&, node: i64, limit: i64) {
    let old_maximum = nodes[node].maximum;
    nodes[node].maximum = limit;
    if nodes[node].minimum == old_maximum { nodes[node].minimum = limit; }
    else if nodes[node].has_second_minimum && nodes[node].second_minimum == old_maximum { nodes[node].second_minimum = limit; }
}

fn beats_apply_chmax(nodes: BeatsNode[>..]&, node: i64, limit: i64) {
    let old_minimum = nodes[node].minimum;
    nodes[node].minimum = limit;
    if nodes[node].maximum == old_minimum { nodes[node].maximum = limit; }
    else if nodes[node].has_second_maximum && nodes[node].second_maximum == old_minimum { nodes[node].second_maximum = limit; }
}

fn beats_push(nodes: BeatsNode[>..]&, node: i64) {
    if node * 2 >= nodes.len { return; }
    let parent_maximum = nodes[node].maximum;
    let parent_minimum = nodes[node].minimum;
    for child in [node * 2, node * 2 + 1] {
        if nodes[child].length == 0 { continue; }
        if nodes[child].maximum > parent_maximum { beats_apply_chmin(nodes, child, parent_maximum); }
        if nodes[child].minimum < parent_minimum { beats_apply_chmax(nodes, child, parent_minimum); }
    }
}

recursive fn beats_chmin_at(nodes: BeatsNode[>..]&, node: i64, left: i64, right: i64, start: i64, end: i64, limit: i64) {
    let current = nodes[node];
    if current.length == 0 || limit >= current.maximum || end <= left || right <= start { return; }
    if start <= left && right <= end && (!current.has_second_maximum || limit > current.second_maximum) {
        beats_apply_chmin(nodes, node, limit);
        return;
    }
    beats_push(nodes, node);
    let middle = left + (right - left) / 2;
    beats_chmin_at(nodes, node * 2, left, middle, start, end, limit);
    beats_chmin_at(nodes, node * 2 + 1, middle, right, start, end, limit);
    nodes[node] = beats_merge(nodes[node * 2], nodes[node * 2 + 1]);
}

fn beats_chmin(length: i64, size: i64, nodes: BeatsNode[>..]&, start: i64, end: i64, limit: i64) -> bool {
    if length < 0 || size <= 0 || size > MAX_SEGMENT_TREE_BEATS_SIZE / 2 || nodes.len != size * 2 || start < 0 || start > end || end > length { return false; }
    if start == end { return true; }
    beats_chmin_at(nodes, 1, 0, size, start, end, limit);
    return true;
}

recursive fn beats_chmax_at(nodes: BeatsNode[>..]&, node: i64, left: i64, right: i64, start: i64, end: i64, limit: i64) {
    let current = nodes[node];
    if current.length == 0 || limit <= current.minimum || end <= left || right <= start { return; }
    if start <= left && right <= end && (!current.has_second_minimum || limit < current.second_minimum) {
        beats_apply_chmax(nodes, node, limit);
        return;
    }
    beats_push(nodes, node);
    let middle = left + (right - left) / 2;
    beats_chmax_at(nodes, node * 2, left, middle, start, end, limit);
    beats_chmax_at(nodes, node * 2 + 1, middle, right, start, end, limit);
    nodes[node] = beats_merge(nodes[node * 2], nodes[node * 2 + 1]);
}

fn beats_chmax(length: i64, size: i64, nodes: BeatsNode[>..]&, start: i64, end: i64, limit: i64) -> bool {
    if length < 0 || size <= 0 || size > MAX_SEGMENT_TREE_BEATS_SIZE / 2 || nodes.len != size * 2 || start < 0 || start > end || end > length { return false; }
    if start == end { return true; }
    beats_chmax_at(nodes, 1, 0, size, start, end, limit);
    return true;
}

recursive fn beats_query_at(nodes: BeatsNode[>..]&, node: i64, left: i64, right: i64, start: i64, end: i64) -> BeatsExtrema {
    let current = nodes[node];
    if current.length == 0 || end <= left || right <= start { return BeatsExtrema {}; }
    if start <= left && right <= end { return BeatsExtrema { has_value: true, minimum: current.minimum, maximum: current.maximum }; }
    beats_push(nodes, node);
    let middle = left + (right - left) / 2;
    let first = beats_query_at(nodes, node * 2, left, middle, start, end);
    let second = beats_query_at(nodes, node * 2 + 1, middle, right, start, end);
    if !first.has_value { return second; }
    if !second.has_value { return first; }
    var result = first;
    if second.minimum < result.minimum { result.minimum = second.minimum; }
    if second.maximum > result.maximum { result.maximum = second.maximum; }
    return result;
}

fn beats_range_min_max(length: i64, size: i64, nodes: BeatsNode[>..]&, start: i64, end: i64) -> BeatsExtrema {
    if length < 0 || size <= 0 || size > MAX_SEGMENT_TREE_BEATS_SIZE / 2 || nodes.len != size * 2 || start < 0 || start >= end || end > length { return BeatsExtrema {}; }
    return beats_query_at(nodes, 1, 0, size, start, end);
}

fn main() {
    let initial: i64[>..] = [5, 1, 7, 3, 9, 2];
    var size: i64 = 0;
    var nodes: BeatsNode[>..] = [];
    assert(beats_init(initial, size, nodes));
    assert(beats_chmin(initial.len, size, nodes, 1, 5, 4));
    assert(beats_chmax(initial.len, size, nodes, 0, 4, 3));
    var query = beats_range_min_max(initial.len, size, nodes, 1, 5);
    assert(query.has_value && query.minimum == 3 && query.maximum == 4);
    assert(beats_chmin(initial.len, size, nodes, 3, 3, -9223372036854775807 - 1));
    assert(beats_chmax(initial.len, size, nodes, 6, 6, 9223372036854775807));
    assert(!beats_chmin(initial.len, size, nodes, -1, 1, 0));
    assert(!beats_chmax(initial.len, size, nodes, 0, initial.len + 1, 0));
    assert(!beats_range_min_max(initial.len, size, nodes, 2, 2).has_value);

    var state: i64 = 20261204;
    var values: i64[>..] = [];
    for _ in 97 {
        state = (state * 1103515245 + 12345) & 2147483647;
        values.push(state % 101 - 50);
    }
    assert(beats_init(values, size, nodes));
    for step in 1600 {
        state = (state * 1103515245 + 12345) & 2147483647;
        let start = state % (values.len + 1);
        state = (state * 1103515245 + 12345) & 2147483647;
        let end = start + state % (values.len - start + 1);
        state = (state * 1103515245 + 12345) & 2147483647;
        let limit = state % 121 - 60;
        if state % 2 == 0 {
            assert(beats_chmin(values.len, size, nodes, start, end, limit));
            for index in start..end { if values[index] > limit { values[index] = limit; } }
        } else {
            assert(beats_chmax(values.len, size, nodes, start, end, limit));
            for index in start..end { if values[index] < limit { values[index] = limit; } }
        }
        state = (state * 1103515245 + 12345) & 2147483647;
        let query_start = state % values.len;
        state = (state * 1103515245 + 12345) & 2147483647;
        let query_end = query_start + 1 + state % (values.len - query_start);
        var expected_minimum = values[query_start];
        var expected_maximum = values[query_start];
        for index in query_start + 1..query_end {
            if values[index] < expected_minimum { expected_minimum = values[index]; }
            if values[index] > expected_maximum { expected_maximum = values[index]; }
        }
        query = beats_range_min_max(values.len, size, nodes, query_start, query_end);
        assert(query.has_value && query.minimum == expected_minimum && query.maximum == expected_maximum);
    }

    let extreme: i64[>..] = [-9223372036854775807 - 1, -9223372036854775807 - 1, 0, 9223372036854775807, 9223372036854775807];
    assert(beats_init(extreme, size, nodes));
    assert(beats_chmin(extreme.len, size, nodes, 0, extreme.len, 9223372036854775806));
    assert(beats_chmax(extreme.len, size, nodes, 0, extreme.len, -9223372036854775807));
    query = beats_range_min_max(extreme.len, size, nodes, 0, extreme.len);
    assert(query.has_value && query.minimum == -9223372036854775807 && query.maximum == 9223372036854775806);
    let empty: i64[>..] = [];
    assert(beats_init(empty, size, nodes));
    assert(beats_chmin(empty.len, size, nodes, 0, 0, 0));
    assert(!beats_range_min_max(empty.len, size, nodes, 0, 0).has_value);
    print("Goose Segment Tree Beats range clamps: ok");
}
