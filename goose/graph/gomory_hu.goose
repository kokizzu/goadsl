import std;

const GH_MAX_I64: i64 = 9223372036854775807;

struct GomoryHuEdge { from: i64, to: i64, weight: i64 }
struct GHFlowEdge { from: i64, to: i64, capacity: i64 }

recursive fn gh_dinic_send(vertex: i64, sink: i64, limit: i64, level: i64[:], current_edge: i64[>..]&, to: i64[:], next_edge: i64[:], reverse: i64[:], residual: i64[>..]&) -> i64 {
    if vertex == sink { return limit; }
    while current_edge[vertex] >= 0 {
        let edge = current_edge[vertex];
        if residual[edge] > 0 && level[to[edge]] == level[vertex] + 1 {
            var available = limit;
            if residual[edge] < available { available = residual[edge]; }
            let pushed = gh_dinic_send(to[edge], sink, available, level, current_edge, to, next_edge, reverse, residual);
            if pushed > 0 {
                residual[edge] -= pushed;
                residual[reverse[edge]] += pushed;
                return pushed;
            }
        }
        current_edge[vertex] = next_edge[edge];
    }
    return 0;
}

// This standalone Goose example has its own flow helper because each .goose
// example is compiled independently by the repository verifier.
fn gh_dinic_cut(vertex_count: i64, edges: GHFlowEdge[:], source: i64, sink: i64, max_flow: i64&, source_side: bool[>..]&) -> bool {
    if vertex_count < 0 || source < 0 || source >= vertex_count || sink < 0 || sink >= vertex_count { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count || edge.capacity < 0 { return false; }
    }
    if source == sink {
        while source_side.len > 0 { source_side.pop(); }
        for vertex in vertex_count { source_side.push(vertex == source); }
        max_flow = 0;
        return true;
    }

    var head: i64[>..] = [];
    for _ in vertex_count { head.push(-1); }
    var to: i64[>..] = [];
    var next_edge: i64[>..] = [];
    var reverse: i64[>..] = [];
    var residual: i64[>..] = [];
    for edge in edges {
        let forward = to.len;
        to.push(edge.to); next_edge.push(head[edge.from]); reverse.push(forward + 1); residual.push(edge.capacity);
        head[edge.from] = forward;
        let backward = to.len;
        to.push(edge.from); next_edge.push(head[edge.to]); reverse.push(forward); residual.push(0);
        head[edge.to] = backward;
    }
    var level: i64[>..] = [];
    var queue: i64[>..] = [];
    var flow: i64 = 0;
    loop {
        while level.len > 0 { level.pop(); }
        for _ in vertex_count { level.push(-1); }
        level[source] = 0;
        while queue.len > 0 { queue.pop(); }
        queue.push(source);
        var queue_head = 0;
        while queue_head < queue.len {
            let vertex = queue[queue_head];
            queue_head += 1;
            var edge = head[vertex];
            while edge >= 0 {
                if residual[edge] > 0 && level[to[edge]] < 0 {
                    level[to[edge]] = level[vertex] + 1;
                    queue.push(to[edge]);
                }
                edge = next_edge[edge];
            }
        }
        if level[sink] < 0 {
            while source_side.len > 0 { source_side.pop(); }
            for vertex in vertex_count { source_side.push(level[vertex] >= 0); }
            max_flow = flow;
            return true;
        }
        var current_edge: i64[>..] = [];
        for vertex in vertex_count { current_edge.push(head[vertex]); }
        loop {
            let pushed = gh_dinic_send(source, sink, GH_MAX_I64, level, current_edge, to, next_edge, reverse, residual);
            if pushed == 0 { break; }
            if pushed > GH_MAX_I64 - flow { return false; }
            flow += pushed;
        }
    }
}

