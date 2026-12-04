import std;

const YEN_MAX_DISTANCE: i64 = 9223372036854775807;

struct YenInputEdge { from: i64, to: i64, weight: i64 }
struct YenArc { to: i64, weight: i64, next: i64 }
struct YenCandidate { vertex: i64, distance: i64 }
struct YenPath { offset: i64, length: i64, distance: i64 }

root struct YenGraph {
    vertex_count: i64 = 0,
    head: i64[>..] = [],
    arcs: YenArc[>..] = [],
}

fn yen_graph_init(graph: YenGraph&, vertex_count: i64, edges: YenInputEdge[:]) -> bool {
    if vertex_count < 0 { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count || edge.weight < 0 { return false; }
    }
    graph.vertex_count = vertex_count;
    graph.head = [];
    graph.arcs = [];
    for _ in vertex_count { graph.head.push(-1); }
    for edge in edges {
        graph.arcs.push(YenArc { to: edge.to, weight: edge.weight, next: graph.head[edge.from] });
        graph.head[edge.from] = graph.arcs.len - 1;
    }
    return true;
}

fn yen_candidate_less(left: YenCandidate, right: YenCandidate) -> bool {
    if left.distance != right.distance { return left.distance < right.distance; }
    return left.vertex < right.vertex;
}

fn yen_candidate_heap_push(heap: YenCandidate[>..]&, value: YenCandidate) {
    heap.push(value);
    var child = heap.len - 1;
    while child > 0 {
        let parent = (child - 1) / 2;
        if !yen_candidate_less(heap[child], heap[parent]) { break; }
        swap(heap[child], heap[parent]);
        child = parent;
    }
}

fn yen_candidate_heap_pop(heap: YenCandidate[>..]&) -> YenCandidate {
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
        if right < heap.len && yen_candidate_less(heap[right], heap[left]) { best = right; }
        if !yen_candidate_less(heap[best], heap[parent]) { break; }
        swap(heap[parent], heap[best]);
        parent = best;
    }
    return result;
}

fn yen_shortest_path(graph: YenGraph&, source: i64, target: i64, blocked_vertices: bool[:], blocked_next: bool[:], blocked_from: i64, path: i64[>..]&, distance_out: i64&) -> bool {
    while path.len > 0 { path.pop(); }
    if source < 0 || source >= graph.vertex_count || target < 0 || target >= graph.vertex_count || blocked_vertices.len != graph.vertex_count || blocked_next.len != graph.vertex_count { return false; }
    if source == target {
        path.push(source);
        distance_out = 0;
        return true;
    }
    var distance: i64[>..] = [];
    var previous: i64[>..] = [];
    for _ in graph.vertex_count { distance.push(YEN_MAX_DISTANCE); previous.push(-1); }
    distance[source] = 0;
    var heap: YenCandidate[>..] = [];
    yen_candidate_heap_push(heap, YenCandidate { vertex: source, distance: 0 });
    while heap.len > 0 {
        let current = yen_candidate_heap_pop(heap);
        if current.distance != distance[current.vertex] { continue; }
        if current.vertex == target {
            var reverse: i64[>..] = [];
            var vertex = target;
            var steps: i64 = 0;
            while vertex != source {
                if vertex < 0 || vertex >= graph.vertex_count || previous[vertex] < 0 { return false; }
                reverse.push(vertex);
                vertex = previous[vertex];
                steps += 1;
                if steps > graph.vertex_count { return false; }
            }
            path.push(source);
            while reverse.len > 0 { path.push(reverse.pop()); }
            distance_out = current.distance;
            return true;
        }
        var arc_id = graph.head[current.vertex];
        while arc_id >= 0 {
            let arc = graph.arcs[arc_id];
            if blocked_vertices[arc.to] || (current.vertex == blocked_from && blocked_next[arc.to]) {
                arc_id = arc.next;
                continue;
            }
            if current.distance <= YEN_MAX_DISTANCE - arc.weight {
                let candidate = current.distance + arc.weight;
                if candidate < distance[arc.to] {
                    distance[arc.to] = candidate;
                    previous[arc.to] = current.vertex;
                    yen_candidate_heap_push(heap, YenCandidate { vertex: arc.to, distance: candidate });
                }
            }
            arc_id = arc.next;
        }
    }
    return false;
}

fn yen_minimum_edge_weight(graph: YenGraph&, from: i64, to: i64) -> i64 {
    var best = YEN_MAX_DISTANCE;
    var arc_id = graph.head[from];
    while arc_id >= 0 {
        let arc = graph.arcs[arc_id];
        if arc.to == to && arc.weight < best { best = arc.weight; }
        arc_id = arc.next;
    }
    return best;
}

