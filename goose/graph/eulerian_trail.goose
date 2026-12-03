import std;

struct EulerEdge { from: i64, to: i64 }

fn euler_build_csr(vertex_count: i64, edges: EulerEdge[:], undirected: bool, offsets: i64[>..]&, neighbors: i64[>..]&, edge_ids: i64[>..]&, out_degree: i64[>..]&, in_degree: i64[>..]&) {
    for _ in vertex_count { out_degree.push(0); in_degree.push(0); }
    for edge in edges {
        out_degree[edge.from] += 1;
        in_degree[edge.to] += 1;
        if undirected {
            out_degree[edge.to] += 1;
            in_degree[edge.from] += 1;
        }
    }
    offsets.push(0);
    for vertex in vertex_count { offsets.push(offsets[vertex] + out_degree[vertex]); }
    var cursor: i64[>..] = [];
    for vertex in vertex_count { cursor.push(offsets[vertex]); }
    var arc_count = edges.len;
    if undirected { arc_count *= 2; }
    for _ in arc_count { neighbors.push(0); edge_ids.push(0); }
    for edge_index in edges.len {
        let edge = edges[edge_index];
        let from_slot = cursor[edge.from];
        neighbors[from_slot] = edge.to;
        edge_ids[from_slot] = edge_index;
        cursor[edge.from] += 1;
        if undirected {
            let to_slot = cursor[edge.to];
            neighbors[to_slot] = edge.from;
            edge_ids[to_slot] = edge_index;
            cursor[edge.to] += 1;
        }
    }
}

fn euler_find_csr(vertex_count: i64, edge_count: i64, offsets: i64[:], neighbors: i64[:], edge_ids: i64[:], start: i64, trail: i64[>..]&) -> bool {
    if edge_count == 0 {
        while trail.len > 0 { trail.pop(); }
        return true;
    }
    if start < 0 || start >= vertex_count { return false; }
    var used: bool[>..] = [];
    var next_edge: i64[>..] = [];
    for _ in edge_count { used.push(false); }
    for vertex in vertex_count { next_edge.push(offsets[vertex]); }
    var stack: i64[>..] = [start];
    var computed: i64[>..] = [];
    while stack.len > 0 {
        let vertex = stack[stack.len - 1];
        while next_edge[vertex] < offsets[vertex + 1] && used[edge_ids[next_edge[vertex]]] {
            next_edge[vertex] += 1;
        }
        if next_edge[vertex] == offsets[vertex + 1] {
            computed.push(stack.pop());
            continue;
        }
        let incidence = next_edge[vertex];
        next_edge[vertex] += 1;
        let edge_id = edge_ids[incidence];
        if used[edge_id] { continue; }
        used[edge_id] = true;
        stack.push(neighbors[incidence]);
    }
    if computed.len != edge_count + 1 { return false; }
    var left = 0;
    var right = computed.len - 1;
    while left < right { swap(computed[left], computed[right]); left += 1; right -= 1; }
    while trail.len > 0 { trail.pop(); }
    for vertex in computed { trail.push(vertex); }
    return true;
}

// Returns a vertex trail using every directed edge once. Returns false for
// invalid input or when degree/connectivity conditions do not admit a trail.
// A failed call leaves the output unchanged.
fn directed_eulerian_trail(vertex_count: i64, edges: EulerEdge[:], trail: i64[>..]&) -> bool {
    if vertex_count < 0 { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count { return false; }
    }
    var offsets: i64[>..] = [];
    var neighbors: i64[>..] = [];
    var edge_ids: i64[>..] = [];
    var out_degree: i64[>..] = [];
    var in_degree: i64[>..] = [];
    euler_build_csr(vertex_count, edges, false, offsets, neighbors, edge_ids, out_degree, in_degree);
    var start = -1;
    var starts = 0;
    var ends = 0;
    for vertex in vertex_count {
        let difference = out_degree[vertex] - in_degree[vertex];
        if difference == 1 { start = vertex; starts += 1; }
        else if difference == -1 { ends += 1; }
        else if difference != 0 { return false; }
    }
    if !((starts == 0 && ends == 0) || (starts == 1 && ends == 1)) { return false; }
    if start < 0 {
        for vertex in vertex_count {
            if out_degree[vertex] > 0 { start = vertex; break; }
        }
    }
    return euler_find_csr(vertex_count, edges.len, offsets, neighbors, edge_ids, start, trail);
}