// Builds a cut-equivalent tree for an undirected nonnegative weighted graph.
// Outputs are replaced only after all V-1 flow computations and preprocessing
// succeed. False indicates invalid input or a pair cut exceeding int64.
fn gomory_hu_build(vertex_count: i64, edges: GomoryHuEdge[:], levels_out: i64&, parent_out: i64[>..]&, weight_out: i64[>..]&, depth_out: i64[>..]&, ancestors_out: i64[>..]&, minima_out: i64[>..]&) -> bool {
    if vertex_count < 2 { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count || edge.weight < 0 { return false; }
    }

    var flow_edges: GHFlowEdge[>..] = [];
    for edge in edges {
        if edge.from == edge.to { continue; }
        flow_edges.push(GHFlowEdge { from: edge.from, to: edge.to, capacity: edge.weight });
        flow_edges.push(GHFlowEdge { from: edge.to, to: edge.from, capacity: edge.weight });
    }

    var parent: i64[>..] = [];
    var cut_weight: i64[>..] = [];
    for _ in vertex_count { parent.push(0); cut_weight.push(0); }
    for source in vertex_count {
        if source == 0 { continue; }
        let sink = parent[source];
        var flow: i64 = 0;
        var source_side: bool[>..] = [];
        if !gh_dinic_cut(vertex_count, flow_edges, source, sink, flow, source_side) { return false; }
        for vertex in source + 1..vertex_count {
            if parent[vertex] == sink && source_side[vertex] { parent[vertex] = source; }
        }
        if sink != 0 && source_side[parent[sink]] {
            parent[source] = parent[sink];
            parent[sink] = source;
            cut_weight[source] = cut_weight[sink];
            cut_weight[sink] = flow;
        } else {
            cut_weight[source] = flow;
        }
    }

    var tree_head: i64[>..] = [];
    for _ in vertex_count { tree_head.push(-1); }
    var tree_to: i64[>..] = [];
    var tree_next: i64[>..] = [];
    var tree_weight: i64[>..] = [];
    for vertex in 1..vertex_count {
        let ancestor = parent[vertex];
        let forward = tree_to.len;
        tree_to.push(ancestor);
        tree_next.push(tree_head[vertex]);
        tree_weight.push(cut_weight[vertex]);
        tree_head[vertex] = forward;
        let reverse = tree_to.len;
        tree_to.push(vertex);
        tree_next.push(tree_head[ancestor]);
        tree_weight.push(cut_weight[vertex]);
        tree_head[ancestor] = reverse;
    }

    var tree_parent: i64[>..] = [];
    var depth: i64[>..] = [];
    var parent_minimum: i64[>..] = [];
    for _ in vertex_count { tree_parent.push(-1); depth.push(0); parent_minimum.push(GH_MAX_I64); }
    tree_parent[0] = 0;
    var queue: i64[>..] = [0];
    var queue_head = 0;
    while queue_head < queue.len {
        let vertex = queue[queue_head];
        queue_head += 1;
        var incidence = tree_head[vertex];
        while incidence >= 0 {
            let neighbor = tree_to[incidence];
            if neighbor != tree_parent[vertex] {
                tree_parent[neighbor] = vertex;
                depth[neighbor] = depth[vertex] + 1;
                parent_minimum[neighbor] = tree_weight[incidence];
                queue.push(neighbor);
            }
            incidence = tree_next[incidence];
        }
    }

    var levels = 1;
    var span: i64 = 2;
    while span <= vertex_count {
        levels += 1;
        if span > GH_MAX_I64 / 2 { return false; }
        span *= 2;
    }
    if vertex_count > GH_MAX_I64 / levels { return false; }
    var ancestors: i64[>..] = [];
    var minima: i64[>..] = [];
    for vertex in vertex_count {
        ancestors.push(tree_parent[vertex]);
        minima.push(parent_minimum[vertex]);
    }
    var level = 1;
    while level < levels {
        for vertex in vertex_count {
            let middle = ancestors[(level - 1) * vertex_count + vertex];
            ancestors.push(ancestors[(level - 1) * vertex_count + middle]);
            var minimum = minima[(level - 1) * vertex_count + vertex];
            let other = minima[(level - 1) * vertex_count + middle];
            if other < minimum { minimum = other; }
            minima.push(minimum);
        }
        level += 1;
    }

    while parent_out.len > 0 { parent_out.pop(); }
    while weight_out.len > 0 { weight_out.pop(); }
    while depth_out.len > 0 { depth_out.pop(); }
    while ancestors_out.len > 0 { ancestors_out.pop(); }
    while minima_out.len > 0 { minima_out.pop(); }
    for value in parent { parent_out.push(value); }
    for value in cut_weight { weight_out.push(value); }
    for value in depth { depth_out.push(value); }
    for value in ancestors { ancestors_out.push(value); }
    for value in minima { minima_out.push(value); }
    levels_out = levels;
    return true;
}

