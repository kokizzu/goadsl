import std;

const ALT_MAX_DISTANCE: i64 = 9223372036854775807;

struct ALTInputEdge { from: i64, to: i64, weight: i64 }
struct ALTArc { from: i64, to: i64, weight: i64, forward_next: i64, reverse_next: i64 }
struct ALTCandidate { vertex: i64, distance: i64, estimate: i64 }

root struct LandmarkIndex {
    vertex_count: i64 = 0,
    landmark_count: i64 = 0,
    arcs: ALTArc[>..] = [],
    forward_head: i64[>..] = [],
    reverse_head: i64[>..] = [],
    landmarks: i64[>..] = [],
    from_landmark: i64[>..] = [],
    to_landmark: i64[>..] = [],
}

fn alt_add(left: i64, right: i64, result: i64&) -> bool {
    if left < 0 || right < 0 || left > ALT_MAX_DISTANCE - right { return false; }
    result = left + right;
    return result < ALT_MAX_DISTANCE;
}

fn alt_candidate_less(left: ALTCandidate, right: ALTCandidate) -> bool {
    if left.estimate != right.estimate { return left.estimate < right.estimate; }
    if left.distance != right.distance { return left.distance < right.distance; }
    return left.vertex < right.vertex;
}

fn alt_heap_push(heap: ALTCandidate[>..]&, value: ALTCandidate) {
    heap.push(value);
    var child = heap.len - 1;
    while child > 0 {
        let parent = (child - 1) / 2;
        if !alt_candidate_less(heap[child], heap[parent]) { break; }
        swap(heap[child], heap[parent]);
        child = parent;
    }
}

fn alt_heap_pop(heap: ALTCandidate[>..]&) -> ALTCandidate {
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
        if right < heap.len && alt_candidate_less(heap[right], heap[left]) { best = right; }
        if !alt_candidate_less(heap[best], heap[parent]) { break; }
        swap(heap[parent], heap[best]);
        parent = best;
    }
    return result;
}

fn alt_dijkstra(index: LandmarkIndex&, source: i64, reverse: bool, distance: i64[>..]&) {
    while distance.len > 0 { distance.pop(); }
    for _ in index.vertex_count { distance.push(ALT_MAX_DISTANCE); }
    distance[source] = 0;
    var heap: ALTCandidate[>..] = [];
    alt_heap_push(heap, ALTCandidate { vertex: source, distance: 0, estimate: 0 });
    while heap.len > 0 {
        let current = alt_heap_pop(heap);
        if current.distance != distance[current.vertex] { continue; }
        var arc_id = index.forward_head[current.vertex];
        if reverse { arc_id = index.reverse_head[current.vertex]; }
        while arc_id >= 0 {
            let arc = index.arcs[arc_id];
            var neighbor = arc.to;
            if reverse { neighbor = arc.from; }
            var candidate: i64 = 0;
            if alt_add(current.distance, arc.weight, candidate) && candidate < distance[neighbor] {
                distance[neighbor] = candidate;
                alt_heap_push(heap, ALTCandidate { vertex: neighbor, distance: candidate, estimate: candidate });
            }
            if reverse { arc_id = arc.reverse_next; }
            else { arc_id = arc.forward_next; }
        }
    }
}

// Precomputes directed landmark distances. Duplicate landmarks are ignored in
// first-seen order; an empty landmark slice gives a zero-heuristic A* index.
// Returns false for invalid endpoints, landmarks, or negative weights.
fn landmark_index_init(index: LandmarkIndex&, vertex_count: i64, edges: ALTInputEdge[:], landmarks: i64[:]) -> bool {
    if vertex_count < 0 { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count || edge.weight < 0 { return false; }
    }
    for landmark in landmarks { if landmark < 0 || landmark >= vertex_count { return false; } }

    index.vertex_count = vertex_count;
    index.landmark_count = 0;
    index.arcs = [];
    index.forward_head = [];
    index.reverse_head = [];
    index.landmarks = [];
    index.from_landmark = [];
    index.to_landmark = [];
    var seen: bool[>..] = [];
    for _ in vertex_count { index.forward_head.push(-1); index.reverse_head.push(-1); seen.push(false); }
    for edge in edges {
        index.arcs.push(ALTArc {
            from: edge.from, to: edge.to, weight: edge.weight,
            forward_next: index.forward_head[edge.from], reverse_next: index.reverse_head[edge.to],
        });
        let id = index.arcs.len - 1;
        index.forward_head[edge.from] = id;
        index.reverse_head[edge.to] = id;
    }
    for landmark in landmarks {
        if seen[landmark] { continue; }
        seen[landmark] = true;
        index.landmarks.push(landmark);
        index.landmark_count += 1;
        var from_distance: i64[>..] = [];
        var to_distance: i64[>..] = [];
        alt_dijkstra(index, landmark, false, from_distance);
        alt_dijkstra(index, landmark, true, to_distance);
        for vertex in vertex_count {
            index.from_landmark.push(from_distance[vertex]);
            index.to_landmark.push(to_distance[vertex]);
        }
    }
    return true;
}

