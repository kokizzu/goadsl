import std;

const BD_MAX_DISTANCE: i64 = 9223372036854775807;

struct BDInputEdge { from: i64, to: i64, weight: i64 }
struct BDArc { from: i64, to: i64, weight: i64, forward_next: i64, reverse_next: i64 }
struct BDCandidate { vertex: i64, distance: i64 }

root struct BidirectionalGraph {
    vertex_count: i64 = 0,
    arcs: BDArc[>..] = [],
    forward_head: i64[>..] = [],
    reverse_head: i64[>..] = [],
}

fn bd_add(left: i64, right: i64, result: i64&) -> bool {
    if left < 0 || right < 0 || left > BD_MAX_DISTANCE - right { return false; }
    result = left + right;
    return result < BD_MAX_DISTANCE;
}

fn bd_candidate_less(left: BDCandidate, right: BDCandidate) -> bool {
    if left.distance != right.distance { return left.distance < right.distance; }
    return left.vertex < right.vertex;
}

fn bd_heap_push(heap: BDCandidate[>..]&, value: BDCandidate) {
    heap.push(value);
    var child = heap.len - 1;
    while child > 0 {
        let parent = (child - 1) / 2;
        if !bd_candidate_less(heap[child], heap[parent]) { break; }
        swap(heap[child], heap[parent]);
        child = parent;
    }
}

fn bd_heap_pop(heap: BDCandidate[>..]&) -> BDCandidate {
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
        if right < heap.len && bd_candidate_less(heap[right], heap[left]) { best = right; }
        if !bd_candidate_less(heap[best], heap[parent]) { break; }
        swap(heap[parent], heap[best]);
        parent = best;
    }
    return result;
}

fn bd_heap_peek_valid(heap: BDCandidate[>..]&, distance: i64[:], found: bool&) -> BDCandidate {
    found = false;
    while heap.len > 0 {
        let candidate = heap[0];
        if candidate.distance == distance[candidate.vertex] {
            found = true;
            return candidate;
        }
        bd_heap_pop(heap);
    }
    return BDCandidate { vertex: -1, distance: BD_MAX_DISTANCE };
}

fn bd_consider_meeting(vertex: i64, forward: i64[:], backward: i64[:], meeting: i64&, best: i64&) {
    if forward[vertex] == BD_MAX_DISTANCE || backward[vertex] == BD_MAX_DISTANCE { return; }
    var candidate: i64 = 0;
    if bd_add(forward[vertex], backward[vertex], candidate) && candidate < best {
        meeting = vertex;
        best = candidate;
    }
}

// Constructs forward and reverse adjacency for repeated queries. Returns
// false for a negative vertex count, invalid endpoint, or negative edge weight.
fn bidirectional_graph_init(graph: BidirectionalGraph&, vertex_count: i64, edges: BDInputEdge[:]) -> bool {
    if vertex_count < 0 { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count || edge.weight < 0 { return false; }
    }
    graph.vertex_count = vertex_count;
    graph.arcs = [];
    graph.forward_head = [];
    graph.reverse_head = [];
    for _ in vertex_count {
        graph.forward_head.push(-1);
        graph.reverse_head.push(-1);
    }
    for edge in edges {
        graph.arcs.push(BDArc {
            from: edge.from, to: edge.to, weight: edge.weight,
            forward_next: graph.forward_head[edge.from],
            reverse_next: graph.reverse_head[edge.to],
        });
        let id = graph.arcs.len - 1;
        graph.forward_head[edge.from] = id;
        graph.reverse_head[edge.to] = id;
    }
    return true;
}

