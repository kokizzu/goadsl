import std;

struct UndirectedEdge { from: i64, to: i64 }

// Returns bridge edges and articulation vertices for an undirected multigraph.
// Returns false for invalid input; output arrays change only on success.
fn undirected_low_link(vertex_count: i64, edges: UndirectedEdge[:], bridges: UndirectedEdge[>..]&, articulation_points: i64[>..]&) -> bool {
    if vertex_count < 0 { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count { return false; }
    }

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

    var discovery: i64[>..] = [];
    var low: i64[>..] = [];
    var parent: i64[>..] = [];
    var parent_edge: i64[>..] = [];
    var child_count: i64[>..] = [];
    var next_edge: i64[>..] = [];
    var is_articulation: bool[>..] = [];
    for _ in vertex_count {
        discovery.push(-1);
        low.push(0);
        parent.push(-1);
        parent_edge.push(-1);
        child_count.push(0);
        next_edge.push(0);
        is_articulation.push(false);
    }

    var computed_bridges: UndirectedEdge[>..] = [];
    var timer = 0;
    for root in vertex_count {
        if discovery[root] >= 0 { continue; }
        discovery[root] = timer;
        low[root] = timer;
        timer += 1;
        next_edge[root] = offsets[root];
        var stack: i64[>..] = [root];
        while stack.len > 0 {
            let vertex = stack[stack.len - 1];
            if next_edge[vertex] < offsets[vertex + 1] {
                let incidence = next_edge[vertex];
                next_edge[vertex] += 1;
                let edge_id = edge_ids[incidence];
                if edge_id == parent_edge[vertex] { continue; }
                let neighbor = neighbors[incidence];
                if discovery[neighbor] < 0 {
                    parent[neighbor] = vertex;
                    parent_edge[neighbor] = edge_id;
                    child_count[vertex] += 1;
                    discovery[neighbor] = timer;
                    low[neighbor] = timer;
                    timer += 1;
                    next_edge[neighbor] = offsets[neighbor];
                    stack.push(neighbor);
                } else if discovery[neighbor] < low[vertex] {
                    low[vertex] = discovery[neighbor];
                }
                continue;
            }

            stack.pop();
            let ancestor = parent[vertex];
            if ancestor < 0 {
                if child_count[vertex] > 1 { is_articulation[vertex] = true; }
                continue;
            }
            if low[vertex] > discovery[ancestor] {
                let edge = edges[parent_edge[vertex]];
                if edge.from <= edge.to { computed_bridges.push(edge); }
                else { computed_bridges.push(UndirectedEdge { from: edge.to, to: edge.from }); }
            }
            if parent[ancestor] >= 0 && low[vertex] >= discovery[ancestor] { is_articulation[ancestor] = true; }
            if low[vertex] < low[ancestor] { low[ancestor] = low[vertex]; }
        }
    }

    var computed_articulation: i64[>..] = [];
    for vertex in vertex_count { if is_articulation[vertex] { computed_articulation.push(vertex); } }
    while bridges.len > 0 { bridges.pop(); }
    while articulation_points.len > 0 { articulation_points.pop(); }
    for edge in computed_bridges { bridges.push(edge); }
    for vertex in computed_articulation { articulation_points.push(vertex); }
    return true;
}

fn low_link_components(vertex_count: i64, edges: UndirectedEdge[:], ignored_edge: i64, ignored_vertex: i64) -> i64 {
    var seen: bool[>..] = [];
    for _ in vertex_count { seen.push(false); }
    var components = 0;
    for start in vertex_count {
        if start == ignored_vertex || seen[start] { continue; }
        components += 1;
        seen[start] = true;
        var queue: i64[>..] = [start];
        var queue_head = 0;
        while queue_head < queue.len {
            let vertex = queue[queue_head];
            queue_head += 1;
            for edge_index in edges.len {
                if edge_index == ignored_edge { continue; }
                let edge = edges[edge_index];
                var neighbor = -1;
                if edge.from == vertex { neighbor = edge.to; }
                else if edge.to == vertex { neighbor = edge.from; }
                if neighbor >= 0 && neighbor != ignored_vertex && !seen[neighbor] {
                    seen[neighbor] = true;
                    queue.push(neighbor);
                }
            }
        }
    }
    return components;
}

