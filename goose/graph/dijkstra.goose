import std;

const MAX_DISTANCE = 9223372036854775807;

struct Edge { to: i64, weight: i64 }
struct Candidate { vertex: i64, distance: i64 }

fn path_heap_push(heap: Candidate[>..]&, value: Candidate) {
    heap.push(value);
    var child = heap.len - 1;
    while child > 0 {
        let parent = (child - 1) / 2;
        if heap[child].distance >= heap[parent].distance { break; }
        swap(heap[child], heap[parent]);
        child = parent;
    }
}

fn path_heap_pop(heap: Candidate[>..]&) -> Candidate {
    assert(heap.len > 0);
    let result = heap[0];
    let last = heap.pop();
    if heap.len == 0 { return result; }
    heap[0] = last;
    var parent = 0;
    loop {
        let left = parent * 2 + 1;
        if left >= heap.len { break; }
        var best = left;
        let right = left + 1;
        if right < heap.len && heap[right].distance < heap[left].distance { best = right; }
        if heap[best].distance >= heap[parent].distance { break; }
        swap(heap[parent], heap[best]);
        parent = best;
    }
    return result;
}

fn dijkstra(vertex_count: i64, offsets: i64[:], edges: Edge[:], source: i64, distance: i64[>..]&, previous: i64[>..]&) -> bool {
    if vertex_count < 0 || source < 0 || source >= vertex_count || offsets.len != vertex_count + 1 { return false; }
    if distance.len != previous.len { return false; }
    if offsets[0] != 0 || offsets[vertex_count] != edges.len { return false; }
    for vertex in vertex_count {
        if offsets[vertex] < 0 || offsets[vertex] > offsets[vertex + 1] || offsets[vertex + 1] > edges.len { return false; }
    }
    for edge in edges {
        if edge.to < 0 || edge.to >= vertex_count || edge.weight < 0 { return false; }
    }
    for _ in distance.len { distance.pop(); previous.pop(); }
    for _ in vertex_count { distance.push(MAX_DISTANCE); previous.push(-1); }
    distance[source] = 0;
    var heap: Candidate[>..] = [];
    path_heap_push(heap, Candidate { vertex: source, distance: 0 });
    while heap.len > 0 {
        let current = path_heap_pop(heap);
        if current.distance != distance[current.vertex] { continue; }
        for edge_index in offsets[current.vertex]..offsets[current.vertex + 1] {
            let edge = edges[edge_index];
            if current.distance > MAX_DISTANCE - edge.weight { continue; }
            let candidate = current.distance + edge.weight;
            if candidate >= distance[edge.to] { continue; }
            distance[edge.to] = candidate;
            previous[edge.to] = current.vertex;
            path_heap_push(heap, Candidate { vertex: edge.to, distance: candidate });
        }
    }
    return true;
}

fn main() {
    let offsets: i64[>..] = [0, 2, 6, 8, 11, 14, 14];
    let edges: Edge[>..] = [
        Edge { to: 1, weight: 2 }, Edge { to: 3, weight: 6 },
        Edge { to: 0, weight: 2 }, Edge { to: 2, weight: 3 }, Edge { to: 3, weight: 8 }, Edge { to: 4, weight: 5 },
        Edge { to: 1, weight: 3 }, Edge { to: 4, weight: 7 },
        Edge { to: 0, weight: 6 }, Edge { to: 1, weight: 8 }, Edge { to: 4, weight: 9 },
        Edge { to: 1, weight: 5 }, Edge { to: 2, weight: 7 }, Edge { to: 3, weight: 9 },
    ];
    var distance: i64[>..] = [];
    var previous: i64[>..] = [];
    assert(dijkstra(6, offsets, edges, 0, distance, previous));
    assert(distance[0] == 0 && distance[1] == 2 && distance[2] == 5);
    assert(distance[3] == 6 && distance[4] == 7 && distance[5] == MAX_DISTANCE);
    assert(previous[4] == 1 && previous[5] == -1);
    let bad_offsets: i64[>..] = [0, 1];
    assert(!dijkstra(1, bad_offsets, [Edge { to: 0, weight: -1 }], 0, distance, previous));
    var mismatched: i64[>..] = [0];
    assert(!dijkstra(6, offsets, edges, 0, distance, mismatched));
    print("Goose Dijkstra: ok");
}
