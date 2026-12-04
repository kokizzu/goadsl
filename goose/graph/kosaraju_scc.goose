import std;
import .strongly_connected_components;

struct KosarajuFrame { vertex: i64, next_edge: i64 }

// Partitions a directed CSR graph with two iterative depth-first passes.
// Runs in O(V+E) time and O(V+E) auxiliary space.
fn kosaraju_strongly_connected_components(vertex_count: i64, offsets: i64[:], edges: i64[:], component_ids: i64[>..]&, component_offsets: i64[>..]&, component_vertices: i64[>..]&) -> bool {
    if vertex_count < 0 || offsets.len != vertex_count + 1 { return false; }
    if offsets[0] != 0 || offsets[vertex_count] != edges.len { return false; }
    for vertex in vertex_count {
        if offsets[vertex] < 0 || offsets[vertex] > offsets[vertex + 1] || offsets[vertex + 1] > edges.len { return false; }
    }
    for neighbor in edges {
        if neighbor < 0 || neighbor >= vertex_count { return false; }
    }

    var reverse_offsets: i64[>..] = [];
    for _ in vertex_count + 1 { reverse_offsets.push(0); }
    for edge_index in edges.len { reverse_offsets[edges[edge_index] + 1] += 1; }
    for vertex in vertex_count { reverse_offsets[vertex + 1] += reverse_offsets[vertex]; }
    var next_offset: i64[>..] = [];
    for vertex in vertex_count { next_offset.push(reverse_offsets[vertex]); }
    var reverse_edges: i64[>..] = [];
    for _ in edges.len { reverse_edges.push(0); }
    for from in vertex_count {
        for edge_index in offsets[from]..offsets[from + 1] {
            let to = edges[edge_index];
            reverse_edges[next_offset[to]] = from;
            next_offset[to] += 1;
        }
    }

    var visited: bool[>..] = [];
    for _ in vertex_count { visited.push(false); }
    var finish_order: i64[>..] = [];
    var frames: KosarajuFrame[>..] = [];
    for root in vertex_count {
        if visited[root] { continue; }
        visited[root] = true;
        frames.push(KosarajuFrame { vertex: root, next_edge: offsets[root] });
        while frames.len > 0 {
            let frame_index = frames.len - 1;
            let vertex = frames[frame_index].vertex;
            if frames[frame_index].next_edge < offsets[vertex + 1] {
                let neighbor = edges[frames[frame_index].next_edge];
                frames[frame_index].next_edge += 1;
                if !visited[neighbor] {
                    visited[neighbor] = true;
                    frames.push(KosarajuFrame { vertex: neighbor, next_edge: offsets[neighbor] });
                }
                continue;
            }
            finish_order.push(vertex);
            frames.pop();
        }
    }

    while component_ids.len > 0 { component_ids.pop(); }
    while component_offsets.len > 0 { component_offsets.pop(); }
    while component_vertices.len > 0 { component_vertices.pop(); }
    for _ in vertex_count { component_ids.push(-1); }
    component_offsets.push(0);
    var stack: i64[>..] = [];
    var order_index = finish_order.len;
    while order_index > 0 {
        order_index -= 1;
        let root = finish_order[order_index];
        if component_ids[root] >= 0 { continue; }
        let component_id = component_offsets.len - 1;
        component_ids[root] = component_id;
        stack.push(root);
        while stack.len > 0 {
            let vertex = stack.pop();
            component_vertices.push(vertex);
            for edge_index in reverse_offsets[vertex]..reverse_offsets[vertex + 1] {
                let neighbor = reverse_edges[edge_index];
                if component_ids[neighbor] >= 0 { continue; }
                component_ids[neighbor] = component_id;
                stack.push(neighbor);
            }
        }
        component_offsets.push(component_vertices.len);
    }
    return true;
}

fn kosaraju_same_partition(left: i64[:], right: i64[:]) -> bool {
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
    assert(kosaraju_strongly_connected_components(9, offsets, edges, ids, component_offsets, component_vertices));
    assert(strongly_connected_components(9, offsets, edges, tarjan_ids, tarjan_offsets, tarjan_vertices));
    assert(component_offsets.len == 5 && component_vertices.len == 9);
    assert(kosaraju_same_partition(ids, tarjan_ids));

    // Check every loop-free directed graph on four vertices against Tarjan.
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
        assert(kosaraju_strongly_connected_components(4, generated_offsets, generated_edges, ids, component_offsets, component_vertices));
        assert(strongly_connected_components(4, generated_offsets, generated_edges, tarjan_ids, tarjan_offsets, tarjan_vertices));
        assert(kosaraju_same_partition(ids, tarjan_ids));
    }

    let old_count = ids.len;
    let bad_offsets: i64[>..] = [0, 1];
    let bad_edges: i64[>..] = [1];
    assert(!kosaraju_strongly_connected_components(1, bad_offsets, bad_edges, ids, component_offsets, component_vertices));
    assert(ids.len == old_count);
    let empty_offsets: i64[>..] = [0];
    let no_edges: i64[>..] = [];
    assert(kosaraju_strongly_connected_components(0, empty_offsets, no_edges, ids, component_offsets, component_vertices));
    assert(ids.len == 0 && component_offsets.len == 1 && component_offsets[0] == 0 && component_vertices.len == 0);

    let count = 20000;
    var chain_offsets: i64[>..] = [0];
    var chain_edges: i64[>..] = [];
    for vertex in count {
        if vertex + 1 < count { chain_edges.push(vertex + 1); }
        chain_offsets.push(chain_edges.len);
    }
    assert(kosaraju_strongly_connected_components(count, chain_offsets, chain_edges, ids, component_offsets, component_vertices));
    assert(ids.len == count && component_offsets.len == count + 1 && component_vertices.len == count);
    print("Goose iterative Kosaraju SCC: ok");
}
