import std;

const BLOSSOM_MAX_I64 = 9223372036854775807;

struct BlossomEdge { from: i64, to: i64 }

fn blossom_lca(first_start: i64, second_start: i64, vertex_count: i64, base: i64[:], parent: i64[:], partner: i64[:], seen: bool[>..]&) -> i64 {
    for vertex in vertex_count { seen[vertex] = false; }
    var first = first_start;
    loop {
        first = base[first];
        seen[first] = true;
        if partner[first] < 0 { break; }
        first = parent[partner[first]];
    }
    var second = second_start;
    loop {
        second = base[second];
        if seen[second] { return second; }
        second = parent[partner[second]];
    }
}

fn blossom_mark_path(start: i64, root: i64, child_start: i64, base: i64[:], parent: i64[>..]&, partner: i64[:], marked: bool[>..]&) {
    var vertex = start;
    var child = child_start;
    while base[vertex] != root {
        let matched = partner[vertex];
        marked[base[vertex]] = true;
        marked[base[matched]] = true;
        parent[vertex] = child;
        child = matched;
        vertex = parent[matched];
    }
}

fn blossom_find_path(root: i64, vertex_count: i64, offsets: i64[:], neighbors: i64[:], partner: i64[>..]&, parent: i64[>..]&, base: i64[>..]&, used: bool[>..]&, marked: bool[>..]&, lca_seen: bool[>..]&) -> bool {
    var queue: i64[>..] = [root];
    for vertex in vertex_count {
        used[vertex] = false;
        parent[vertex] = -1;
        base[vertex] = vertex;
    }
    used[root] = true;
    var queue_head = 0;
    while queue_head < queue.len {
        let vertex = queue[queue_head];
        queue_head += 1;
        for edge_index in offsets[vertex]..offsets[vertex + 1] {
            let neighbor = neighbors[edge_index];
            if base[vertex] == base[neighbor] || partner[vertex] == neighbor { continue; }
            if neighbor == root || partner[neighbor] >= 0 && parent[partner[neighbor]] >= 0 {
                let common_base = blossom_lca(vertex, neighbor, vertex_count, base, parent, partner, lca_seen);
                for candidate in vertex_count { marked[candidate] = false; }
                blossom_mark_path(vertex, common_base, neighbor, base, parent, partner, marked);
                blossom_mark_path(neighbor, common_base, vertex, base, parent, partner, marked);
                for candidate in vertex_count {
                    if marked[base[candidate]] {
                        base[candidate] = common_base;
                        if !used[candidate] {
                            used[candidate] = true;
                            queue.push(candidate);
                        }
                    }
                }
            } else if parent[neighbor] < 0 {
                parent[neighbor] = vertex;
                if partner[neighbor] < 0 {
                    var current = neighbor;
                    while current >= 0 {
                        let previous = parent[current];
                        var next: i64 = -1;
                        if previous >= 0 { next = partner[previous]; }
                        partner[current] = previous;
                        if previous >= 0 { partner[previous] = current; }
                        current = next;
                    }
                    return true;
                }
                let matched = partner[neighbor];
                used[matched] = true;
                queue.push(matched);
            }
        }
    }
    return false;
}

// Returns a maximum-cardinality matching for an undirected general graph.
// Partner entries are -1 when unmatched. Self-loops are ignored and parallel
// edges are allowed. Returns false for invalid endpoints; outputs change only
// after successful validation. The blossom algorithm runs in O(V^3 + E) time.
fn edmonds_maximum_matching(vertex_count: i64, edges: BlossomEdge[:], matching_count: i64&, partner: i64[>..]&) -> bool {
    if vertex_count < 0 { return false; }
    if vertex_count > 0 && vertex_count > BLOSSOM_MAX_I64 / vertex_count { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count { return false; }
    }
    let matrix_length = vertex_count * vertex_count;
    var has_edge: bool[>..] = [];
    for _ in matrix_length { has_edge.push(false); }
    for edge in edges {
        if edge.from == edge.to { continue; }
        has_edge[edge.from * vertex_count + edge.to] = true;
        has_edge[edge.to * vertex_count + edge.from] = true;
    }
    var degree: i64[>..] = [];
    for _ in vertex_count { degree.push(0); }
    for vertex in vertex_count {
        for neighbor in vertex_count {
            if has_edge[vertex * vertex_count + neighbor] { degree[vertex] += 1; }
        }
    }
    var offsets: i64[>..] = [0];
    for vertex in vertex_count { offsets.push(offsets[vertex] + degree[vertex]); }
    var cursor: i64[>..] = [];
    for vertex in vertex_count { cursor.push(offsets[vertex]); }
    var neighbors: i64[>..] = [];
    for _ in offsets[vertex_count] { neighbors.push(0); }
    for vertex in vertex_count {
        for neighbor in vertex_count {
            if !has_edge[vertex * vertex_count + neighbor] { continue; }
            neighbors[cursor[vertex]] = neighbor;
            cursor[vertex] += 1;
        }
    }

    var computed: i64[>..] = [];
    var parent: i64[>..] = [];
    var base: i64[>..] = [];
    var used: bool[>..] = [];
    var marked: bool[>..] = [];
    var lca_seen: bool[>..] = [];
    for _ in vertex_count {
        computed.push(-1);
        parent.push(-1);
        base.push(0);
        used.push(false);
        marked.push(false);
        lca_seen.push(false);
    }
    var count = 0;
    for root in vertex_count {
        if computed[root] < 0 && blossom_find_path(root, vertex_count, offsets, neighbors, computed, parent, base, used, marked, lca_seen) {
            count += 1;
        }
    }
    while partner.len > 0 { partner.pop(); }
    for vertex in computed { partner.push(vertex); }
    matching_count = count;
    return true;
}

