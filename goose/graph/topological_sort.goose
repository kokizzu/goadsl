import std;

// Returns a deterministic topological order from CSR input. Returns false for
// malformed input or a cycle, leaving the output unchanged.
fn topological_sort(vertex_count: i64, offsets: i64[:], neighbors: i64[:], order: i64[>..]&) -> bool {
    if vertex_count < 0 || offsets.len != vertex_count + 1 { return false; }
    if offsets[0] != 0 || offsets[vertex_count] != neighbors.len { return false; }
    for vertex in vertex_count {
        if offsets[vertex] < 0 || offsets[vertex] > offsets[vertex + 1] || offsets[vertex + 1] > neighbors.len { return false; }
    }
    for neighbor in neighbors {
        if neighbor < 0 || neighbor >= vertex_count { return false; }
    }

    var indegree: i64[>..] = [];
    for _ in vertex_count { indegree.push(0); }
    for vertex in vertex_count {
        for edge_index in offsets[vertex]..offsets[vertex + 1] {
            indegree[neighbors[edge_index]] += 1;
        }
    }

    var queue: i64[>..] = [];
    for vertex in vertex_count { if indegree[vertex] == 0 { queue.push(vertex); } }
    var computed: i64[>..] = [];
    var queue_head = 0;
    while queue_head < queue.len {
        let vertex = queue[queue_head];
        queue_head += 1;
        computed.push(vertex);
        for edge_index in offsets[vertex]..offsets[vertex + 1] {
            let neighbor = neighbors[edge_index];
            indegree[neighbor] -= 1;
            if indegree[neighbor] == 0 { queue.push(neighbor); }
        }
    }
    if computed.len != vertex_count { return false; }

    while order.len > 0 { order.pop(); }
    for vertex in computed { order.push(vertex); }
    return true;
}

fn main() {
    let offsets: i64[>..] = [0, 2, 4, 5, 6, 7, 7];
    let neighbors: i64[>..] = [2, 3, 3, 4, 5, 5, 5];
    var order: i64[>..] = [91];
    assert(topological_sort(6, offsets, neighbors, order));
    assert(order.len == 6);
    var position: i64[>..] = [];
    for _ in 6 { position.push(-1); }
    for index in 6 { position[order[index]] = index; }
    for from in 6 {
        for edge_index in offsets[from]..offsets[from + 1] {
            assert(position[from] < position[neighbors[edge_index]]);
        }
    }
    assert(order[0] == 0 && order[1] == 1);

    for graph_mask in 64 {
        var dag_offsets: i64[>..] = [0];
        var dag_neighbors: i64[>..] = [];
        var bit = 0;
        for from in 4 {
            for to in from + 1..4 {
                if graph_mask & ((1 as! i64) << bit) != 0 { dag_neighbors.push(to); }
                bit += 1;
            }
            dag_offsets.push(dag_neighbors.len);
        }
        assert(topological_sort(4, dag_offsets, dag_neighbors, order));
        for from in 4 {
            for edge_index in dag_offsets[from]..dag_offsets[from + 1] {
                var from_position = -1;
                var to_position = -1;
                for index in 4 {
                    if order[index] == from { from_position = index; }
                    if order[index] == dag_neighbors[edge_index] { to_position = index; }
                }
                assert(from_position < to_position);
            }
        }
    }

    let cycle_offsets: i64[>..] = [0, 1, 2, 3, 3];
    let cycle_neighbors: i64[>..] = [1, 2, 0];
    order = [77];
    assert(!topological_sort(4, cycle_offsets, cycle_neighbors, order));
    assert(order.len == 1 && order[0] == 77);
    let bad_offsets: i64[>..] = [0, 1];
    let bad_neighbors: i64[>..] = [1];
    assert(!topological_sort(1, bad_offsets, bad_neighbors, order));
    assert(order.len == 1 && order[0] == 77);
    let empty_offsets: i64[>..] = [0];
    let empty_neighbors: i64[>..] = [];
    assert(topological_sort(0, empty_offsets, empty_neighbors, order) && order.len == 0);
    print("Goose Kahn topological sort: ok");
}