fn yen_root_distance(graph: YenGraph&, root: i64[:], distance_out: i64&) -> bool {
    var distance: i64 = 0;
    for index in 1..root.len {
        let weight = yen_minimum_edge_weight(graph, root[index - 1], root[index]);
        if weight == YEN_MAX_DISTANCE || distance > YEN_MAX_DISTANCE - weight { return false; }
        distance += weight;
    }
    distance_out = distance;
    return true;
}

fn yen_path_less(left_id: i64, right_id: i64, paths: YenPath[:], vertices: i64[:]) -> bool {
    let left = paths[left_id];
    let right = paths[right_id];
    if left.distance != right.distance { return left.distance < right.distance; }
    let limit = min(left.length, right.length);
    for index in limit {
        let left_vertex = vertices[left.offset + index];
        let right_vertex = vertices[right.offset + index];
        if left_vertex != right_vertex { return left_vertex < right_vertex; }
    }
    return left.length < right.length;
}

fn yen_path_heap_push(heap: i64[>..]&, value: i64, paths: YenPath[:], vertices: i64[:]) {
    heap.push(value);
    var child = heap.len - 1;
    while child > 0 {
        let parent = (child - 1) / 2;
        if !yen_path_less(heap[child], heap[parent], paths, vertices) { break; }
        swap(heap[child], heap[parent]);
        child = parent;
    }
}

fn yen_path_heap_pop(heap: i64[>..]&, paths: YenPath[:], vertices: i64[:]) -> i64 {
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
        if right < heap.len && yen_path_less(heap[right], heap[left], paths, vertices) { best = right; }
        if !yen_path_less(heap[best], heap[parent], paths, vertices) { break; }
        swap(heap[parent], heap[best]);
        parent = best;
    }
    return result;
}

fn yen_has_prefix(paths: YenPath[:], vertices: i64[:], path_id: i64, prefix: i64[:]) -> bool {
    let path = paths[path_id];
    if path.length < prefix.len { return false; }
    for index in prefix.len {
        if vertices[path.offset + index] != prefix[index] { return false; }
    }
    return true;
}

fn yen_path_hash(candidate: i64[:]) -> u64 {
    var hash: u64 = 14695981039346656037;
    for vertex in candidate {
        hash ^= vertex as u64;
        hash = (hash << 13) | (hash >> 51);
        hash ^= hash >> 7;
    }
    hash ^= candidate.len as u64;
    return hash;
}

fn yen_hash_slot_insert(slots: i64[>..]&, hash: u64, path_id: i64) {
    var slot = (hash % (slots.len as u64)) as i64;
    while slots[slot] != 0 { slot = (slot + 1) % slots.len; }
    slots[slot] = path_id + 1;
}

fn yen_hash_index_grow(slots: i64[>..]&, path_hashes: u64[:]) {
    var expanded: i64[>..] = [];
    let capacity = max(16, slots.len * 2);
    for _ in capacity { expanded.push(0); }
    for path_id in path_hashes.len { yen_hash_slot_insert(expanded, path_hashes[path_id], path_id); }
    slots = copy(expanded);
}

fn yen_hash_contains_candidate(slots: i64[:], path_hashes: u64[:], paths: YenPath[:], vertices: i64[:], candidate: i64[:], hash: u64) -> bool {
    var slot = (hash % (slots.len as u64)) as i64;
    loop {
        let stored = slots[slot];
        if stored == 0 { return false; }
        let path_id = stored - 1;
        let path = paths[path_id];
        if path_hashes[path_id] == hash && path.length == candidate.len {
            var same = true;
            for index in candidate.len {
                if vertices[path.offset + index] != candidate[index] { same = false; break; }
            }
            if same { return true; }
        }
        slot = (slot + 1) % slots.len;
    }
}

fn yen_store_path(paths: YenPath[>..]&, vertices: i64[>..]&, candidate: i64[:], distance: i64) -> i64 {
    let offset = vertices.len;
    for vertex in candidate { vertices.push(vertex); }
    paths.push(YenPath { offset: offset, length: candidate.len, distance: distance });
    return paths.len - 1;
}

