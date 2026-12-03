import std;

struct LCAEdge { from: i64, to: i64 }

// Builds a binary-lifting index for a connected tree. Returns false for an
// invalid root, endpoint, edge count, cycle, or disconnected graph. Outputs
// change only after the tree has been fully validated.
fn lca_build(vertex_count: i64, edges: LCAEdge[:], root: i64, level_count: i64&, depth: i64[>..]&, ancestors: i64[>..]&) -> bool {
    if vertex_count <= 0 || root < 0 || root >= vertex_count { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count { return false; }
    }
    if edges.len != vertex_count - 1 { return false; }

    var degree: i64[>..] = [];
    for _ in vertex_count { degree.push(0); }
    for edge in edges { degree[edge.from] += 1; degree[edge.to] += 1; }
    var offsets: i64[>..] = [0];
    for vertex in vertex_count { offsets.push(offsets[vertex] + degree[vertex]); }
    var cursor: i64[>..] = [];
    for vertex in vertex_count { cursor.push(offsets[vertex]); }
    var neighbors: i64[>..] = [];
    var edge_ids: i64[>..] = [];
    for _ in edges.len * 2 { neighbors.push(0); edge_ids.push(0); }
    for edge_index in edges.len {
        let edge = edges[edge_index];
        let from_slot = cursor[edge.from];
        neighbors[from_slot] = edge.to;
        edge_ids[from_slot] = edge_index;
        cursor[edge.from] += 1;
        let to_slot = cursor[edge.to];
        neighbors[to_slot] = edge.from;
        edge_ids[to_slot] = edge_index;
        cursor[edge.to] += 1;
    }

    var computed_parent: i64[>..] = [];
    var parent_edge: i64[>..] = [];
    var computed_depth: i64[>..] = [];
    var visited: bool[>..] = [];
    for _ in vertex_count {
        computed_parent.push(-1);
        parent_edge.push(-1);
        computed_depth.push(0);
        visited.push(false);
    }
    computed_parent[root] = root;
    visited[root] = true;
    var queue: i64[>..] = [root];
    var queue_head = 0;
    while queue_head < queue.len {
        let vertex = queue[queue_head];
        queue_head += 1;
        for incidence in offsets[vertex]..offsets[vertex + 1] {
            if edge_ids[incidence] == parent_edge[vertex] { continue; }
            let neighbor = neighbors[incidence];
            if visited[neighbor] { return false; }
            visited[neighbor] = true;
            computed_parent[neighbor] = vertex;
            parent_edge[neighbor] = edge_ids[incidence];
            computed_depth[neighbor] = computed_depth[vertex] + 1;
            queue.push(neighbor);
        }
    }
    if queue.len != vertex_count { return false; }

    var levels = 1;
    var span = 2;
    while span <= vertex_count { levels += 1; span *= 2; }
    var computed_ancestors: i64[>..] = [];
    for _ in vertex_count * levels { computed_ancestors.push(0); }
    for vertex in vertex_count { computed_ancestors[vertex] = computed_parent[vertex]; }
    var level = 1;
    while level < levels {
        for vertex in vertex_count {
            let middle = computed_ancestors[(level - 1) * vertex_count + vertex];
            computed_ancestors[level * vertex_count + vertex] = computed_ancestors[(level - 1) * vertex_count + middle];
        }
        level += 1;
    }

    while depth.len > 0 { depth.pop(); }
    while ancestors.len > 0 { ancestors.pop(); }
    for value in computed_depth { depth.push(value); }
    for value in computed_ancestors { ancestors.push(value); }
    level_count = levels;
    return true;
}

fn lca_query(vertex_count: i64, level_count: i64, depth: i64[:], ancestors: i64[:], a: i64, b: i64) -> i64 {
    if vertex_count <= 0 || level_count <= 0 || depth.len != vertex_count || a < 0 || a >= vertex_count || b < 0 || b >= vertex_count { return -1; }
    var left = a;
    var right = b;
    if depth[left] < depth[right] { swap(left, right); }
    var difference = depth[left] - depth[right];
    var level = 0;
    while difference > 0 {
        if difference & 1 != 0 { left = ancestors[level * vertex_count + left]; }
        difference >>= 1;
        level += 1;
    }
    if left == right { return left; }
    level = level_count;
    while level > 0 {
        level -= 1;
        let left_ancestor = ancestors[level * vertex_count + left];
        let right_ancestor = ancestors[level * vertex_count + right];
        if left_ancestor != right_ancestor { left = left_ancestor; right = right_ancestor; }
    }
    return ancestors[left];
}

fn lca_kth_ancestor(vertex_count: i64, level_count: i64, depth: i64[:], ancestors: i64[:], vertex: i64, k: i64) -> i64 {
    if vertex_count <= 0 || level_count <= 0 || depth.len != vertex_count || vertex < 0 || vertex >= vertex_count || k < 0 || k > depth[vertex] { return -1; }
    var result = vertex;
    var distance = k;
    var level = 0;
    while distance > 0 {
        if distance & 1 != 0 { result = ancestors[level * vertex_count + result]; }
        distance >>= 1;
        level += 1;
    }
    return result;
}

