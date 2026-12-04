import std;
import .strongly_connected_components;

struct GabowFrame { vertex: i64, next_edge: i64 }

// Partitions a directed CSR graph with preorder numbers and two stacks.
// Runs in O(V+E) time and O(V) auxiliary space.
fn gabow_strongly_connected_components(vertex_count: i64, offsets: i64[:], edges: i64[:], component_ids: i64[>..]&, component_offsets: i64[>..]&, component_vertices: i64[>..]&) -> bool {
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
    var preorder: i64[>..] = [];
    for _ in vertex_count { preorder.push(-1); component_ids.push(-1); }
    component_offsets.push(0);
    var vertex_stack: i64[>..] = [];
    var root_stack: i64[>..] = [];
    var frames: GabowFrame[>..] = [];
    var next_preorder = 0;

    for root in vertex_count {
        if preorder[root] >= 0 { continue; }
        preorder[root] = next_preorder;
        next_preorder += 1;
        vertex_stack.push(root);
        root_stack.push(root);
        frames.push(GabowFrame { vertex: root, next_edge: offsets[root] });

        while frames.len > 0 {
            let frame_index = frames.len - 1;
            let vertex = frames[frame_index].vertex;
            if frames[frame_index].next_edge < offsets[vertex + 1] {
                let neighbor = edges[frames[frame_index].next_edge];
                frames[frame_index].next_edge += 1;
                if preorder[neighbor] < 0 {
                    preorder[neighbor] = next_preorder;
                    next_preorder += 1;
                    vertex_stack.push(neighbor);
                    root_stack.push(neighbor);
                    frames.push(GabowFrame { vertex: neighbor, next_edge: offsets[neighbor] });
                } else if component_ids[neighbor] < 0 {
                    while root_stack.len > 0 && preorder[root_stack[root_stack.len - 1]] > preorder[neighbor] {
                        root_stack.pop();
                    }
                }
                continue;
            }

            if root_stack.len > 0 && root_stack[root_stack.len - 1] == vertex {
                root_stack.pop();
                let component_id = component_offsets.len - 1;
                loop {
                    let member = vertex_stack.pop();
                    component_ids[member] = component_id;
                    component_vertices.push(member);
                    if member == vertex { break; }
                }
                component_offsets.push(component_vertices.len);
            }
            frames.pop();
        }
    }
    return true;
}

fn gabow_same_partition(left: i64[:], right: i64[:]) -> bool {
    if left.len != right.len { return false; }
    var left_to_right: i64[>..] = [];
    var right_to_left: i64[>..] = [];
    for _ in left.len { left_to_right.push(-1); right_to_left.push(-1); }
    for vertex in left.len {
        let left_id = left[vertex];
        let right_id = right[vertex];
        if left_id < 0 || left_id >= left.len || right_id < 0 || right_id >= right.len { return false; }
        if left_to_right[left_id] >= 0 && left_to_right[left_id] != right_id { return false; }
        if right_to_left[right_id] >= 0 && right_to_left[right_id] != left_id { return false; }
        left_to_right[left_id] = right_id;
        right_to_left[right_id] = left_id;
    }
    return true;
}

fn main() {
    let offsets: i64[>..] = [0, 1, 2, 4, 5, 6, 8, 9, 10, 10];
    let edges: i64[>..] = [1, 2, 0, 3, 4, 5, 3, 6, 7, 6];
    var ids: i64[>..] = [];
    var component_offsets: i64[>..] = [];
    var component_vertices: i64[>..] = [];
    var tarjan_ids: i64[>..] = [];
    var tarjan_offsets: i64[>..] = [];
    var tarjan_vertices: i64[>..] = [];
    assert(gabow_strongly_connected_components(9, offsets, edges, ids, component_offsets, component_vertices));
    assert(strongly_connected_components(9, offsets, edges, tarjan_ids, tarjan_offsets, tarjan_vertices));
    assert(component_offsets.len == 5 && component_vertices.len == 9);
    assert(gabow_same_partition(ids, tarjan_ids));
    for component in component_offsets.len - 1 {
        for position in component_offsets[component]..component_offsets[component + 1] {
            assert(ids[component_vertices[position]] == component);
        }
    }

    // Exhaustively compare all loop-free directed graphs on four vertices.
    for sample in 4096 {
        var generated_offsets: i64[>..] = [0];
        var generated_edges: i64[>..] = [];
        var edge_bit = 0;
        for from in 4 {
            for to in 4 {
                if from == to { continue; }
                if sample & (1 << edge_bit) != 0 { generated_edges.push(to); }
                edge_bit += 1;
            }
            generated_offsets.push(generated_edges.len);
        }
        assert(gabow_strongly_connected_components(4, generated_offsets, generated_edges, ids, component_offsets, component_vertices));
        assert(strongly_connected_components(4, generated_offsets, generated_edges, tarjan_ids, tarjan_offsets, tarjan_vertices));
        assert(gabow_same_partition(ids, tarjan_ids));
    }

    let old_count = ids.len;
    let bad_offsets: i64[>..] = [0, 1];
    let bad_edges: i64[>..] = [1];
    assert(!gabow_strongly_connected_components(1, bad_offsets, bad_edges, ids, component_offsets, component_vertices));
    assert(ids.len == old_count);
    let empty_offsets: i64[>..] = [0];
    let no_edges: i64[>..] = [];
    assert(gabow_strongly_connected_components(0, empty_offsets, no_edges, ids, component_offsets, component_vertices));
    assert(ids.len == 0 && component_offsets.len == 1 && component_offsets[0] == 0 && component_vertices.len == 0);

    let count = 20000;
    var chain_offsets: i64[>..] = [0];
    var chain_edges: i64[>..] = [];
    for vertex in count {
        if vertex + 1 < count { chain_edges.push(vertex + 1); }
        chain_offsets.push(chain_edges.len);
    }
    assert(gabow_strongly_connected_components(count, chain_offsets, chain_edges, ids, component_offsets, component_vertices));
    assert(ids.len == count && component_offsets.len == count + 1 && component_vertices.len == count);
    print("Goose iterative Gabow SCC: ok");
}