// Returns a vertex trail using every undirected edge once. Parallel edges and
// self-loops count separately; each self-loop contributes two to its degree.
fn undirected_eulerian_trail(vertex_count: i64, edges: EulerEdge[:], trail: i64[>..]&) -> bool {
    if vertex_count < 0 { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count { return false; }
    }
    var offsets: i64[>..] = [];
    var neighbors: i64[>..] = [];
    var edge_ids: i64[>..] = [];
    var degree: i64[>..] = [];
    var unused: i64[>..] = [];
    euler_build_csr(vertex_count, edges, true, offsets, neighbors, edge_ids, degree, unused);
    var start = -1;
    var odd_count = 0;
    for vertex in vertex_count {
        if degree[vertex] % 2 != 0 {
            if start < 0 { start = vertex; }
            odd_count += 1;
        }
    }
    if odd_count != 0 && odd_count != 2 { return false; }
    if start < 0 {
        for vertex in vertex_count {
            if degree[vertex] > 0 { start = vertex; break; }
        }
    }
    return euler_find_csr(vertex_count, edges.len, offsets, neighbors, edge_ids, start, trail);
}

fn euler_weakly_connected(vertex_count: i64, edges: EulerEdge[:], start: i64) -> bool {
    if edges.len == 0 { return true; }
    var seen: bool[>..] = [];
    for _ in vertex_count { seen.push(false); }
    if start < 0 || start >= vertex_count { return false; }
    seen[start] = true;
    var queue: i64[>..] = [start];
    var queue_head = 0;
    while queue_head < queue.len {
        let vertex = queue[queue_head];
        queue_head += 1;
        for edge in edges {
            var neighbor = -1;
            if edge.from == vertex { neighbor = edge.to; }
            else if edge.to == vertex { neighbor = edge.from; }
            if neighbor >= 0 && !seen[neighbor] { seen[neighbor] = true; queue.push(neighbor); }
        }
    }
    for edge in edges { if !seen[edge.from] || !seen[edge.to] { return false; } }
    return true;
}

fn euler_expected_directed(vertex_count: i64, edges: EulerEdge[:]) -> bool {
    if edges.len == 0 { return true; }
    var out_degree: i64[>..] = [];
    var in_degree: i64[>..] = [];
    for _ in vertex_count { out_degree.push(0); in_degree.push(0); }
    for edge in edges { out_degree[edge.from] += 1; in_degree[edge.to] += 1; }
    var start = -1;
    var starts = 0;
    var ends = 0;
    for vertex in vertex_count {
        let difference = out_degree[vertex] - in_degree[vertex];
        if difference == 1 { start = vertex; starts += 1; }
        else if difference == -1 { ends += 1; }
        else if difference != 0 { return false; }
    }
    if !((starts == 0 && ends == 0) || (starts == 1 && ends == 1)) { return false; }
    if start < 0 { for vertex in vertex_count { if out_degree[vertex] > 0 { start = vertex; break; } } }
    return euler_weakly_connected(vertex_count, edges, start);
}

fn euler_expected_undirected(vertex_count: i64, edges: EulerEdge[:]) -> bool {
    if edges.len == 0 { return true; }
    var degree: i64[>..] = [];
    for _ in vertex_count { degree.push(0); }
    for edge in edges { degree[edge.from] += 1; degree[edge.to] += 1; }
    var start = -1;
    var odd_count = 0;
    for vertex in vertex_count {
        if degree[vertex] % 2 != 0 { if start < 0 { start = vertex; } odd_count += 1; }
    }
    if odd_count != 0 && odd_count != 2 { return false; }
    if start < 0 { for vertex in vertex_count { if degree[vertex] > 0 { start = vertex; break; } } }
    return euler_weakly_connected(vertex_count, edges, start);
}