fn alt_heuristic(index: LandmarkIndex&, vertex: i64, target: i64) -> i64 {
    var best: i64 = 0;
    for landmark in index.landmark_count {
        let base = landmark * index.vertex_count;
        let landmark_to_target = index.from_landmark[base + target];
        let landmark_to_vertex = index.from_landmark[base + vertex];
        if landmark_to_target != ALT_MAX_DISTANCE && landmark_to_vertex != ALT_MAX_DISTANCE && landmark_to_target > landmark_to_vertex {
            best = max(best, landmark_to_target - landmark_to_vertex);
        }
        let vertex_to_landmark = index.to_landmark[base + vertex];
        let target_to_landmark = index.to_landmark[base + target];
        if vertex_to_landmark != ALT_MAX_DISTANCE && target_to_landmark != ALT_MAX_DISTANCE && vertex_to_landmark > target_to_landmark {
            best = max(best, vertex_to_landmark - target_to_landmark);
        }
    }
    return best;
}

fn alt_search(index: LandmarkIndex&, source: i64, target: i64, track_path: bool, path: i64[>..]&, distance_out: i64&) -> bool {
    if source < 0 || source >= index.vertex_count || target < 0 || target >= index.vertex_count { return false; }
    if source == target {
        if track_path { while path.len > 0 { path.pop(); } path.push(source); }
        distance_out = 0;
        return true;
    }
    var distance: i64[>..] = [];
    var parent: i64[>..] = [];
    for _ in index.vertex_count { distance.push(ALT_MAX_DISTANCE); if track_path { parent.push(-1); } }
    distance[source] = 0;
    let initial_estimate = alt_heuristic(index, source, target);
    var heap: ALTCandidate[>..] = [];
    alt_heap_push(heap, ALTCandidate { vertex: source, distance: 0, estimate: initial_estimate });
    while heap.len > 0 {
        let current = alt_heap_pop(heap);
        if current.distance != distance[current.vertex] { continue; }
        if current.vertex == target {
            if track_path {
                var computed_path: i64[>..] = [];
                var vertex = target;
                var steps: i64 = 0;
                loop {
                    if vertex < 0 || vertex >= index.vertex_count { return false; }
                    computed_path.push(vertex);
                    if vertex == source { break; }
                    vertex = parent[vertex];
                    steps += 1;
                    if steps > index.vertex_count { return false; }
                }
                while path.len > 0 { path.pop(); }
                while computed_path.len > 0 { path.push(computed_path.pop()); }
            }
            distance_out = current.distance;
            return true;
        }
        var arc_id = index.forward_head[current.vertex];
        while arc_id >= 0 {
            let arc = index.arcs[arc_id];
            var candidate: i64 = 0;
            if alt_add(current.distance, arc.weight, candidate) && candidate < distance[arc.to] {
                var estimate: i64 = 0;
                if alt_add(candidate, alt_heuristic(index, arc.to, target), estimate) {
                    distance[arc.to] = candidate;
                    if track_path { parent[arc.to] = current.vertex; }
                    alt_heap_push(heap, ALTCandidate { vertex: arc.to, distance: candidate, estimate: estimate });
                }
            }
            arc_id = arc.forward_next;
        }
    }
    return false;
}

fn landmark_astar_distance(index: LandmarkIndex&, source: i64, target: i64, distance: i64&) -> bool {
    var path: i64[>..] = [];
    var result: i64 = 0;
    if !alt_search(index, source, target, false, path, result) { return false; }
    distance = result;
    return true;
}