// Returns -1 for invalid vertices, identical vertices, or malformed indexes.
fn gomory_hu_min_cut(vertex_count: i64, levels: i64, depth: i64[:], ancestors: i64[:], minima: i64[:], a: i64, b: i64) -> i64 {
    if vertex_count < 2 || levels <= 0 || vertex_count > GH_MAX_I64 / levels || depth.len != vertex_count || ancestors.len != vertex_count * levels || minima.len != vertex_count * levels || a < 0 || a >= vertex_count || b < 0 || b >= vertex_count || a == b { return -1; }
    var left = a;
    var right = b;
    var best = GH_MAX_I64;
    if depth[left] < depth[right] { swap(left, right); }
    var difference = depth[left] - depth[right];
    var level = 0;
    while difference > 0 {
        if difference & 1 != 0 {
            let candidate = minima[level * vertex_count + left];
            if candidate < best { best = candidate; }
            left = ancestors[level * vertex_count + left];
        }
        difference >>= 1;
        level += 1;
    }
    if left == right { return best; }
    level = levels;
    while level > 0 {
        level -= 1;
        let left_ancestor = ancestors[level * vertex_count + left];
        let right_ancestor = ancestors[level * vertex_count + right];
        if left_ancestor != right_ancestor {
            let left_minimum = minima[level * vertex_count + left];
            let right_minimum = minima[level * vertex_count + right];
            if left_minimum < best { best = left_minimum; }
            if right_minimum < best { best = right_minimum; }
            left = left_ancestor;
            right = right_ancestor;
        }
    }
    let left_minimum = minima[left];
    let right_minimum = minima[right];
    if left_minimum < best { best = left_minimum; }
    if right_minimum < best { best = right_minimum; }
    return best;
}

fn gomory_hu_brute_pair(vertex_count: i64, edges: GomoryHuEdge[:], source: i64, sink: i64) -> i64 {
    let limit = (1 as! i64) << vertex_count;
    var best = GH_MAX_I64;
    var mask: i64 = 0;
    while mask < limit {
        if mask & ((1 as! i64) << source) != 0 && mask & ((1 as! i64) << sink) == 0 {
            var total: i64 = 0;
            for edge in edges {
                let from_in = (mask >> edge.from) & 1;
                let to_in = (mask >> edge.to) & 1;
                if from_in != to_in { total += edge.weight; }
            }
            if total < best { best = total; }
        }
        mask += 1;
    }
    return best;
}