fn bd_search(graph: BidirectionalGraph&, source: i64, target: i64, track_path: bool, path: i64[>..]&, distance_out: i64&) -> bool {
    if source < 0 || source >= graph.vertex_count || target < 0 || target >= graph.vertex_count { return false; }
    if source == target {
        if track_path { while path.len > 0 { path.pop(); } path.push(source); }
        distance_out = 0;
        return true;
    }

    var distance_forward: i64[>..] = [];
    var distance_backward: i64[>..] = [];
    var parent: i64[>..] = [];
    var next: i64[>..] = [];
    for _ in graph.vertex_count {
        distance_forward.push(BD_MAX_DISTANCE);
        distance_backward.push(BD_MAX_DISTANCE);
        if track_path { parent.push(-1); next.push(-1); }
    }
    distance_forward[source] = 0;
    distance_backward[target] = 0;
    var forward_heap: BDCandidate[>..] = [];
    var backward_heap: BDCandidate[>..] = [];
    bd_heap_push(forward_heap, BDCandidate { vertex: source, distance: 0 });
    bd_heap_push(backward_heap, BDCandidate { vertex: target, distance: 0 });
    var meeting: i64 = -1;
    var best = BD_MAX_DISTANCE;

    loop {
        var has_forward = false;
        var has_backward = false;
        let forward_min = bd_heap_peek_valid(forward_heap, distance_forward, has_forward);
        let backward_min = bd_heap_peek_valid(backward_heap, distance_backward, has_backward);
        if !has_forward || !has_backward { break; }
        if best < BD_MAX_DISTANCE {
            var lower_bound: i64 = 0;
            if !bd_add(forward_min.distance, backward_min.distance, lower_bound) || lower_bound >= best { break; }
        }
        let forward = bd_candidate_less(forward_min, backward_min);
        var current = BDCandidate { vertex: -1, distance: BD_MAX_DISTANCE };
        if forward { current = bd_heap_pop(forward_heap); }
        else { current = bd_heap_pop(backward_heap); }
        bd_consider_meeting(current.vertex, distance_forward, distance_backward, meeting, best);

        var arc_id = graph.reverse_head[current.vertex];
        if forward { arc_id = graph.forward_head[current.vertex]; }
        while arc_id >= 0 {
            let arc = graph.arcs[arc_id];
            var neighbor = arc.from;
            if forward { neighbor = arc.to; }
            var candidate: i64 = 0;
            if forward {
                if bd_add(current.distance, arc.weight, candidate) && candidate < distance_forward[neighbor] {
                    distance_forward[neighbor] = candidate;
                    if track_path { parent[neighbor] = current.vertex; }
                    bd_heap_push(forward_heap, BDCandidate { vertex: neighbor, distance: candidate });
                    bd_consider_meeting(neighbor, distance_forward, distance_backward, meeting, best);
                }
                arc_id = arc.forward_next;
            } else {
                if bd_add(current.distance, arc.weight, candidate) && candidate < distance_backward[neighbor] {
                    distance_backward[neighbor] = candidate;
                    if track_path { next[neighbor] = current.vertex; }
                    bd_heap_push(backward_heap, BDCandidate { vertex: neighbor, distance: candidate });
                    bd_consider_meeting(neighbor, distance_forward, distance_backward, meeting, best);
                }
                arc_id = arc.reverse_next;
            }
        }
    }
    if meeting < 0 { return false; }

    if track_path {
        var computed_path: i64[>..] = [source];
        var reverse_vertices: i64[>..] = [];
        var vertex = meeting;
        var steps: i64 = 0;
        while vertex != source {
            if vertex < 0 || vertex >= graph.vertex_count || parent[vertex] < 0 { return false; }
            reverse_vertices.push(vertex);
            vertex = parent[vertex];
            steps += 1;
            if steps > graph.vertex_count { return false; }
        }
        while reverse_vertices.len > 0 { computed_path.push(reverse_vertices.pop()); }
        vertex = meeting;
        steps = 0;
        while vertex != target {
            if vertex < 0 || vertex >= graph.vertex_count || next[vertex] < 0 { return false; }
            vertex = next[vertex];
            computed_path.push(vertex);
            steps += 1;
            if steps > graph.vertex_count { return false; }
        }
        while path.len > 0 { path.pop(); }
        for item in computed_path { path.push(item); }
    }
    distance_out = best;
    return true;
}

fn bidirectional_dijkstra_distance(graph: BidirectionalGraph&, source: i64, target: i64, distance: i64&) -> bool {
    var path: i64[>..] = [];
    var result: i64 = 0;
    if !bd_search(graph, source, target, false, path, result) { return false; }
    distance = result;
    return true;
}

