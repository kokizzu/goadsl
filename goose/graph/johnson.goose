import std;

const MAX_DISTANCE = 9223372036854775807;
const MIN_DISTANCE = -9223372036854775808;

struct WeightedEdge { from: i64, to: i64, weight: i64 }
struct Candidate { vertex: i64, distance: i64 }

fn johnson_add(a: i64, b: i64, result: i64&) -> bool {
    if b > 0 && a > MAX_DISTANCE - b { return false; }
    if b < 0 && a < MIN_DISTANCE - b { return false; }
    result = a + b;
    return true;
}

fn johnson_subtract(a: i64, b: i64, result: i64&) -> bool {
    if b > 0 && a < MIN_DISTANCE + b { return false; }
    if b < 0 && a > MAX_DISTANCE + b { return false; }
    result = a - b;
    return true;
}

fn johnson_heap_push(heap: Candidate[>..]&, value: Candidate) {
    heap.push(value);
    var child = heap.len - 1;
    while child > 0 {
        let parent = (child - 1) / 2;
        if heap[child].distance >= heap[parent].distance { break; }
        swap(heap[child], heap[parent]);
        child = parent;
    }
}

fn johnson_heap_pop(heap: Candidate[>..]&) -> Candidate {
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

// Produces an n-by-n row-major distance matrix in O(VE+V(V+E)log E) time and
// O(V^2+E) space. Returns false for invalid endpoints, negative cycles, or
// distances outside the supported int64 range. Output changes only on success.
fn johnson(vertex_count: i64, edges: WeightedEdge[:], distances: i64[>..]&) -> bool {
    if vertex_count < 0 { return false; }
    if vertex_count == 0 {
        if edges.len != 0 { return false; }
        while distances.len > 0 { distances.pop(); }
        return true;
    }
    if vertex_count > MAX_DISTANCE / vertex_count { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count { return false; }
    }

    var potential: i64[>..] = [];
    for _ in vertex_count { potential.push(0); }
    for _ in vertex_count - 1 {
        var changed = false;
        for edge in edges {
            var candidate = 0;
            if !johnson_add(potential[edge.from], edge.weight, candidate) { return false; }
            if candidate < potential[edge.to] {
                potential[edge.to] = candidate;
                changed = true;
            }
        }
        if !changed { break; }
    }
    for edge in edges {
        var candidate = 0;
        if !johnson_add(potential[edge.from], edge.weight, candidate) { return false; }
        if candidate < potential[edge.to] { return false; }
    }

    var degree: i64[>..] = [];
    for _ in vertex_count { degree.push(0); }
    for edge in edges { degree[edge.from] += 1; }
    var offsets: i64[>..] = [0];
    for vertex in vertex_count { offsets.push(offsets[vertex] + degree[vertex]); }
    var cursor: i64[>..] = [];
    for vertex in vertex_count { cursor.push(offsets[vertex]); }
    var adjacent_to: i64[>..] = [];
    var adjacent_weight: i64[>..] = [];
    for _ in edges.len { adjacent_to.push(0); adjacent_weight.push(0); }
    for edge in edges {
        var weight = 0;
        if !johnson_add(edge.weight, potential[edge.from], weight) { return false; }
        if !johnson_subtract(weight, potential[edge.to], weight) || weight < 0 || weight == MAX_DISTANCE { return false; }
        let position = cursor[edge.from];
        adjacent_to[position] = edge.to;
        adjacent_weight[position] = weight;
        cursor[edge.from] += 1;
    }

    var all_distances: i64[>..] = [];
    for source in vertex_count {
        var reachable: bool[>..] = [];
        for _ in vertex_count { reachable.push(false); }
        reachable[source] = true;
        var queue: i64[>..] = [source];
        var queue_head = 0;
        while queue_head < queue.len {
            let vertex = queue[queue_head];
            queue_head += 1;
            for edge_index in offsets[vertex]..offsets[vertex + 1] {
                let neighbor = adjacent_to[edge_index];
                if reachable[neighbor] { continue; }
                reachable[neighbor] = true;
                queue.push(neighbor);
            }
        }

        var distance: i64[>..] = [];
        for _ in vertex_count { distance.push(MAX_DISTANCE); }
        distance[source] = 0;
        var heap: Candidate[>..] = [];
        johnson_heap_push(heap, Candidate { vertex: source, distance: 0 });
        while heap.len > 0 {
            let current = johnson_heap_pop(heap);
            if current.distance != distance[current.vertex] { continue; }
            for edge_index in offsets[current.vertex]..offsets[current.vertex + 1] {
                let neighbor = adjacent_to[edge_index];
                let weight = adjacent_weight[edge_index];
                if current.distance > MAX_DISTANCE - weight { continue; }
                let candidate = current.distance + weight;
                if candidate >= distance[neighbor] { continue; }
                distance[neighbor] = candidate;
                johnson_heap_push(heap, Candidate { vertex: neighbor, distance: candidate });
            }
        }

        for target in vertex_count {
            if !reachable[target] { all_distances.push(MAX_DISTANCE); continue; }
            if distance[target] == MAX_DISTANCE { return false; }
            var original = 0;
            if !johnson_subtract(distance[target], potential[source], original) { return false; }
            if !johnson_add(original, potential[target], original) || original == MAX_DISTANCE { return false; }
            all_distances.push(original);
        }
    }

    while distances.len > 0 { distances.pop(); }
    for value in all_distances { distances.push(value); }
    return true;
}

fn main() {
    let edges: WeightedEdge[>..] = [
        WeightedEdge { from: 0, to: 1, weight: -2 },
        WeightedEdge { from: 0, to: 2, weight: 4 },
        WeightedEdge { from: 1, to: 2, weight: 3 },
        WeightedEdge { from: 1, to: 3, weight: 2 },
        WeightedEdge { from: 2, to: 3, weight: -1 },
        WeightedEdge { from: 3, to: 1, weight: 5 },
    ];
    var distances: i64[>..] = [77];
    assert(johnson(4, edges, distances));
    assert(distances.len == 16);
    assert(distances[0] == 0 && distances[1] == -2 && distances[2] == 1 && distances[3] == 0);
    assert(distances[4] == MAX_DISTANCE && distances[5] == 0 && distances[6] == 3 && distances[7] == 2);
    assert(distances[8] == MAX_DISTANCE && distances[9] == 4 && distances[10] == 0 && distances[11] == -1);
    assert(distances[12] == MAX_DISTANCE && distances[13] == 5 && distances[14] == 8 && distances[15] == 0);

    let negative_cycle: WeightedEdge[>..] = [
        WeightedEdge { from: 0, to: 1, weight: 1 },
        WeightedEdge { from: 1, to: 2, weight: -3 },
        WeightedEdge { from: 2, to: 1, weight: 1 },
    ];
    assert(!johnson(3, negative_cycle, distances));
    assert(distances.len == 16 && distances[0] == 0);
    let overflow: WeightedEdge[>..] = [WeightedEdge { from: 0, to: 1, weight: MAX_DISTANCE }];
    assert(!johnson(2, overflow, distances));
    assert(distances.len == 16 && distances[0] == 0);
    print("Goose Johnson all-pairs shortest paths: ok");
}
