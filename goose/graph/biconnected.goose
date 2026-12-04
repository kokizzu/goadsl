import std;

struct BiconnectedEdge { from: i64, to: i64 }
struct BiconnectedDFSFrame { vertex: i64, next_incidence: i64 }
struct BiconnectedOracleFrame { vertex: i64, next_incidence: i64, parent_edge: i64 }

root struct BiconnectedResult {
    component_offsets: i64[>..] = [],
    component_edge_ids: i64[>..] = [],
    articulation_vertices: i64[>..] = [],
}

// Partitions edge IDs into maximal vertex-biconnected blocks. Parallel edges
// remain distinct; each self-loop forms its own one-edge block; isolated
// vertices have no block. Output changes only on success.
fn biconnected_decompose(vertex_count: i64, edges: BiconnectedEdge[:], result: BiconnectedResult&) -> bool {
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
    var is_articulation: bool[>..] = [];
    for _ in vertex_count {
        discovery.push(-1);
        low.push(0);
        parent.push(-1);
        parent_edge.push(-1);
        child_count.push(0);
        is_articulation.push(false);
    }
    var loop_emitted: bool[>..] = [];
    for _ in edges.len { loop_emitted.push(false); }
    var component_offsets: i64[>..] = [0];
    var component_edge_ids: i64[>..] = [];
    var edge_stack: i64[>..] = [];
    var timer = 0;
    for root_vertex in vertex_count {
        if discovery[root_vertex] >= 0 { continue; }
        discovery[root_vertex] = timer;
        low[root_vertex] = timer;
        timer += 1;
        var stack: BiconnectedDFSFrame[>..] = [BiconnectedDFSFrame { vertex: root_vertex, next_incidence: offsets[root_vertex] }];
        while stack.len > 0 {
            let frame_index = stack.len - 1;
            let vertex = stack[frame_index].vertex;
            if stack[frame_index].next_incidence < offsets[vertex + 1] {
                let incidence = stack[frame_index].next_incidence;
                stack[frame_index].next_incidence += 1;
                let edge_id = edge_ids[incidence];
                if edge_id == parent_edge[vertex] { continue; }
                let edge = edges[edge_id];
                if edge.from == edge.to {
                    if !loop_emitted[edge_id] {
                        loop_emitted[edge_id] = true;
                        component_edge_ids.push(edge_id);
                        component_offsets.push(component_edge_ids.len);
                    }
                    continue;
                }
                let neighbor = neighbors[incidence];
                if discovery[neighbor] < 0 {
                    parent[neighbor] = vertex;
                    parent_edge[neighbor] = edge_id;
                    child_count[vertex] += 1;
                    edge_stack.push(edge_id);
                    discovery[neighbor] = timer;
                    low[neighbor] = timer;
                    timer += 1;
                    stack.push(BiconnectedDFSFrame { vertex: neighbor, next_incidence: offsets[neighbor] });
                } else if discovery[neighbor] < discovery[vertex] {
                    edge_stack.push(edge_id);
                    if discovery[neighbor] < low[vertex] { low[vertex] = discovery[neighbor]; }
                }
                continue;
            }

            stack.pop();
            let ancestor = parent[vertex];
            if ancestor < 0 {
                if child_count[vertex] > 1 { is_articulation[vertex] = true; }
                continue;
            }
            if low[vertex] < low[ancestor] { low[ancestor] = low[vertex]; }
            if low[vertex] >= discovery[ancestor] {
                if parent[ancestor] >= 0 { is_articulation[ancestor] = true; }
                while edge_stack.len > 0 {
                    let edge_id = edge_stack.pop();
                    component_edge_ids.push(edge_id);
                    if edge_id == parent_edge[vertex] { break; }
                }
                component_offsets.push(component_edge_ids.len);
            }
        }
    }

    var articulation_vertices: i64[>..] = [];
    for vertex in vertex_count { if is_articulation[vertex] { articulation_vertices.push(vertex); } }
    result.component_offsets = copy(component_offsets);
    result.component_edge_ids = copy(component_edge_ids);
    result.articulation_vertices = copy(articulation_vertices);
    return true;
}