fn lca_distance(vertex_count: i64, level_count: i64, depth: i64[:], ancestors: i64[:], a: i64, b: i64) -> i64 {
    let ancestor = lca_query(vertex_count, level_count, depth, ancestors, a, b);
    if ancestor < 0 { return -1; }
    return depth[a] + depth[b] - 2 * depth[ancestor];
}

fn lca_naive(parent: i64[:], depth: i64[:], a: i64, b: i64) -> i64 {
    var left = a;
    var right = b;
    while depth[left] > depth[right] { left = parent[left]; }
    while depth[right] > depth[left] { right = parent[right]; }
    while left != right { left = parent[left]; right = parent[right]; }
    return left;
}

fn main() {
    let edges: LCAEdge[>..] = [
        LCAEdge { from: 0, to: 1 }, LCAEdge { from: 0, to: 2 },
        LCAEdge { from: 1, to: 3 }, LCAEdge { from: 1, to: 4 },
        LCAEdge { from: 2, to: 5 }, LCAEdge { from: 2, to: 6 },
        LCAEdge { from: 5, to: 7 }, LCAEdge { from: 5, to: 8 },
    ];
    var levels = 0;
    var depth: i64[>..] = [99];
    var ancestors: i64[>..] = [98];
    assert(lca_build(9, edges, 0, levels, depth, ancestors));
    assert(lca_query(9, levels, depth, ancestors, 3, 4) == 1);
    assert(lca_query(9, levels, depth, ancestors, 3, 7) == 0);
    assert(lca_query(9, levels, depth, ancestors, 7, 8) == 5);
    assert(lca_query(9, levels, depth, ancestors, 5, 6) == 2);
    assert(lca_distance(9, levels, depth, ancestors, 3, 7) == 5);
    assert(lca_kth_ancestor(9, levels, depth, ancestors, 7, 2) == 2);
    assert(lca_kth_ancestor(9, levels, depth, ancestors, 7, 3) == 0);
    assert(lca_kth_ancestor(9, levels, depth, ancestors, 7, 4) == -1);
    assert(lca_query(9, levels, depth, ancestors, -1, 1) == -1);

    var state = 19840401;
    for _ in 100 {
        state = (state * 1103515245 + 12345) & 2147483647;
        let vertex_count = state % 32 + 1;
        var parent: i64[>..] = [0];
        var random_depth: i64[>..] = [0];
        var random_edges: LCAEdge[>..] = [];
        for vertex in vertex_count {
            if vertex == 0 { continue; }
            state = (state * 1103515245 + 12345) & 2147483647;
            let ancestor = state % vertex;
            parent.push(ancestor);
            random_depth.push(random_depth[ancestor] + 1);
            random_edges.push(LCAEdge { from: vertex, to: ancestor });
        }
        assert(lca_build(vertex_count, random_edges, 0, levels, depth, ancestors));
        for _ in 100 {
            state = (state * 1103515245 + 12345) & 2147483647;
            let a = state % vertex_count;
            state = (state * 1103515245 + 12345) & 2147483647;
            let b = state % vertex_count;
            let expected = lca_naive(parent, random_depth, a, b);
            assert(lca_query(vertex_count, levels, depth, ancestors, a, b) == expected);
            assert(lca_distance(vertex_count, levels, depth, ancestors, a, b) == random_depth[a] + random_depth[b] - 2 * random_depth[expected]);
        }
    }

    let path_size = 10000;
    var path_edges: LCAEdge[>..] = [];
    for vertex in path_size {
        if vertex + 1 < path_size { path_edges.push(LCAEdge { from: vertex, to: vertex + 1 }); }
    }
    assert(lca_build(path_size, path_edges, 0, levels, depth, ancestors));
    assert(lca_query(path_size, levels, depth, ancestors, path_size - 1, path_size / 2) == path_size / 2);
    assert(lca_distance(path_size, levels, depth, ancestors, 0, path_size - 1) == path_size - 1);

    let invalid_tree: LCAEdge[>..] = [
        LCAEdge { from: 0, to: 1 }, LCAEdge { from: 1, to: 2 }, LCAEdge { from: 2, to: 0 },
    ];
    levels = 77;
    depth = [88];
    ancestors = [99];
    assert(!lca_build(4, invalid_tree, 0, levels, depth, ancestors));
    assert(levels == 77 && depth.len == 1 && depth[0] == 88 && ancestors.len == 1 && ancestors[0] == 99);
    let single: LCAEdge[>..] = [];
    assert(lca_build(1, single, 0, levels, depth, ancestors));
    assert(lca_query(1, levels, depth, ancestors, 0, 0) == 0 && lca_distance(1, levels, depth, ancestors, 0, 0) == 0);
    print("Goose binary-lifting LCA: ok");
}