recursive fn blossom_brute(mask: i64, offsets: i64[:], neighbors: i64[:]) -> i64 {
    if mask == 0 { return 0; }
    var first = 0;
    while mask & ((1 as! i64) << first) == 0 { first += 1; }
    let without_first = mask - ((1 as! i64) << first);
    var best = blossom_brute(without_first, offsets, neighbors);
    for edge_index in offsets[first]..offsets[first + 1] {
        let neighbor = neighbors[edge_index];
        let neighbor_bit = (1 as! i64) << neighbor;
        if without_first & neighbor_bit == 0 { continue; }
        let candidate = 1 + blossom_brute(without_first - neighbor_bit, offsets, neighbors);
        if candidate > best { best = candidate; }
    }
    return best;
}

fn blossom_matching_valid(vertex_count: i64, edges: BlossomEdge[:], matching_count: i64, partner: i64[:]) -> bool {
    if partner.len != vertex_count { return false; }
    var counted = 0;
    for vertex in vertex_count {
        let matched = partner[vertex];
        if matched < 0 { continue; }
        if matched >= vertex_count || matched == vertex || partner[matched] != vertex { return false; }
        if vertex < matched {
            var found = false;
            for edge in edges {
                if edge.from == vertex && edge.to == matched || edge.from == matched && edge.to == vertex { found = true; }
            }
            if !found { return false; }
            counted += 1;
        }
    }
    return counted == matching_count;
}

fn main() {
    let blossom: BlossomEdge[>..] = [
        BlossomEdge { from: 0, to: 1 }, BlossomEdge { from: 1, to: 2 }, BlossomEdge { from: 2, to: 0 },
        BlossomEdge { from: 0, to: 3 }, BlossomEdge { from: 3, to: 4 }, BlossomEdge { from: 3, to: 5 }, BlossomEdge { from: 4, to: 5 },
    ];
    var count = -1;
    var partner: i64[>..] = [91];
    assert(edmonds_maximum_matching(6, blossom, count, partner));
    assert(count == 3 && blossom_matching_valid(6, blossom, count, partner));

    for graph_mask in 1024 {
        var generated: BlossomEdge[>..] = [];
        var bit = 0;
        for first in 5 {
            for second in first + 1..5 {
                if graph_mask & ((1 as! i64) << bit) != 0 {
                    generated.push(BlossomEdge { from: first, to: second });
                }
                bit += 1;
            }
        }
        var offsets: i64[>..] = [0];
        var reverse_neighbors: i64[>..] = [];
        var degree: i64[>..] = [];
        for _ in 5 { degree.push(0); }
        for edge in generated { degree[edge.from] += 1; degree[edge.to] += 1; }
        offsets = [0];
        for vertex in 5 { offsets.push(offsets[vertex] + degree[vertex]); }
        var cursor: i64[>..] = [];
        for vertex in 5 { cursor.push(offsets[vertex]); }
        for _ in offsets[5] { reverse_neighbors.push(0); }
        for edge in generated {
            reverse_neighbors[cursor[edge.from]] = edge.to;
            cursor[edge.from] += 1;
            reverse_neighbors[cursor[edge.to]] = edge.from;
            cursor[edge.to] += 1;
        }
        assert(edmonds_maximum_matching(5, generated, count, partner));
        let want = blossom_brute(31, offsets, reverse_neighbors);
        assert(count == want && blossom_matching_valid(5, generated, count, partner));
    }

    let parallel: BlossomEdge[>..] = [
        BlossomEdge { from: 0, to: 0 }, BlossomEdge { from: 0, to: 1 },
        BlossomEdge { from: 0, to: 1 }, BlossomEdge { from: 2, to: 3 },
    ];
    assert(edmonds_maximum_matching(4, parallel, count, partner));
    assert(count == 2 && blossom_matching_valid(4, parallel, count, partner));
    let invalid: BlossomEdge[>..] = [BlossomEdge { from: 0, to: 2 }];
    count = 77;
    partner = [88];
    assert(!edmonds_maximum_matching(2, invalid, count, partner));
    assert(count == 77 && partner.len == 1 && partner[0] == 88);
    assert(!edmonds_maximum_matching(-1, [], count, partner));
    assert(count == 77 && partner.len == 1 && partner[0] == 88);
    let oversized = BLOSSOM_MAX_I64 / 2 + 1;
    assert(!edmonds_maximum_matching(oversized, [], count, partner));
    assert(count == 77 && partner.len == 1 && partner[0] == 88);
    assert(edmonds_maximum_matching(0, [], count, partner) && count == 0 && partner.len == 0);
    print("Goose Edmonds blossom general-graph matching: ok");
}
