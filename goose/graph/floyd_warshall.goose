import std;

const FLOYD_MAX_DISTANCE = 9223372036854775807;
const FLOYD_MIN_DISTANCE = -9223372036854775808;

struct FloydEdge { from: i64, to: i64, weight: i64 }

fn floyd_add(first: i64, second: i64, result: i64&) -> bool {
    if second > 0 && first > FLOYD_MAX_DISTANCE - second { return false; }
    if second < 0 && first < FLOYD_MIN_DISTANCE - second { return false; }
    result = first + second;
    return result != FLOYD_MAX_DISTANCE;
}

// Writes the row-major all-pairs distance matrix on success in O(V^3+E) time
// and O(V^2) space. Returns false for invalid input, any negative cycle, or an
// edge/path outside the supported int64 range. The output is unchanged on failure.
fn floyd_warshall(vertex_count: i64, edges: FloydEdge[:], distances: i64[>..]&) -> bool {
    if vertex_count < 0 { return false; }
    if vertex_count == 0 {
        if edges.len != 0 { return false; }
        while distances.len > 0 { distances.pop(); }
        return true;
    }
    if vertex_count > FLOYD_MAX_DISTANCE / vertex_count { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count { return false; }
        if edge.weight == FLOYD_MAX_DISTANCE { return false; }
    }

    let matrix_length = vertex_count * vertex_count;
    var computed: i64[>..] = [];
    for _ in matrix_length { computed.push(FLOYD_MAX_DISTANCE); }
    for vertex in vertex_count { computed[vertex * vertex_count + vertex] = 0; }
    for edge in edges {
        let index = edge.from * vertex_count + edge.to;
        if edge.weight < computed[index] { computed[index] = edge.weight; }
    }
    for vertex in vertex_count {
        if computed[vertex * vertex_count + vertex] < 0 { return false; }
    }

    for via in vertex_count {
        for from in vertex_count {
            let first = computed[from * vertex_count + via];
            if first == FLOYD_MAX_DISTANCE { continue; }
            for to in vertex_count {
                let second = computed[via * vertex_count + to];
                if second == FLOYD_MAX_DISTANCE { continue; }
                var candidate = 0;
                if !floyd_add(first, second, candidate) { return false; }
                let index = from * vertex_count + to;
                if candidate < computed[index] { computed[index] = candidate; }
            }
        }
        for vertex in vertex_count {
            if computed[vertex * vertex_count + vertex] < 0 { return false; }
        }
    }

    while distances.len > 0 { distances.pop(); }
    for value in computed { distances.push(value); }
    return true;
}

fn main() {
    let edges: FloydEdge[>..] = [
        FloydEdge { from: 0, to: 1, weight: 3 },
        FloydEdge { from: 0, to: 2, weight: 10 },
        FloydEdge { from: 0, to: 2, weight: 7 },
        FloydEdge { from: 1, to: 2, weight: -2 },
        FloydEdge { from: 2, to: 3, weight: 1 },
        FloydEdge { from: 3, to: 1, weight: 4 },
    ];
    var distances: i64[>..] = [77];
    assert(floyd_warshall(5, edges, distances));
    assert(distances.len == 25);
    assert(distances[0] == 0 && distances[1] == 3 && distances[2] == 1 && distances[3] == 2);
    assert(distances[4] == FLOYD_MAX_DISTANCE);
    assert(distances[5] == FLOYD_MAX_DISTANCE && distances[6] == 0 && distances[7] == -2 && distances[8] == -1);
    assert(distances[10] == FLOYD_MAX_DISTANCE && distances[11] == 5 && distances[12] == 0 && distances[13] == 1);
    assert(distances[15] == FLOYD_MAX_DISTANCE && distances[16] == 4 && distances[17] == 2 && distances[18] == 0);
    assert(distances[20] == FLOYD_MAX_DISTANCE && distances[21] == FLOYD_MAX_DISTANCE && distances[22] == FLOYD_MAX_DISTANCE);
    assert(distances[23] == FLOYD_MAX_DISTANCE && distances[24] == 0);

    let disconnected_cycle: FloydEdge[>..] = [
        FloydEdge { from: 0, to: 1, weight: 4 },
        FloydEdge { from: 2, to: 3, weight: -2 },
        FloydEdge { from: 3, to: 2, weight: 1 },
    ];
    assert(!floyd_warshall(4, disconnected_cycle, distances));
    assert(distances.len == 25 && distances[0] == 0);
    let overflow: FloydEdge[>..] = [FloydEdge { from: 0, to: 1, weight: FLOYD_MAX_DISTANCE }];
    assert(!floyd_warshall(2, overflow, distances));
    assert(distances.len == 25 && distances[0] == 0);
    let exact_sentinel_path: FloydEdge[>..] = [
        FloydEdge { from: 0, to: 1, weight: FLOYD_MAX_DISTANCE - 1 },
        FloydEdge { from: 1, to: 2, weight: 1 },
    ];
    assert(!floyd_warshall(3, exact_sentinel_path, distances));
    assert(distances.len == 25 && distances[0] == 0);
    let negative_self_loop: FloydEdge[>..] = [FloydEdge { from: 0, to: 0, weight: -1 }];
    assert(!floyd_warshall(1, negative_self_loop, distances));
    assert(distances.len == 25 && distances[0] == 0);
    let invalid: FloydEdge[>..] = [FloydEdge { from: 0, to: 2, weight: 1 }];
    assert(!floyd_warshall(2, invalid, distances));
    assert(distances.len == 25 && distances[0] == 0);
    let empty: FloydEdge[>..] = [];
    assert(floyd_warshall(0, empty, distances));
    assert(distances.len == 0);
    print("Goose Floyd-Warshall all-pairs shortest paths: ok");
}
