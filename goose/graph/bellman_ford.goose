import std;

const MAX_DISTANCE = 9223372036854775807;
const MIN_DISTANCE = -9223372036854775808;

struct Edge { to: i64, weight: i64 }

// Returns false for invalid CSR input, a reachable negative cycle, or an
// attempted relaxation outside the supported int64 range. Output vectors
// change only on success.
fn bellman_ford(vertex_count: i64, offsets: i64[:], edges: Edge[:], source: i64, distance: i64[>..]&, previous: i64[>..]&) -> bool {
    if vertex_count < 0 || source < 0 || source >= vertex_count || offsets.len != vertex_count + 1 { return false; }
    if offsets[0] != 0 || offsets[vertex_count] != edges.len { return false; }
    for vertex in vertex_count {
        if offsets[vertex] < 0 || offsets[vertex] > offsets[vertex + 1] || offsets[vertex + 1] > edges.len { return false; }
    }
    for edge in edges {
        if edge.to < 0 || edge.to >= vertex_count { return false; }
    }

    var computed_distance: i64[>..] = [];
    var computed_previous: i64[>..] = [];
    for _ in vertex_count { computed_distance.push(MAX_DISTANCE); computed_previous.push(-1); }
    computed_distance[source] = 0;

    for _ in vertex_count - 1 {
        var changed = false;
        for from in vertex_count {
            if computed_distance[from] == MAX_DISTANCE { continue; }
            for edge_index in offsets[from]..offsets[from + 1] {
                let edge = edges[edge_index];
                if edge.weight > 0 && computed_distance[from] > MAX_DISTANCE - edge.weight { return false; }
                if edge.weight < 0 && computed_distance[from] < MIN_DISTANCE - edge.weight { return false; }
                let candidate = computed_distance[from] + edge.weight;
                if candidate == MAX_DISTANCE { return false; }
                if candidate >= computed_distance[edge.to] { continue; }
                computed_distance[edge.to] = candidate;
                computed_previous[edge.to] = from;
                changed = true;
            }
        }
        if !changed { break; }
    }

    for from in vertex_count {
        if computed_distance[from] == MAX_DISTANCE { continue; }
        for edge_index in offsets[from]..offsets[from + 1] {
            let edge = edges[edge_index];
            if edge.weight > 0 && computed_distance[from] > MAX_DISTANCE - edge.weight { return false; }
            if edge.weight < 0 && computed_distance[from] < MIN_DISTANCE - edge.weight { return false; }
            let candidate = computed_distance[from] + edge.weight;
            if candidate == MAX_DISTANCE { return false; }
            if candidate < computed_distance[edge.to] { return false; }
        }
    }

    while distance.len > 0 { distance.pop(); }
    while previous.len > 0 { previous.pop(); }
    for vertex in vertex_count { distance.push(computed_distance[vertex]); previous.push(computed_previous[vertex]); }
    return true;
}

fn main() {
    let offsets: i64[>..] = [0, 2, 4, 5, 5, 6, 7];
    let edges: Edge[>..] = [
        Edge { to: 1, weight: 4 }, Edge { to: 2, weight: 5 },
        Edge { to: 2, weight: -2 }, Edge { to: 3, weight: 4 },
        Edge { to: 3, weight: 3 }, Edge { to: 5, weight: -7 }, Edge { to: 4, weight: 2 },
    ];
    var distance: i64[>..] = [99];
    var previous: i64[>..] = [88];
    assert(bellman_ford(6, offsets, edges, 0, distance, previous));
    assert(distance.len == 6 && previous.len == 6);
    assert(distance[0] == 0 && distance[1] == 4 && distance[2] == 2 && distance[3] == 5);
    assert(distance[4] == MAX_DISTANCE && distance[5] == MAX_DISTANCE);
    assert(previous[3] == 2 && previous[4] == -1);

    let cycle_offsets: i64[>..] = [0, 1, 2, 3, 4, 5];
    let cycle_edges: Edge[>..] = [
        Edge { to: 1, weight: 2 }, Edge { to: 2, weight: -3 }, Edge { to: 1, weight: 1 },
        Edge { to: 4, weight: -2 }, Edge { to: 3, weight: 1 },
    ];
    assert(!bellman_ford(5, cycle_offsets, cycle_edges, 0, distance, previous));
    assert(distance.len == 6 && distance[0] == 0);
    let disconnected_offsets: i64[>..] = [0, 1, 1, 2, 3];
    let disconnected_edges: Edge[>..] = [
        Edge { to: 1, weight: 5 }, Edge { to: 3, weight: -2 }, Edge { to: 2, weight: 1 },
    ];
    assert(bellman_ford(4, disconnected_offsets, disconnected_edges, 0, distance, previous));
    assert(distance[0] == 0 && distance[1] == 5);
    assert(distance[2] == MAX_DISTANCE && distance[3] == MAX_DISTANCE);

    let overflow_offsets: i64[>..] = [0, 1, 1];
    let overflow_edges: Edge[>..] = [Edge { to: 1, weight: MAX_DISTANCE }];
    var preserved_distance: i64[>..] = [42];
    var preserved_previous: i64[>..] = [43];
    assert(!bellman_ford(2, overflow_offsets, overflow_edges, 0, preserved_distance, preserved_previous));
    assert(preserved_distance.len == 1 && preserved_distance[0] == 42);
    assert(preserved_previous.len == 1 && preserved_previous[0] == 43);
    print("Goose Bellman-Ford: ok");
}