fn main() {
    let known: GomoryHuEdge[>..] = [
        GomoryHuEdge { from: 0, to: 1, weight: 3 }, GomoryHuEdge { from: 0, to: 2, weight: 1 },
        GomoryHuEdge { from: 1, to: 2, weight: 2 }, GomoryHuEdge { from: 1, to: 3, weight: 4 },
        GomoryHuEdge { from: 2, to: 3, weight: 5 },
    ];
    var levels: i64 = 0;
    var parent: i64[>..] = [];
    var weight: i64[>..] = [];
    var depth: i64[>..] = [];
    var ancestors: i64[>..] = [];
    var minima: i64[>..] = [];
    assert(gomory_hu_build(4, known, levels, parent, weight, depth, ancestors, minima));
    assert(gomory_hu_min_cut(4, levels, depth, ancestors, minima, 0, 1) == 4);
    assert(gomory_hu_min_cut(4, levels, depth, ancestors, minima, 0, 2) == 4);
    assert(gomory_hu_min_cut(4, levels, depth, ancestors, minima, 1, 3) == 7);
    assert(gomory_hu_min_cut(4, levels, depth, ancestors, minima, 2, 3) == 8);
    assert(gomory_hu_min_cut(4, levels, depth, ancestors, minima, 1, 1) == -1);

    let maximum: GomoryHuEdge[>..] = [GomoryHuEdge { from: 0, to: 1, weight: GH_MAX_I64 }];
    assert(gomory_hu_build(2, maximum, levels, parent, weight, depth, ancestors, minima));
    assert(gomory_hu_min_cut(2, levels, depth, ancestors, minima, 0, 1) == GH_MAX_I64);

    let disconnected: GomoryHuEdge[>..] = [
        GomoryHuEdge { from: 0, to: 1, weight: 4 }, GomoryHuEdge { from: 0, to: 1, weight: 3 },
        GomoryHuEdge { from: 1, to: 1, weight: GH_MAX_I64 }, GomoryHuEdge { from: 2, to: 3, weight: 8 },
    ];
    assert(gomory_hu_build(4, disconnected, levels, parent, weight, depth, ancestors, minima));
    assert(gomory_hu_min_cut(4, levels, depth, ancestors, minima, 0, 1) == 7);
    assert(gomory_hu_min_cut(4, levels, depth, ancestors, minima, 2, 3) == 8);
    assert(gomory_hu_min_cut(4, levels, depth, ancestors, minima, 0, 3) == 0);

    var seed: i64 = 20261204;
    for graph_mask in 1024 {
        var generated: GomoryHuEdge[>..] = [];
        var bit = 0;
        for from in 5 {
            for to in from + 1..5 {
                if graph_mask & ((1 as! i64) << bit) != 0 {
                    generated.push(GomoryHuEdge { from: from, to: to, weight: (graph_mask * 13 + bit * 7) % 12 });
                }
                bit += 1;
            }
        }
        assert(gomory_hu_build(5, generated, levels, parent, weight, depth, ancestors, minima));
        for source in 5 {
            for sink in source + 1..5 {
                assert(gomory_hu_min_cut(5, levels, depth, ancestors, minima, source, sink) == gomory_hu_brute_pair(5, generated, source, sink));
            }
        }
    }

    for _ in 120 {
        seed = (seed * 1103515245 + 12345) & 2147483647;
        let vertex_count = seed % 7 + 2;
        var generated: GomoryHuEdge[>..] = [];
        for from in vertex_count {
            for to in from + 1..vertex_count {
                seed = (seed * 1103515245 + 12345) & 2147483647;
                if seed % 3 == 0 { continue; }
                generated.push(GomoryHuEdge { from: from, to: to, weight: seed % 20 });
                seed = (seed * 1103515245 + 12345) & 2147483647;
                if seed % 13 == 0 { generated.push(GomoryHuEdge { from: from, to: to, weight: seed % 20 }); }
            }
        }
        assert(gomory_hu_build(vertex_count, generated, levels, parent, weight, depth, ancestors, minima));
        for source in vertex_count {
            for sink in source + 1..vertex_count {
                assert(gomory_hu_min_cut(vertex_count, levels, depth, ancestors, minima, source, sink) == gomory_hu_brute_pair(vertex_count, generated, source, sink));
            }
        }
    }

    let invalid: GomoryHuEdge[>..] = [GomoryHuEdge { from: 0, to: 2, weight: 1 }];
    levels = 71;
    parent = [72]; weight = [73]; depth = [74]; ancestors = [75]; minima = [76];
    assert(!gomory_hu_build(2, invalid, levels, parent, weight, depth, ancestors, minima));
    assert(levels == 71 && parent.len == 1 && parent[0] == 72 && weight[0] == 73 && depth[0] == 74 && ancestors[0] == 75 && minima[0] == 76);
    let negative: GomoryHuEdge[>..] = [GomoryHuEdge { from: 0, to: 1, weight: -1 }];
    assert(!gomory_hu_build(2, negative, levels, parent, weight, depth, ancestors, minima));
    let overflow: GomoryHuEdge[>..] = [
        GomoryHuEdge { from: 0, to: 1, weight: GH_MAX_I64 }, GomoryHuEdge { from: 0, to: 1, weight: 1 },
    ];
    assert(!gomory_hu_build(2, overflow, levels, parent, weight, depth, ancestors, minima));
    print("Goose Gomory-Hu pairwise minimum-cut tree: ok");
}