fn biconnected_find(parent: i64[>..]&, edge_id: i64) -> i64 {
    var root = edge_id;
    while parent[root] != root { root = parent[root]; }
    var current = edge_id;
    while parent[current] != current {
        let next = parent[current];
        parent[current] = root;
        current = next;
    }
    return root;
}

fn biconnected_union(parent: i64[>..]&, left: i64, right: i64) {
    let left_root = biconnected_find(parent, left);
    let right_root = biconnected_find(parent, right);
    if left_root != right_root { parent[right_root] = left_root; }
}

fn biconnected_cycle_oracle_matches(vertex_count: i64, edges: BiconnectedEdge[:], result: BiconnectedResult&) -> bool {
    if result.component_offsets.len == 0 || result.component_offsets[0] != 0 || result.component_offsets[result.component_offsets.len - 1] != result.component_edge_ids.len { return false; }
    if result.component_offsets.len == 0 { return false; }
    var actual: i64[>..] = [];
    for _ in edges.len { actual.push(-1); }
    for component in result.component_offsets.len - 1 {
        let start = result.component_offsets[component];
        let end = result.component_offsets[component + 1];
        if start < 0 || start > end || end > result.component_edge_ids.len { return false; }
        for position in start..end {
            let edge_id = result.component_edge_ids[position];
            if edge_id < 0 || edge_id >= edges.len || actual[edge_id] >= 0 { return false; }
            actual[edge_id] = component;
        }
    }
    for edge_id in edges.len { if actual[edge_id] < 0 { return false; } }

    var parent: i64[>..] = [];
    for edge_id in edges.len { parent.push(edge_id); }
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
    for start_vertex in vertex_count {
        var visited: bool[>..] = [];
        for _ in vertex_count { visited.push(false); }
        visited[start_vertex] = true;
        var path_edges: i64[>..] = [];
        var frames: BiconnectedOracleFrame[>..] = [BiconnectedOracleFrame { vertex: start_vertex, next_incidence: offsets[start_vertex], parent_edge: -1 }];
        while frames.len > 0 {
            let frame_index = frames.len - 1;
            let vertex = frames[frame_index].vertex;
            if frames[frame_index].next_incidence >= offsets[vertex + 1] {
                frames.pop();
                if vertex != start_vertex {
                    visited[vertex] = false;
                    path_edges.pop();
                }
                continue;
            }
            let incidence = frames[frame_index].next_incidence;
            frames[frame_index].next_incidence += 1;
            let edge_id = edge_ids[incidence];
            if edge_id == frames[frame_index].parent_edge { continue; }
            let edge = edges[edge_id];
            if edge.from == edge.to { continue; }
            let neighbor = neighbors[incidence];
            if neighbor == start_vertex {
                if path_edges.len > 0 {
                    for path_edge in path_edges { biconnected_union(parent, path_edges[0], path_edge); }
                    biconnected_union(parent, path_edges[0], edge_id);
                }
                continue;
            }
            if neighbor < start_vertex || visited[neighbor] { continue; }
            visited[neighbor] = true;
            path_edges.push(edge_id);
            frames.push(BiconnectedOracleFrame { vertex: neighbor, next_incidence: offsets[neighbor], parent_edge: edge_id });
        }
    }

    for left in edges.len {
        for right in left + 1..edges.len {
            let same_expected = biconnected_find(parent, left) == biconnected_find(parent, right);
            if (actual[left] == actual[right]) != same_expected { return false; }
        }
    }
    return true;
}