fn landmark_astar_query(index: LandmarkIndex&, source: i64, target: i64, path: i64[>..]&, distance: i64&) -> bool {
    return alt_search(index, source, target, true, path, distance);
}

fn alt_reference_distance(vertex_count: i64, edges: ALTInputEdge[:], source: i64, target: i64) -> i64 {
    var distance: i64[>..] = [];
    var settled: bool[>..] = [];
    for _ in vertex_count { distance.push(ALT_MAX_DISTANCE); settled.push(false); }
    distance[source] = 0;
    for _ in vertex_count {
        var current: i64 = -1;
        for vertex in vertex_count {
            if settled[vertex] || distance[vertex] == ALT_MAX_DISTANCE { continue; }
            if current < 0 || distance[vertex] < distance[current] { current = vertex; }
        }
        if current < 0 { break; }
        if current == target { return distance[current]; }
        settled[current] = true;
        for edge in edges {
            if edge.from != current { continue; }
            var candidate: i64 = 0;
            if alt_add(distance[current], edge.weight, candidate) && candidate < distance[edge.to] { distance[edge.to] = candidate; }
        }
    }
    return distance[target];
}

fn alt_assert_matches(vertex_count: i64, edges: ALTInputEdge[:], landmarks: i64[:]) {
    var index = LandmarkIndex {};
    assert(landmark_index_init(index, vertex_count, edges, landmarks));
    for source in vertex_count {
        for target in vertex_count {
            let want = alt_reference_distance(vertex_count, edges, source, target);
            var path: i64[>..] = [];
            var got: i64 = -1;
            let ok = landmark_astar_query(index, source, target, path, got);
            if want == ALT_MAX_DISTANCE { assert(!ok); continue; }
            assert(ok && got == want && path.len > 0 && path[0] == source && path[path.len - 1] == target);
            var total: i64 = 0;
            for position in 1..path.len {
                var edge_weight = ALT_MAX_DISTANCE;
                for edge in edges {
                    if edge.from == path[position - 1] && edge.to == path[position] && edge.weight < edge_weight { edge_weight = edge.weight; }
                }
                assert(edge_weight < ALT_MAX_DISTANCE);
                total += edge_weight;
            }
            assert(total == want);
        }
    }
}

fn main() {
    let fixture: ALTInputEdge[>..] = [
        ALTInputEdge { from: 0, to: 1, weight: 4 },
        ALTInputEdge { from: 0, to: 2, weight: 1 },
        ALTInputEdge { from: 2, to: 1, weight: 0 },
        ALTInputEdge { from: 1, to: 3, weight: 2 },
        ALTInputEdge { from: 2, to: 3, weight: 8 },
        ALTInputEdge { from: 3, to: 4, weight: 0 },
        ALTInputEdge { from: 4, to: 5, weight: 1 },
        ALTInputEdge { from: 5, to: 4, weight: 3 },
    ];
    let landmarks: i64[>..] = [0, 4, 6, 4];
    alt_assert_matches(7, fixture, landmarks);
    var index = LandmarkIndex {};
    assert(landmark_index_init(index, 7, fixture, landmarks) && index.landmark_count == 3);
    var path: i64[>..] = [];
    var distance: i64 = -1;
    assert(landmark_astar_query(index, 0, 5, path, distance));
    assert(distance == 4 && path.len == 6);
    assert(landmark_astar_query(index, 5, 5, path, distance) && distance == 0 && path.len == 1 && path[0] == 5);
    assert(!landmark_astar_query(index, 0, 6, path, distance));
    assert(!landmark_index_init(index, 2, [ALTInputEdge { from: 0, to: 1, weight: -1 }], []));
    assert(!landmark_index_init(index, 2, [], [2]));

    for trial in 24 {
        let vertex_count = 4 + trial % 8;
        var edges: ALTInputEdge[>..] = [];
        for from in vertex_count {
            for to in vertex_count {
                if from == to || (from * 17 + to * 31 + trial * 13) % 7 >= 2 { continue; }
                edges.push(ALTInputEdge { from: from, to: to, weight: (from * 7 + to * 11 + trial * 3) % 29 });
            }
        }
        let random_landmarks: i64[>..] = [0, vertex_count / 2, vertex_count - 1];
        alt_assert_matches(vertex_count, edges, random_landmarks);
    }
    print("Goose landmark A* (ALT): ok");
}
