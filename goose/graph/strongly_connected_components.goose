import std;

struct SCCFrame { vertex: i64, next_edge: i64 }

fn strongly_connected_components(vertex_count: i64, offsets: i64[:], edges: i64[:], component_ids: i64[>..]&, component_offsets: i64[>..]&, component_vertices: i64[>..]&) -> bool {
    if vertex_count < 0 || offsets.len != vertex_count + 1 { return false; }
    if offsets[0] != 0 || offsets[vertex_count] != edges.len { return false; }
    for vertex in vertex_count {
        if offsets[vertex] < 0 || offsets[vertex] > offsets[vertex + 1] || offsets[vertex + 1] > edges.len { return false; }
    }
    for neighbor in edges {
        if neighbor < 0 || neighbor >= vertex_count { return false; }
    }

    while component_ids.len > 0 { component_ids.pop(); }
    while component_offsets.len > 0 { component_offsets.pop(); }
    while component_vertices.len > 0 { component_vertices.pop(); }
    var indices: i64[>..] = [];
    var low: i64[>..] = [];
    var on_stack: bool[>..] = [];
    for _ in vertex_count { component_ids.push(-1); indices.push(-1); low.push(0); on_stack.push(false); }
    var vertex_stack: i64[>..] = [];
    var frames: SCCFrame[>..] = [];
    var next_index = 0;

    for root in vertex_count {
        if indices[root] >= 0 { continue; }
        indices[root] = next_index;
        low[root] = next_index;
        next_index += 1;
        vertex_stack.push(root);
        on_stack[root] = true;
        frames.push(SCCFrame { vertex: root, next_edge: 0 });

        while frames.len > 0 {
            let frame_index = frames.len - 1;
            let vertex = frames[frame_index].vertex;
            let edge_count = offsets[vertex + 1] - offsets[vertex];
            if frames[frame_index].next_edge < edge_count {
                let edge_index = offsets[vertex] + frames[frame_index].next_edge;
                frames[frame_index].next_edge += 1;
                let neighbor = edges[edge_index];
                if indices[neighbor] < 0 {
                    indices[neighbor] = next_index;
                    low[neighbor] = next_index;
                    next_index += 1;
                    vertex_stack.push(neighbor);
                    on_stack[neighbor] = true;
                    frames.push(SCCFrame { vertex: neighbor, next_edge: 0 });
                } else if on_stack[neighbor] && indices[neighbor] < low[vertex] {
                    low[vertex] = indices[neighbor];
                }
                continue;
            }

            if low[vertex] == indices[vertex] {
                let component_id = component_offsets.len;
                component_offsets.push(component_vertices.len);
                loop {
                    let member = vertex_stack.pop();
                    on_stack[member] = false;
                    component_ids[member] = component_id;
                    component_vertices.push(member);
                    if member == vertex { break; }
                }
            }

            frames.pop();
            if frames.len > 0 {
                let parent = frames[frames.len - 1].vertex;
                if low[vertex] < low[parent] { low[parent] = low[vertex]; }
            }
        }
    }
    component_offsets.push(component_vertices.len);
    return true;
}

fn main() {
    let offsets: i64[>..] = [0, 1, 2, 4, 5, 6, 8, 9, 10, 10];
    let edges: i64[>..] = [1, 2, 0, 3, 4, 5, 3, 6, 7, 6];
    var ids: i64[>..] = [];
    var component_offsets: i64[>..] = [];
    var component_vertices: i64[>..] = [];
    assert(strongly_connected_components(9, offsets, edges, ids, component_offsets, component_vertices));
    assert(ids.len == 9 && component_offsets.len == 5 && component_vertices.len == 9);
    assert(ids[0] == ids[1] && ids[1] == ids[2]);
    assert(ids[3] == ids[4] && ids[4] == ids[5]);
    assert(ids[6] == ids[7]);
    assert(ids[8] != ids[0] && ids[8] != ids[3] && ids[8] != ids[6]);
    for component in component_offsets.len - 1 {
        for position in component_offsets[component]..component_offsets[component + 1] {
            assert(ids[component_vertices[position]] == component);
        }
    }

    let old_count = ids.len;
    let bad_offsets: i64[>..] = [0, 1];
    let bad_edges: i64[>..] = [1];
    assert(!strongly_connected_components(1, bad_offsets, bad_edges, ids, component_offsets, component_vertices));
    assert(ids.len == old_count);
    let empty_offsets: i64[>..] = [0];
    let no_edges: i64[>..] = [];
    assert(strongly_connected_components(0, empty_offsets, no_edges, ids, component_offsets, component_vertices));
    assert(ids.len == 0 && component_offsets.len == 1 && component_offsets[0] == 0 && component_vertices.len == 0);
    print("Goose iterative Tarjan SCC: ok");
}
