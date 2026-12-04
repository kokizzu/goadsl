import std;

const DAG_SP_MAX_DISTANCE: i64 = 9223372036854775807;
const DAG_SP_MIN_DISTANCE: i64 = -9223372036854775808;

struct DAGShortestPathEdge { to: i64, weight: i64 }

// Computes single-source shortest paths in O(V+E) for a DAG, including
// negative weights. Returns false for malformed CSR, any directed cycle, or
// an unrepresentable path distance; output arrays change only on success.
fn dag_shortest_paths(vertex_count: i64, offsets: i64[:], edges: DAGShortestPathEdge[:], source: i64, distance: i64[>..]&, previous: i64[>..]&) -> bool {
    if vertex_count < 0 || source < 0 || source >= vertex_count || offsets.len != vertex_count + 1 { return false; }
    if offsets[0] != 0 || offsets[vertex_count] != edges.len { return false; }
    for vertex in vertex_count {
        if offsets[vertex] < 0 || offsets[vertex] > offsets[vertex + 1] || offsets[vertex + 1] > edges.len { return false; }
    }
    for edge in edges { if edge.to < 0 || edge.to >= vertex_count { return false; } }

    var indegree: i64[>..] = [];
    for _ in vertex_count { indegree.push(0); }
    for edge in edges { indegree[edge.to] += 1; }
    var queue: i64[>..] = [];
    for vertex in vertex_count { if indegree[vertex] == 0 { queue.push(vertex); } }
    var order: i64[>..] = [];
    var head = 0;
    while head < queue.len {
        let vertex = queue[head];
        head += 1;
        order.push(vertex);
        for edge_index in offsets[vertex]..offsets[vertex + 1] {
            let neighbor = edges[edge_index].to;
            indegree[neighbor] -= 1;
            if indegree[neighbor] == 0 { queue.push(neighbor); }
        }
    }
    if order.len != vertex_count { return false; }

    var computed_distance: i64[>..] = [];
    var computed_previous: i64[>..] = [];
    for _ in vertex_count { computed_distance.push(DAG_SP_MAX_DISTANCE); computed_previous.push(-1); }
    computed_distance[source] = 0;
    for from in order {
        if computed_distance[from] == DAG_SP_MAX_DISTANCE { continue; }
        for edge_index in offsets[from]..offsets[from + 1] {
            let edge = edges[edge_index];
            if edge.weight > 0 && computed_distance[from] > DAG_SP_MAX_DISTANCE - edge.weight { return false; }
            if edge.weight < 0 && computed_distance[from] < DAG_SP_MIN_DISTANCE - edge.weight { return false; }
            let candidate = computed_distance[from] + edge.weight;
            if candidate == DAG_SP_MAX_DISTANCE { return false; }
            if candidate >= computed_distance[edge.to] { continue; }
            computed_distance[edge.to] = candidate;
            computed_previous[edge.to] = from;
        }
    }

    while distance.len > 0 { distance.pop(); }
    while previous.len > 0 { previous.pop(); }
    for vertex in vertex_count { distance.push(computed_distance[vertex]); previous.push(computed_previous[vertex]); }
    return true;
}

fn dag_sp_bellman_ford(vertex_count: i64, offsets: i64[:], edges: DAGShortestPathEdge[:], source: i64) -> i64[>..] {
    var distance: i64[>..] = [];
    for _ in vertex_count { distance.push(DAG_SP_MAX_DISTANCE); }
    distance[source] = 0;
    for _ in vertex_count - 1 {
        var changed = false;
        for from in vertex_count {
            if distance[from] == DAG_SP_MAX_DISTANCE { continue; }
            for edge_index in offsets[from]..offsets[from + 1] {
                let edge = edges[edge_index];
                let candidate = distance[from] + edge.weight;
                if candidate < distance[edge.to] { distance[edge.to] = candidate; changed = true; }
            }
        }
        if !changed { break; }
    }
    return distance;
}