fn main() {
    let edges: UndirectedEdge[>..] = [
        UndirectedEdge { from: 0, to: 1 }, UndirectedEdge { from: 1, to: 2 }, UndirectedEdge { from: 2, to: 0 },
        UndirectedEdge { from: 1, to: 3 }, UndirectedEdge { from: 3, to: 4 }, UndirectedEdge { from: 4, to: 5 },
        UndirectedEdge { from: 5, to: 3 }, UndirectedEdge { from: 5, to: 6 },
    ];
    var bridges: UndirectedEdge[>..] = [];
    var articulation: i64[>..] = [];
    assert(undirected_low_link(7, edges, bridges, articulation));
    assert(bridges.len == 2 && bridges[0].from == 5 && bridges[0].to == 6 && bridges[1].from == 1 && bridges[1].to == 3);
    assert(articulation.len == 3 && articulation[0] == 1 && articulation[1] == 3 && articulation[2] == 5);

    let multigraph: UndirectedEdge[>..] = [
        UndirectedEdge { from: 0, to: 1 }, UndirectedEdge { from: 1, to: 0 }, UndirectedEdge { from: 1, to: 1 },
    ];
    assert(undirected_low_link(3, multigraph, bridges, articulation));
    assert(bridges.len == 0 && articulation.len == 0);

    let path_size = 10000;
    var path: UndirectedEdge[>..] = [];
    for vertex in path_size {
        if vertex + 1 < path_size { path.push(UndirectedEdge { from: vertex, to: vertex + 1 }); }
    }
    assert(undirected_low_link(path_size, path, bridges, articulation));
    assert(bridges.len == path_size - 1 && articulation.len == path_size - 2);
    assert(bridges[0].from == path_size - 2 && bridges[0].to == path_size - 1);
    assert(articulation[0] == 1 && articulation[articulation.len - 1] == path_size - 2);

    for graph_mask in 1024 {
        var graph_edges: UndirectedEdge[>..] = [];
        var bit = 0;
        for from in 5 {
            for to in from + 1..5 {
                if graph_mask & ((1 as! i64) << bit) != 0 { graph_edges.push(UndirectedEdge { from: from, to: to }); }
                bit += 1;
            }
        }
        assert(undirected_low_link(5, graph_edges, bridges, articulation));
        let base_components = low_link_components(5, graph_edges, -1, -1);
        var expected_bridges = 0;
        for edge_index in graph_edges.len {
            let is_bridge = low_link_components(5, graph_edges, edge_index, -1) > base_components;
            if is_bridge { expected_bridges += 1; }
            var found = false;
            for bridge in bridges {
                if bridge.from == graph_edges[edge_index].from && bridge.to == graph_edges[edge_index].to { found = true; }
            }
            assert(found == is_bridge);
        }
        assert(bridges.len == expected_bridges);
        var expected_articulation = 0;
        for vertex in 5 {
            let is_articulation = low_link_components(5, graph_edges, -1, vertex) > base_components;
            if is_articulation { expected_articulation += 1; }
            var found = false;
            for value in articulation { if value == vertex { found = true; } }
            assert(found == is_articulation);
        }
        assert(articulation.len == expected_articulation);
    }

    let invalid: UndirectedEdge[>..] = [UndirectedEdge { from: 0, to: 2 }];
    bridges = [UndirectedEdge { from: 88, to: 89 }];
    articulation = [91];
    assert(!undirected_low_link(2, invalid, bridges, articulation));
    assert(bridges.len == 1 && bridges[0].from == 88 && articulation.len == 1 && articulation[0] == 91);
    print("Goose iterative undirected low-link: ok");
}