fn biconnected_component_count(vertex_count: i64, edges: BiconnectedEdge[:], ignored_vertex: i64) -> i64 {
    var seen: bool[>..] = [];
    for _ in vertex_count { seen.push(false); }
    var components = 0;
    for start in vertex_count {
        if start == ignored_vertex || seen[start] { continue; }
        components += 1;
        seen[start] = true;
        var queue: i64[>..] = [start];
        var head = 0;
        while head < queue.len {
            let vertex = queue[head];
            head += 1;
            for edge in edges {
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

fn biconnected_articulation_oracle_matches(vertex_count: i64, edges: BiconnectedEdge[:], result: BiconnectedResult&) -> bool {
    let base = biconnected_component_count(vertex_count, edges, -1);
    var expected: i64[>..] = [];
    for vertex in vertex_count {
        if biconnected_component_count(vertex_count, edges, vertex) > base { expected.push(vertex); }
    }
    if expected.len != result.articulation_vertices.len { return false; }
    for index in expected.len { if expected[index] != result.articulation_vertices[index] { return false; } }
    return true;
}

fn main() {
    let sample: BiconnectedEdge[>..] = [
        BiconnectedEdge { from: 0, to: 1 }, BiconnectedEdge { from: 1, to: 2 }, BiconnectedEdge { from: 2, to: 0 },
        BiconnectedEdge { from: 1, to: 3 }, BiconnectedEdge { from: 3, to: 4 }, BiconnectedEdge { from: 4, to: 5 },
        BiconnectedEdge { from: 5, to: 3 }, BiconnectedEdge { from: 5, to: 6 }, BiconnectedEdge { from: 6, to: 6 },
    ];
    var result = BiconnectedResult {};
    assert(biconnected_decompose(8, sample, result));
    assert(result.component_offsets.len == 6 && result.component_edge_ids.len == sample.len);
    assert(result.articulation_vertices.len == 3 && result.articulation_vertices[0] == 1 && result.articulation_vertices[1] == 3 && result.articulation_vertices[2] == 5);
    assert(biconnected_cycle_oracle_matches(8, sample, result));
    assert(biconnected_articulation_oracle_matches(8, sample, result));

    let parallel: BiconnectedEdge[>..] = [
        BiconnectedEdge { from: 0, to: 1 }, BiconnectedEdge { from: 1, to: 0 }, BiconnectedEdge { from: 1, to: 1 },
    ];
    assert(biconnected_decompose(3, parallel, result));
    assert(result.component_offsets.len == 3 && result.component_edge_ids.len == 3 && result.articulation_vertices.len == 0);
    assert(biconnected_cycle_oracle_matches(3, parallel, result));

    let no_edges: BiconnectedEdge[>..] = [];
    var empty = BiconnectedResult {};
    assert(biconnected_decompose(0, no_edges, empty));
    assert(empty.component_offsets.len == 1 && empty.component_offsets[0] == 0 && empty.component_edge_ids.len == 0);

    for graph_mask in 1024 {
        var edges: BiconnectedEdge[>..] = [];
        var bit = 0;
        for from in 5 {
            for to in from + 1..5 {
                if graph_mask & ((1 as! i64) << bit) != 0 { edges.push(BiconnectedEdge { from: from, to: to }); }
                bit += 1;
            }
        }
        assert(biconnected_decompose(5, edges, result));
        assert(biconnected_cycle_oracle_matches(5, edges, result));
        assert(biconnected_articulation_oracle_matches(5, edges, result));
    }

    let path_size = 10000;
    var path: BiconnectedEdge[>..] = [];
    for vertex in path_size { if vertex + 1 < path_size { path.push(BiconnectedEdge { from: vertex, to: vertex + 1 }); } }
    assert(biconnected_decompose(path_size, path, result));
    assert(result.component_offsets.len == path.len + 1 && result.articulation_vertices.len == path_size - 2);

    let invalid: BiconnectedEdge[>..] = [BiconnectedEdge { from: 0, to: 2 }];
    let old_component_count = result.component_offsets.len;
    assert(!biconnected_decompose(2, invalid, result));
    assert(result.component_offsets.len == old_component_count && result.articulation_vertices.len == path_size - 2);
    assert(!biconnected_decompose(-1, no_edges, result));
    assert(result.component_offsets.len == old_component_count && result.articulation_vertices.len == path_size - 2);
    print("Goose iterative biconnected edge components: ok");
}
