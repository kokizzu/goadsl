import std;

recursive fn hk_augment(left: i64, shortest: i64, infinity: i64, offsets: i64[:], neighbors: i64[:], left_match: i64[>..]&, right_match: i64[>..]&, layer: i64[>..]&, next_edge: i64[>..]&) -> bool {
    while next_edge[left] < offsets[left + 1] {
        let edge_index = next_edge[left];
        next_edge[left] += 1;
        let right = neighbors[edge_index];
        let partner = right_match[right];
        if partner < 0 {
            if layer[left] + 1 != shortest { continue; }
        } else {
            if layer[partner] != layer[left] + 1 { continue; }
            if !hk_augment(partner, shortest, infinity, offsets, neighbors, left_match, right_match, layer, next_edge) { continue; }
        }
        left_match[left] = right;
        right_match[right] = left;
        return true;
    }
    layer[left] = infinity;
    return false;
}

// Produces maximum matching arrays for a bipartite graph in CSR form. Returns
// false for malformed input; outputs change only after successful validation.
fn hopcroft_karp(left_count: i64, right_count: i64, offsets: i64[:], neighbors: i64[:], matching_count: i64&, left_match: i64[>..]&, right_match: i64[>..]&) -> bool {
    if left_count < 0 || right_count < 0 || offsets.len != left_count + 1 { return false; }
    if offsets[0] != 0 || offsets[left_count] != neighbors.len { return false; }
    for left in left_count {
        if offsets[left] < 0 || offsets[left] > offsets[left + 1] || offsets[left + 1] > neighbors.len { return false; }
    }
    for right in neighbors {
        if right < 0 || right >= right_count { return false; }
    }

    let infinity = left_count + 1;
    var computed_left: i64[>..] = [];
    var computed_right: i64[>..] = [];
    var layer: i64[>..] = [];
    var next_edge: i64[>..] = [];
    for _ in left_count { computed_left.push(-1); layer.push(infinity); next_edge.push(0); }
    for _ in right_count { computed_right.push(-1); }
    var count = 0;
    loop {
        while layer.len > 0 { layer.pop(); }
        var queue: i64[>..] = [];
        for left in left_count {
            if computed_left[left] < 0 {
                layer.push(0);
                queue.push(left);
            } else {
                layer.push(infinity);
            }
            next_edge[left] = offsets[left];
        }
        var shortest = infinity;
        var queue_head = 0;
        while queue_head < queue.len {
            let left = queue[queue_head];
            queue_head += 1;
            if layer[left] >= shortest { continue; }
            for edge_index in offsets[left]..offsets[left + 1] {
                let right = neighbors[edge_index];
                let partner = computed_right[right];
                if partner < 0 {
                    shortest = layer[left] + 1;
                } else if layer[partner] == infinity {
                    layer[partner] = layer[left] + 1;
                    queue.push(partner);
                }
            }
        }
        if shortest == infinity { break; }
        for left in left_count {
            if computed_left[left] < 0 && hk_augment(left, shortest, infinity, offsets, neighbors, computed_left, computed_right, layer, next_edge) {
                count += 1;
            }
        }
    }

    while left_match.len > 0 { left_match.pop(); }
    while right_match.len > 0 { right_match.pop(); }
    for partner in computed_left { left_match.push(partner); }
    for partner in computed_right { right_match.push(partner); }
    matching_count = count;
    return true;
}

recursive fn hk_brute(left: i64, left_count: i64, offsets: i64[:], neighbors: i64[:], used: i64) -> i64 {
    if left == left_count { return 0; }
    var best = hk_brute(left + 1, left_count, offsets, neighbors, used);
    for edge_index in offsets[left]..offsets[left + 1] {
        let right = neighbors[edge_index];
        let mask = (1 as! i64) << right;
        if used & mask != 0 { continue; }
        let candidate = 1 + hk_brute(left + 1, left_count, offsets, neighbors, used | mask);
        if candidate > best { best = candidate; }
    }
    return best;
}

fn main() {
    let offsets: i64[>..] = [0, 2, 3, 5, 7, 9];
    let neighbors: i64[>..] = [0, 1, 0, 1, 2, 2, 3, 2, 4];
    var count = -1;
    var left_match: i64[>..] = [91];
    var right_match: i64[>..] = [92];
    assert(hopcroft_karp(5, 5, offsets, neighbors, count, left_match, right_match));
    assert(count == 5 && left_match.len == 5 && right_match.len == 5);
    for left in 5 { assert(left_match[left] >= 0 && right_match[left_match[left]] == left); }

    let reroute_offsets: i64[>..] = [0, 2, 3];
    let reroute_neighbors: i64[>..] = [0, 1, 0];
    assert(hopcroft_karp(2, 2, reroute_offsets, reroute_neighbors, count, left_match, right_match));
    assert(count == 2 && left_match[0] == 1 && left_match[1] == 0);

    let empty_offsets: i64[>..] = [0];
    let no_neighbors: i64[>..] = [];
    assert(hopcroft_karp(0, 0, empty_offsets, no_neighbors, count, left_match, right_match));
    assert(count == 0 && left_match.len == 0 && right_match.len == 0);

    let bad_offsets: i64[>..] = [0, 1];
    let bad_neighbor: i64[>..] = [2];
    count = 77;
    assert(!hopcroft_karp(1, 2, bad_offsets, bad_neighbor, count, left_match, right_match));
    assert(count == 77 && left_match.len == 0 && right_match.len == 0);

    for graph_mask in 512 {
        var offsets: i64[>..] = [0];
        var neighbors: i64[>..] = [];
        for left in 3 {
            for right in 3 {
                let edge_bit = (1 as! i64) << (left * 3 + right);
                if graph_mask & edge_bit != 0 { neighbors.push(right); }
            }
            offsets.push(neighbors.len);
        }
        assert(hopcroft_karp(3, 3, offsets, neighbors, count, left_match, right_match));
        assert(count == hk_brute(0, 3, offsets, neighbors, 0));
    }

    let path_size = 512;
    var path_offsets: i64[>..] = [0];
    var path_neighbors: i64[>..] = [];
    for left in path_size {
        if left < path_size - 1 { path_neighbors.push(left); path_neighbors.push(left + 1); }
        else { path_neighbors.push(0); }
        path_offsets.push(path_neighbors.len);
    }
    assert(hopcroft_karp(path_size, path_size, path_offsets, path_neighbors, count, left_match, right_match));
    assert(count == path_size);
    for left in path_size { assert(left_match[left] >= 0 && right_match[left_match[left]] == left); }
    print("Goose Hopcroft-Karp bipartite matching: ok");
}