fn euler_path_valid(edges: EulerEdge[:], trail: i64[:], undirected: bool) -> bool {
    if edges.len == 0 { return trail.len == 0; }
    if trail.len != edges.len + 1 { return false; }
    var used: bool[>..] = [];
    for _ in edges.len { used.push(false); }
    for index in 0..trail.len - 1 {
        var found = false;
        for edge_index in edges.len {
            if used[edge_index] { continue; }
            let edge = edges[edge_index];
            if edge.from == trail[index] && edge.to == trail[index + 1]
                || undirected && edge.to == trail[index] && edge.from == trail[index + 1] {
                used[edge_index] = true;
                found = true;
                break;
            }
        }
        if !found { return false; }
    }
    for edge_used in used { if !edge_used { return false; } }
    return true;
}

fn main() {
    let open_edges: EulerEdge[>..] = [
        EulerEdge { from: 0, to: 1 }, EulerEdge { from: 1, to: 2 },
        EulerEdge { from: 2, to: 0 }, EulerEdge { from: 0, to: 3 },
    ];
    var trail: i64[>..] = [77];
    assert(directed_eulerian_trail(5, open_edges, trail));
    assert(euler_path_valid(open_edges, trail, false) && trail[0] == 0 && trail[trail.len - 1] == 3);
    assert(undirected_eulerian_trail(5, open_edges, trail));
    assert(euler_path_valid(open_edges, trail, true) && trail[0] == 0 && trail[trail.len - 1] == 3);

    let directed_circuit: EulerEdge[>..] = [
        EulerEdge { from: 0, to: 1 }, EulerEdge { from: 0, to: 1 },
        EulerEdge { from: 1, to: 0 }, EulerEdge { from: 1, to: 0 },
        EulerEdge { from: 1, to: 1 },
    ];
    assert(directed_eulerian_trail(3, directed_circuit, trail));
    assert(euler_path_valid(directed_circuit, trail, false) && trail[0] == trail[trail.len - 1]);
    let undirected_circuit: EulerEdge[>..] = [
        EulerEdge { from: 0, to: 1 }, EulerEdge { from: 0, to: 1 }, EulerEdge { from: 1, to: 1 },
    ];
    assert(undirected_eulerian_trail(3, undirected_circuit, trail));
    assert(euler_path_valid(undirected_circuit, trail, true) && trail[0] == trail[trail.len - 1]);

    for graph_mask in 512 {
        var graph_edges: EulerEdge[>..] = [];
        var bit = 0;
        for from in 3 {
            for to in 3 {
                if graph_mask & ((1 as! i64) << bit) != 0 { graph_edges.push(EulerEdge { from: from, to: to }); }
                bit += 1;
            }
        }
        let expected = euler_expected_directed(3, graph_edges);
        let found = directed_eulerian_trail(3, graph_edges, trail);
        assert(found == expected);
        if found { assert(euler_path_valid(graph_edges, trail, false)); }
    }
    for graph_mask in 64 {
        var graph_edges: EulerEdge[>..] = [];
        var bit = 0;
        for from in 4 {
            for to in from + 1..4 {
                if graph_mask & ((1 as! i64) << bit) != 0 { graph_edges.push(EulerEdge { from: from, to: to }); }
                bit += 1;
            }
        }
        let expected = euler_expected_undirected(4, graph_edges);
        let found = undirected_eulerian_trail(4, graph_edges, trail);
        assert(found == expected);
        if found { assert(euler_path_valid(graph_edges, trail, true)); }
    }

    let disconnected: EulerEdge[>..] = [EulerEdge { from: 0, to: 1 }, EulerEdge { from: 2, to: 3 }];
    trail = [88];
    assert(!directed_eulerian_trail(4, disconnected, trail));
    assert(trail.len == 1 && trail[0] == 88);
    assert(!undirected_eulerian_trail(4, disconnected, trail));
    assert(trail.len == 1 && trail[0] == 88);
    let invalid: EulerEdge[>..] = [EulerEdge { from: 0, to: 1 }];
    assert(!directed_eulerian_trail(1, invalid, trail));
    assert(!undirected_eulerian_trail(1, invalid, trail));
    assert(trail.len == 1 && trail[0] == 88);
    let empty: EulerEdge[>..] = [];
    assert(directed_eulerian_trail(0, empty, trail) && trail.len == 0);
    assert(undirected_eulerian_trail(0, empty, trail) && trail.len == 0);
    print("Goose Hierholzer directed and undirected trails: ok");
}
