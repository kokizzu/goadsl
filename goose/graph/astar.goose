import std;

const ASTAR_MAX_DISTANCE = 9223372036854775807;

struct AStarEdge { to: i64, weight: i64 }
struct AStarCandidate { vertex: i64, distance: i64, estimate: i64 }

fn astar_less(first: AStarCandidate, second: AStarCandidate) -> bool {
    if first.estimate != second.estimate { return first.estimate < second.estimate; }
    if first.distance != second.distance { return first.distance < second.distance; }
    return first.vertex < second.vertex;
}

fn astar_heap_push(heap: AStarCandidate[>..]&, value: AStarCandidate) {
    heap.push(value);
    var child = heap.len - 1;
    while child > 0 {
        let parent = (child - 1) / 2;
        if !astar_less(heap[child], heap[parent]) { break; }
        swap(heap[child], heap[parent]);
        child = parent;
    }
}

fn astar_heap_pop(heap: AStarCandidate[>..]&) -> AStarCandidate {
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
        if right < heap.len && astar_less(heap[right], heap[left]) { best = right; }
        if !astar_less(heap[best], heap[parent]) { break; }
        swap(heap[parent], heap[best]);
        parent = best;
    }
    return result;
}

// Finds a minimum-cost route using nonnegative edge weights and a nonnegative,
// admissible heuristic that is zero at the target. Inconsistent admissible
// heuristics are supported by re-opening vertices. Returns false for invalid
// CSR input or when no route below the reserved MaxInt64 sentinel reaches the
// target. Outputs change only on success; heuristic admissibility is caller-owned.
fn a_star(vertex_count: i64, offsets: i64[:], edges: AStarEdge[:], source: i64, target: i64, heuristic: i64[:], path: i64[>..]&, total_cost: i64&) -> bool {
    if vertex_count <= 0 || source < 0 || source >= vertex_count || target < 0 || target >= vertex_count { return false; }
    if offsets.len != vertex_count + 1 || heuristic.len != vertex_count { return false; }
    if offsets[0] != 0 || offsets[vertex_count] != edges.len || heuristic[target] != 0 { return false; }
    for vertex in vertex_count {
        if offsets[vertex] < 0 || offsets[vertex] > offsets[vertex + 1] || offsets[vertex + 1] > edges.len { return false; }
        if heuristic[vertex] < 0 { return false; }
    }
    for edge in edges {
        if edge.to < 0 || edge.to >= vertex_count || edge.weight < 0 { return false; }
    }
    if source == target {
        while path.len > 0 { path.pop(); }
        path.push(source);
        total_cost = 0;
        return true;
    }

    var distance: i64[>..] = [];
    var previous: i64[>..] = [];
    for _ in vertex_count { distance.push(ASTAR_MAX_DISTANCE); previous.push(-1); }
    distance[source] = 0;
    var heap: AStarCandidate[>..] = [];
    astar_heap_push(heap, AStarCandidate { vertex: source, distance: 0, estimate: heuristic[source] });
    while heap.len > 0 {
        let current = astar_heap_pop(heap);
        if current.distance != distance[current.vertex] { continue; }
        if current.vertex == target {
            var reversed_path: i64[>..] = [];
            var vertex = target;
            var steps: i64 = 0;
            loop {
                if vertex < 0 || vertex >= vertex_count { return false; }
                reversed_path.push(vertex);
                if vertex == source { break; }
                vertex = previous[vertex];
                steps += 1;
                if steps > vertex_count { return false; }
            }
            var computed_path: i64[>..] = [];
            var offset: i64 = 0;
            while offset < reversed_path.len {
                computed_path.push(reversed_path[reversed_path.len - 1 - offset]);
                offset += 1;
            }
            while path.len > 0 { path.pop(); }
            for item in computed_path { path.push(item); }
            total_cost = current.distance;
            return true;
        }
        for edge_index in offsets[current.vertex]..offsets[current.vertex + 1] {
            let edge = edges[edge_index];
            if current.distance > ASTAR_MAX_DISTANCE - edge.weight { continue; }
            let candidate_distance = current.distance + edge.weight;
            if candidate_distance == ASTAR_MAX_DISTANCE || candidate_distance >= distance[edge.to] { continue; }
            if heuristic[edge.to] > ASTAR_MAX_DISTANCE - candidate_distance { continue; }
            let estimate = candidate_distance + heuristic[edge.to];
            distance[edge.to] = candidate_distance;
            previous[edge.to] = current.vertex;
            astar_heap_push(heap, AStarCandidate { vertex: edge.to, distance: candidate_distance, estimate: estimate });
        }
    }
    return false;
}

fn main() {
    let offsets: i64[>..] = [0, 2, 3, 5, 5];
    let edges: AStarEdge[>..] = [
        AStarEdge { to: 1, weight: 2 }, AStarEdge { to: 2, weight: 1 },
        AStarEdge { to: 3, weight: 2 },
        AStarEdge { to: 1, weight: 0 }, AStarEdge { to: 3, weight: 100 },
    ];
    let heuristic: i64[>..] = [0, 0, 2, 0];
    var path: i64[>..] = [77];
    var cost: i64 = -77;
    assert(a_star(4, offsets, edges, 0, 3, heuristic, path, cost));
    assert(path.len == 4 && path[0] == 0 && path[1] == 2 && path[2] == 1 && path[3] == 3 && cost == 3);

    let unreachable_offsets: i64[>..] = [0, 0, 0];
    let no_edges: AStarEdge[>..] = [];
    let zero_heuristic: i64[>..] = [0, 0];
    assert(!a_star(2, unreachable_offsets, no_edges, 0, 1, zero_heuristic, path, cost));
    assert(path.len == 4 && path[0] == 0 && cost == 3);
    let invalid_heuristic: i64[>..] = [1, 1];
    assert(!a_star(2, unreachable_offsets, no_edges, 0, 1, invalid_heuristic, path, cost));
    assert(path.len == 4 && path[0] == 0 && cost == 3);
    print("Goose A* goal-directed shortest path: ok");
}