// Returns up to k distinct minimum-cost loopless vertex paths in nondecreasing
// cost order. Parallel arcs use their minimum weight and self-loops are ignored
// naturally. Equal-cost order is deterministic but unspecified. Callers own the
// returned path records and flat vertex buffer.
fn yen_k_shortest_loopless_paths(graph: YenGraph&, source: i64, target: i64, k: i64, result_paths: YenPath[>..]&, result_vertices: i64[>..]&) -> bool {
    while result_paths.len > 0 { result_paths.pop(); }
    while result_vertices.len > 0 { result_vertices.pop(); }
    if k < 0 || source < 0 || source >= graph.vertex_count || target < 0 || target >= graph.vertex_count { return false; }
    if k == 0 { return true; }

    var all_paths: YenPath[>..] = [];
    var all_vertices: i64[>..] = [];
    var path_hashes: u64[>..] = [];
    var hash_slots: i64[>..] = [];
    for _ in 16 { hash_slots.push(0); }
    var accepted: i64[>..] = [];
    var candidate_heap: i64[>..] = [];
    var clear_blocked: bool[>..] = [];
    var no_blocked_next: bool[>..] = [];
    for _ in graph.vertex_count { clear_blocked.push(false); no_blocked_next.push(false); }
    var first: i64[>..] = [];
    var first_distance: i64 = 0;
    if !yen_shortest_path(graph, source, target, clear_blocked, no_blocked_next, -1, first, first_distance) { return true; }
    let first_id = yen_store_path(all_paths, all_vertices, first, first_distance);
    path_hashes.push(yen_path_hash(first));
    yen_hash_slot_insert(hash_slots, path_hashes[0], first_id);
    accepted.push(first_id);
    var root: i64[>..] = [];
    var spur_path: i64[>..] = [];
    var candidate_vertices: i64[>..] = [];
    var blocked_vertices: bool[>..] = [];
    var blocked_next: bool[>..] = [];
    for _ in graph.vertex_count { blocked_vertices.push(false); blocked_next.push(false); }

    while accepted.len < k {
        let previous_id = accepted[accepted.len - 1];
        let previous = all_paths[previous_id];
        for spur_index in 0..(previous.length - 1) {
            while root.len > 0 { root.pop(); }
            for index in spur_index + 1 { root.push(all_vertices[previous.offset + index]); }
            for vertex in graph.vertex_count { blocked_vertices[vertex] = false; blocked_next[vertex] = false; }
            for index in spur_index {
                blocked_vertices[root[index]] = true;
            }
            for accepted_id in accepted {
                let accepted_path = all_paths[accepted_id];
                if accepted_path.length > spur_index + 1 && yen_has_prefix(all_paths, all_vertices, accepted_id, root) {
                    blocked_next[all_vertices[accepted_path.offset + spur_index + 1]] = true;
                }
            }
            while spur_path.len > 0 { spur_path.pop(); }
            var spur_distance: i64 = 0;
            let spur = root[spur_index];
            if !yen_shortest_path(graph, spur, target, blocked_vertices, blocked_next, spur, spur_path, spur_distance) { continue; }
            var root_distance: i64 = 0;
            if !yen_root_distance(graph, root, root_distance) || root_distance > YEN_MAX_DISTANCE - spur_distance { continue; }
            if root_distance + spur_distance >= YEN_MAX_DISTANCE { continue; }
            while candidate_vertices.len > 0 { candidate_vertices.pop(); }
            for index in spur_index { candidate_vertices.push(root[index]); }
            for vertex in spur_path { candidate_vertices.push(vertex); }
            let candidate_hash = yen_path_hash(candidate_vertices);
            if yen_hash_contains_candidate(hash_slots, path_hashes, all_paths, all_vertices, candidate_vertices, candidate_hash) { continue; }
            if (path_hashes.len + 1) * 10 >= hash_slots.len * 7 { yen_hash_index_grow(hash_slots, path_hashes); }
            let candidate_id = yen_store_path(all_paths, all_vertices, candidate_vertices, root_distance + spur_distance);
            path_hashes.push(candidate_hash);
            yen_hash_slot_insert(hash_slots, candidate_hash, candidate_id);
            yen_path_heap_push(candidate_heap, candidate_id, all_paths, all_vertices);
        }
        if candidate_heap.len == 0 { break; }
        accepted.push(yen_path_heap_pop(candidate_heap, all_paths, all_vertices));
    }

    for accepted_id in accepted {
        let path = all_paths[accepted_id];
        let offset = result_vertices.len;
        for index in path.length { result_vertices.push(all_vertices[path.offset + index]); }
        result_paths.push(YenPath { offset: offset, length: path.length, distance: path.distance });
    }
    return true;
}