fn bidirectional_dijkstra_query(graph: BidirectionalGraph&, source: i64, target: i64, path: i64[>..]&, distance: i64&) -> bool {
    return bd_search(graph, source, target, true, path, distance);
}

fn bd_reference_distance(vertex_count: i64, edges: BDInputEdge[:], source: i64, target: i64) -> i64 {
    var distance: i64[>..] = [];
    var settled: bool[>..] = [];
    for _ in vertex_count { distance.push(BD_MAX_DISTANCE); settled.push(false); }
    distance[source] = 0;
    for _ in vertex_count {
        var current: i64 = -1;
        for vertex in vertex_count {
            if settled[vertex] || distance[vertex] == BD_MAX_DISTANCE { continue; }
            if current < 0 || distance[vertex] < distance[current] { current = vertex; }
        }
        if current < 0 { break; }
        if current == target { return distance[current]; }
        settled[current] = true;
        for edge in edges {
            if edge.from != current { continue; }
            var candidate: i64 = 0;
            if bd_add(distance[current], edge.weight, candidate) && candidate < distance[edge.to] { distance[edge.to] = candidate; }
        }
    }
    return distance[target];
}

fn bd_assert_matches(vertex_count: i64, edges: BDInputEdge[:]) {
    var graph = BidirectionalGraph {};
    assert(bidirectional_graph_init(graph, vertex_count, edges));
    for source in vertex_count {
        for target in vertex_count {
            let want = bd_reference_distance(vertex_count, edges, source, target);
            var path: i64[>..] = [];
            var got: i64 = -1;
            let ok = bidirectional_dijkstra_query(graph, source, target, path, got);
            if want == BD_MAX_DISTANCE { assert(!ok); continue; }
            assert(ok && got == want && path.len > 0 && path[0] == source && path[path.len - 1] == target);
            var total: i64 = 0;
            for position in 1..path.len {
                var edge_weight = BD_MAX_DISTANCE;
                for edge in edges {
                    if edge.from == path[position - 1] && edge.to == path[position] && edge.weight < edge_weight { edge_weight = edge.weight; }
                }
                assert(edge_weight < BD_MAX_DISTANCE);
                total += edge_weight;
            }
            assert(total == want);
        }
    }
}

fn main() {
    let fixture: BDInputEdge[>..] = [
        BDInputEdge { from: 0, to: 1, weight: 4 },
        BDInputEdge { from: 0, to: 2, weight: 1 },
        BDInputEdge { from: 2, to: 1, weight: 0 },
        BDInputEdge { from: 1, to: 3, weight: 2 },
        BDInputEdge { from: 2, to: 3, weight: 8 },
        BDInputEdge { from: 3, to: 4, weight: 0 },
        BDInputEdge { from: 0, to: 1, weight: 9 },
        BDInputEdge { from: 4, to: 4, weight: 0 },
    ];
    bd_assert_matches(6, fixture);
    var graph = BidirectionalGraph {};
    assert(bidirectional_graph_init(graph, 6, fixture));
    var path: i64[>..] = [];
    var distance: i64 = -1;
    assert(bidirectional_dijkstra_query(graph, 0, 4, path, distance));
    assert(distance == 3 && path.len == 5);
    assert(bidirectional_dijkstra_query(graph, 4, 4, path, distance) && distance == 0 && path.len == 1 && path[0] == 4);
    assert(!bidirectional_dijkstra_query(graph, 0, 5, path, distance));
    assert(!bidirectional_dijkstra_distance(graph, -1, 0, distance));
    assert(!bidirectional_graph_init(graph, 2, [BDInputEdge { from: 0, to: 1, weight: -1 }]));

    for trial in 24 {
        let vertex_count = 4 + trial % 8;
        var edges: BDInputEdge[>..] = [];
        for from in vertex_count {
            for to in vertex_count {
                if from == to || (from * 17 + to * 31 + trial * 13) % 7 >= 2 { continue; }
                edges.push(BDInputEdge { from: from, to: to, weight: (from * 7 + to * 11 + trial * 3) % 29 });
            }
        }
        bd_assert_matches(vertex_count, edges);
    }
    print("Goose bidirectional Dijkstra: ok");
}