fn main() {
    let offsets: i64[>..] = [0, 2, 4, 5, 5, 6, 6];
    let edges: DAGShortestPathEdge[>..] = [
        DAGShortestPathEdge { to: 1, weight: 2 }, DAGShortestPathEdge { to: 2, weight: 5 },
        DAGShortestPathEdge { to: 2, weight: -4 }, DAGShortestPathEdge { to: 3, weight: 6 },
        DAGShortestPathEdge { to: 3, weight: 1 }, DAGShortestPathEdge { to: 5, weight: -7 },
    ];
    var distance: i64[>..] = [99];
    var previous: i64[>..] = [98, 97];
    assert(dag_shortest_paths(6, offsets, edges, 0, distance, previous));
    assert(distance.len == 6 && distance[0] == 0 && distance[1] == 2 && distance[2] == -2 && distance[3] == -1);
    assert(previous.len == 6);
    assert(distance[4] == DAG_SP_MAX_DISTANCE && distance[5] == DAG_SP_MAX_DISTANCE);
    assert(previous[3] == 2 && previous[4] == -1);

    for graph_mask in 1024 {
        var dag_offsets: i64[>..] = [0];
        var dag_edges: DAGShortestPathEdge[>..] = [];
        var edge_number = 0;
        for from in 5 {
            for to in from + 1..5 {
                if graph_mask & ((1 as! i64) << edge_number) != 0 {
                    let weight = (graph_mask * 7 + edge_number * 13) % 19 - 9;
                    dag_edges.push(DAGShortestPathEdge { to: to, weight: weight });
                }
                edge_number += 1;
            }
            dag_offsets.push(dag_edges.len);
        }
        for source in 5 {
            assert(dag_shortest_paths(5, dag_offsets, dag_edges, source, distance, previous));
            let expected = dag_sp_bellman_ford(5, dag_offsets, dag_edges, source);
            for vertex in 5 { assert(distance[vertex] == expected[vertex]); }
        }
    }

    let cycle_offsets: i64[>..] = [0, 1, 2, 3, 3];
    let cycle_edges: DAGShortestPathEdge[>..] = [
        DAGShortestPathEdge { to: 1, weight: 1 }, DAGShortestPathEdge { to: 2, weight: -1 },
        DAGShortestPathEdge { to: 1, weight: 2 },
    ];
    distance = [77];
    previous = [76];
    assert(!dag_shortest_paths(4, cycle_offsets, cycle_edges, 0, distance, previous));
    assert(distance.len == 1 && distance[0] == 77 && previous.len == 1 && previous[0] == 76);

    let overflow_offsets: i64[>..] = [0, 1, 1];
    let overflow_edges: DAGShortestPathEdge[>..] = [DAGShortestPathEdge { to: 1, weight: DAG_SP_MAX_DISTANCE }];
    assert(!dag_shortest_paths(2, overflow_offsets, overflow_edges, 0, distance, previous));
    assert(distance.len == 1 && distance[0] == 77 && previous.len == 1 && previous[0] == 76);

    let underflow_offsets: i64[>..] = [0, 1, 2, 2];
    let underflow_edges: DAGShortestPathEdge[>..] = [
        DAGShortestPathEdge { to: 1, weight: DAG_SP_MIN_DISTANCE },
        DAGShortestPathEdge { to: 2, weight: -1 },
    ];
    assert(!dag_shortest_paths(3, underflow_offsets, underflow_edges, 0, distance, previous));
    assert(distance.len == 1 && distance[0] == 77 && previous.len == 1 && previous[0] == 76);

    let path_size = 20000;
    var path_offsets: i64[>..] = [0];
    var path_edges: DAGShortestPathEdge[>..] = [];
    for vertex in path_size {
        if vertex + 1 < path_size { path_edges.push(DAGShortestPathEdge { to: vertex + 1, weight: -1 }); }
        path_offsets.push(path_edges.len);
    }
    assert(dag_shortest_paths(path_size, path_offsets, path_edges, 0, distance, previous));
    assert(distance[path_size - 1] == -(path_size - 1));
    print("Goose DAG shortest paths: ok");
}