fn yen_test_path_matches(paths: YenPath[:], vertices: i64[:], path_id: i64, expected: i64[:]) -> bool {
    let path = paths[path_id];
    if path.length != expected.len { return false; }
    for index in expected.len {
        if vertices[path.offset + index] != expected[index] { return false; }
    }
    return true;
}

fn yen_test_contains(paths: YenPath[:], vertices: i64[:], expected: i64[:], distance: i64) -> bool {
    for path_id in paths.len {
        if paths[path_id].distance == distance && yen_test_path_matches(paths, vertices, path_id, expected) { return true; }
    }
    return false;
}

fn main() {
    let fixture: YenInputEdge[>..] = [
        YenInputEdge { from: 0, to: 1, weight: 1 }, YenInputEdge { from: 0, to: 2, weight: 1 },
        YenInputEdge { from: 0, to: 3, weight: 3 }, YenInputEdge { from: 0, to: 1, weight: 8 },
        YenInputEdge { from: 0, to: 0, weight: 0 }, YenInputEdge { from: 1, to: 2, weight: 0 },
        YenInputEdge { from: 1, to: 3, weight: 1 }, YenInputEdge { from: 2, to: 1, weight: 0 },
        YenInputEdge { from: 2, to: 3, weight: 1 }, YenInputEdge { from: 3, to: 3, weight: 0 },
    ];
    var graph = YenGraph {};
    assert(yen_graph_init(graph, 4, fixture));
    var paths: YenPath[>..] = [];
    var vertices: i64[>..] = [];
    assert(yen_k_shortest_loopless_paths(graph, 0, 3, 10, paths, vertices));
    assert(paths.len == 5);
    for index in 1..paths.len { assert(paths[index - 1].distance <= paths[index].distance); }
    let p0: i64[3] = [0, 1, 3];
    let p1: i64[3] = [0, 2, 3];
    let p2: i64[4] = [0, 1, 2, 3];
    let p3: i64[4] = [0, 2, 1, 3];
    let p4: i64[2] = [0, 3];
    assert(yen_test_contains(paths, vertices, p0, 2));
    assert(yen_test_contains(paths, vertices, p1, 2));
    assert(yen_test_contains(paths, vertices, p2, 2));
    assert(yen_test_contains(paths, vertices, p3, 2));
    assert(yen_test_contains(paths, vertices, p4, 3));
    assert(yen_k_shortest_loopless_paths(graph, 2, 2, 4, paths, vertices));
    assert(paths.len == 1 && paths[0].distance == 0 && vertices.len == 1 && vertices[0] == 2);
    assert(yen_k_shortest_loopless_paths(graph, 3, 0, 4, paths, vertices));
    assert(paths.len == 0 && vertices.len == 0);
    assert(yen_k_shortest_loopless_paths(graph, 0, 3, 0, paths, vertices));
    assert(paths.len == 0);
    assert(!yen_k_shortest_loopless_paths(graph, 0, 3, -1, paths, vertices));
    assert(!yen_k_shortest_loopless_paths(graph, -1, 3, 1, paths, vertices));
    var invalid = YenGraph {};
    assert(!yen_graph_init(invalid, 2, [YenInputEdge { from: 0, to: 2, weight: 1 }]));
    assert(!yen_graph_init(invalid, 2, [YenInputEdge { from: 0, to: 1, weight: -1 }]));
    var overflow_graph = YenGraph {};
    assert(yen_graph_init(overflow_graph, 2, [YenInputEdge { from: 0, to: 1, weight: YEN_MAX_DISTANCE }]));
    assert(yen_k_shortest_loopless_paths(overflow_graph, 0, 1, 1, paths, vertices));
    assert(paths.len == 0);
    var exact_limit_graph = YenGraph {};
    let exact_limit: YenInputEdge[4] = [
        YenInputEdge { from: 0, to: 1, weight: YEN_MAX_DISTANCE - 1 },
        YenInputEdge { from: 1, to: 3, weight: 0 }, YenInputEdge { from: 1, to: 2, weight: 1 },
        YenInputEdge { from: 2, to: 3, weight: 0 },
    ];
    assert(yen_graph_init(exact_limit_graph, 4, exact_limit));
    assert(yen_k_shortest_loopless_paths(exact_limit_graph, 0, 3, 2, paths, vertices));
    assert(paths.len == 1 && paths[0].distance == YEN_MAX_DISTANCE - 1);
    print("Goose Yen K shortest loopless paths: ok");
}
