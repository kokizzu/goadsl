import std;

const CH_MAX_DISTANCE: i64 = 9223372036854775807;

struct CHInputEdge { from: i64, to: i64, weight: i64 }
struct CHArc {
    from: i64,
    to: i64,
    weight: i64,
    left: i64,
    right: i64,
    out_next: i64,
    in_next: i64,
    forward_next: i64,
    backward_next: i64,
}
struct CHCandidate { vertex: i64, distance: i64 }

root struct ContractionHierarchy {
    vertex_count: i64 = 0,
    rank: i64[>..] = [],
    arcs: CHArc[>..] = [],
    out_head: i64[>..] = [],
    in_head: i64[>..] = [],
    forward_head: i64[>..] = [],
    backward_head: i64[>..] = [],
}

fn ch_add(left: i64, right: i64, result: i64&) -> bool {
    if left < 0 || right < 0 || left > CH_MAX_DISTANCE - right { return false; }
    result = left + right;
    return result < CH_MAX_DISTANCE;
}

fn ch_candidate_less(left: CHCandidate, right: CHCandidate) -> bool {
    if left.distance != right.distance { return left.distance < right.distance; }
    return left.vertex < right.vertex;
}

fn ch_heap_push(heap: CHCandidate[>..]&, value: CHCandidate) {
    heap.push(value);
    var child = heap.len - 1;
    while child > 0 {
        let parent = (child - 1) / 2;
        if !ch_candidate_less(heap[child], heap[parent]) { break; }
        swap(heap[child], heap[parent]);
        child = parent;
    }
}

fn ch_heap_pop(heap: CHCandidate[>..]&) -> CHCandidate {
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
        if right < heap.len && ch_candidate_less(heap[right], heap[left]) { best = right; }
        if !ch_candidate_less(heap[best], heap[parent]) { break; }
        swap(heap[parent], heap[best]);
        parent = best;
    }
    return result;
}

fn ch_heap_peek_valid(heap: CHCandidate[>..]&, distance: i64[:], found: bool&) -> CHCandidate {
    found = false;
    while heap.len > 0 {
        let candidate = heap[0];
        if candidate.distance == distance[candidate.vertex] {
            found = true;
            return candidate;
        }
        ch_heap_pop(heap);
    }
    return CHCandidate { vertex: -1, distance: CH_MAX_DISTANCE };
}

fn ch_consider_meeting(vertex: i64, forward: i64[:], backward: i64[:], meeting: i64&, best: i64&) {
    if forward[vertex] == CH_MAX_DISTANCE || backward[vertex] == CH_MAX_DISTANCE { return; }
    var candidate: i64 = 0;
    if ch_add(forward[vertex], backward[vertex], candidate) && candidate < best {
        meeting = vertex;
        best = candidate;
    }
}

fn ch_witness_distances(
    index: ContractionHierarchy&,
    contracted: bool[:],
    banned: i64,
    source: i64,
    limit: i64,
    arc_limit: i64,
) -> i64[>..] {
    var distance: i64[>..] = [];
    for _ in index.vertex_count { distance.push(CH_MAX_DISTANCE); }
    distance[source] = 0;
    var heap: CHCandidate[>..] = [];
    ch_heap_push(heap, CHCandidate { vertex: source, distance: 0 });
    while heap.len > 0 {
        let current = ch_heap_pop(heap);
        if current.distance != distance[current.vertex] || current.distance > limit { continue; }
        var arc_id = index.out_head[current.vertex];
        while arc_id >= 0 {
            let arc = index.arcs[arc_id];
            if arc_id < arc_limit && arc.to != banned && !contracted[arc.to] {
                var candidate: i64 = 0;
                if ch_add(current.distance, arc.weight, candidate) && candidate <= limit && candidate < distance[arc.to] {
                    distance[arc.to] = candidate;
                    ch_heap_push(heap, CHCandidate { vertex: arc.to, distance: candidate });
                }
            }
            arc_id = arc.out_next;
        }
    }
    return distance;
}

// Builds an exact contraction hierarchy for a directed graph with nonnegative
// int64 weights. The deterministic degree order keeps construction stable;
// bounded witness searches avoid shortcuts where an equal-or-shorter route
// already exists. Returns false for invalid endpoints or negative weights.
fn contraction_hierarchy_init(index: ContractionHierarchy&, vertex_count: i64, edges: CHInputEdge[:]) -> bool {
    if vertex_count < 0 { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count || edge.weight < 0 { return false; }
    }

    index.vertex_count = vertex_count;
    index.rank = [];
    index.arcs = [];
    index.out_head = [];
    index.in_head = [];
    index.forward_head = [];
    index.backward_head = [];
    var degree: i64[>..] = [];
    for _ in vertex_count {
        index.rank.push(0);
        index.out_head.push(-1);
        index.in_head.push(-1);
        index.forward_head.push(-1);
        index.backward_head.push(-1);
        degree.push(0);
    }
    for edge in edges {
        index.arcs.push(CHArc {
            from: edge.from, to: edge.to, weight: edge.weight, left: -1, right: -1,
            out_next: index.out_head[edge.from], in_next: index.in_head[edge.to],
            forward_next: -1, backward_next: -1,
        });
        let id = index.arcs.len - 1;
        index.out_head[edge.from] = id;
        index.in_head[edge.to] = id;
        degree[edge.from] += 1;
        degree[edge.to] += 1;
    }

    var maximum_degree: i64 = 0;
    for value in degree { if value > maximum_degree { maximum_degree = value; } }
    var counts: i64[>..] = [];
    for _ in maximum_degree + 1 { counts.push(0); }
    for vertex in vertex_count { counts[degree[vertex]] += 1; }
    var position: i64 = 0;
    for bucket in counts.len {
        let count = counts[bucket];
        counts[bucket] = position;
        position += count;
    }
    var order: i64[>..] = [];
    for _ in vertex_count { order.push(0); }
    for vertex in vertex_count {
        order[counts[degree[vertex]]] = vertex;
        counts[degree[vertex]] += 1;
    }

    var contracted: bool[>..] = [];
    for _ in vertex_count { contracted.push(false); }
    for current_rank in vertex_count {
        let vertex = order[current_rank];
        var incoming_best: i64[>..] = [];
        var outgoing_best: i64[>..] = [];
        for _ in vertex_count { incoming_best.push(-1); outgoing_best.push(-1); }

        var arc_id = index.in_head[vertex];
        while arc_id >= 0 {
            let arc = index.arcs[arc_id];
            if !contracted[arc.from] && arc.from != vertex {
                let previous = incoming_best[arc.from];
                if previous < 0 || arc.weight < index.arcs[previous].weight || arc.weight == index.arcs[previous].weight && arc_id < previous {
                    incoming_best[arc.from] = arc_id;
                }
            }
            arc_id = arc.in_next;
        }
        arc_id = index.out_head[vertex];
        while arc_id >= 0 {
            let arc = index.arcs[arc_id];
            if !contracted[arc.to] && arc.to != vertex {
                let previous = outgoing_best[arc.to];
                if previous < 0 || arc.weight < index.arcs[previous].weight || arc.weight == index.arcs[previous].weight && arc_id < previous {
                    outgoing_best[arc.to] = arc_id;
                }
            }
            arc_id = arc.out_next;
        }

        let witness_arc_limit = index.arcs.len;
        for source in vertex_count {
            let in_id = incoming_best[source];
            if in_id < 0 { continue; }
            let in_arc = index.arcs[in_id];
            var limit: i64 = 0;
            for destination in vertex_count {
                let out_id = outgoing_best[destination];
                if out_id < 0 || source == destination { continue; }
                var candidate: i64 = 0;
                if ch_add(in_arc.weight, index.arcs[out_id].weight, candidate) && candidate > limit { limit = candidate; }
            }
            let witness = ch_witness_distances(index, contracted, vertex, source, limit, witness_arc_limit);
            for destination in vertex_count {
                let out_id = outgoing_best[destination];
                if out_id < 0 || source == destination { continue; }
                let out_arc = index.arcs[out_id];
                var candidate: i64 = 0;
                if !ch_add(in_arc.weight, out_arc.weight, candidate) || witness[destination] <= candidate { continue; }
                index.arcs.push(CHArc {
                    from: source, to: destination, weight: candidate, left: in_id, right: out_id,
                    out_next: index.out_head[source], in_next: index.in_head[destination],
                    forward_next: -1, backward_next: -1,
                });
                let shortcut_id = index.arcs.len - 1;
                index.out_head[source] = shortcut_id;
                index.in_head[destination] = shortcut_id;
            }
        }
        contracted[vertex] = true;
        index.rank[vertex] = current_rank;
    }

    for id in index.arcs.len {
        let arc = index.arcs[id];
        if index.rank[arc.from] < index.rank[arc.to] {
            index.arcs[id].forward_next = index.forward_head[arc.from];
            index.forward_head[arc.from] = id;
        } else if index.rank[arc.from] > index.rank[arc.to] {
            index.arcs[id].backward_next = index.backward_head[arc.to];
            index.backward_head[arc.to] = id;
        }
    }
    return true;
}

fn ch_expand_arc(index: ContractionHierarchy&, id: i64, path: i64[>..]&) {
    var stack: i64[>..] = [id];
    while stack.len > 0 {
        let current = stack.pop();
        let arc = index.arcs[current];
        if arc.left < 0 {
            path.push(arc.to);
        } else {
            stack.push(arc.right);
            stack.push(arc.left);
        }
    }
}

fn ch_search(index: ContractionHierarchy&, source: i64, target: i64, track_path: bool, path: i64[>..]&, distance_out: i64&) -> bool {
    if source < 0 || source >= index.vertex_count || target < 0 || target >= index.vertex_count { return false; }
    if source == target {
        if track_path { while path.len > 0 { path.pop(); } path.push(source); }
        distance_out = 0;
        return true;
    }

    var distance_forward: i64[>..] = [];
    var distance_backward: i64[>..] = [];
    var parent: i64[>..] = [];
    var parent_arc: i64[>..] = [];
    var next: i64[>..] = [];
    var next_arc: i64[>..] = [];
    for _ in index.vertex_count {
        distance_forward.push(CH_MAX_DISTANCE);
        distance_backward.push(CH_MAX_DISTANCE);
        if track_path { parent.push(-1); parent_arc.push(-1); next.push(-1); next_arc.push(-1); }
    }
    distance_forward[source] = 0;
    distance_backward[target] = 0;
    var forward_heap: CHCandidate[>..] = [];
    var backward_heap: CHCandidate[>..] = [];
    ch_heap_push(forward_heap, CHCandidate { vertex: source, distance: 0 });
    ch_heap_push(backward_heap, CHCandidate { vertex: target, distance: 0 });
    var meeting: i64 = -1;
    var best = CH_MAX_DISTANCE;

    loop {
        var has_forward = false;
        var has_backward = false;
        let forward_min = ch_heap_peek_valid(forward_heap, distance_forward, has_forward);
        let backward_min = ch_heap_peek_valid(backward_heap, distance_backward, has_backward);
        if !has_forward && !has_backward { break; }
        if best < CH_MAX_DISTANCE && (!has_forward || forward_min.distance >= best) && (!has_backward || backward_min.distance >= best) { break; }
        let forward = has_forward && (!has_backward || ch_candidate_less(forward_min, backward_min));
        var current = CHCandidate { vertex: -1, distance: CH_MAX_DISTANCE };
        if forward { current = ch_heap_pop(forward_heap); }
        else { current = ch_heap_pop(backward_heap); }
        ch_consider_meeting(current.vertex, distance_forward, distance_backward, meeting, best);
        var arc_id = index.backward_head[current.vertex];
        if forward { arc_id = index.forward_head[current.vertex]; }
        while arc_id >= 0 {
            let arc = index.arcs[arc_id];
            var neighbor = arc.from;
            if forward { neighbor = arc.to; }
            var candidate: i64 = 0;
            if forward {
                if ch_add(current.distance, arc.weight, candidate) && candidate < distance_forward[neighbor] {
                    distance_forward[neighbor] = candidate;
                    if track_path { parent[neighbor] = current.vertex; parent_arc[neighbor] = arc_id; }
                    ch_heap_push(forward_heap, CHCandidate { vertex: neighbor, distance: candidate });
                    ch_consider_meeting(neighbor, distance_forward, distance_backward, meeting, best);
                }
                arc_id = arc.forward_next;
            } else {
                if ch_add(current.distance, arc.weight, candidate) && candidate < distance_backward[neighbor] {
                    distance_backward[neighbor] = candidate;
                    if track_path { next[neighbor] = current.vertex; next_arc[neighbor] = arc_id; }
                    ch_heap_push(backward_heap, CHCandidate { vertex: neighbor, distance: candidate });
                    ch_consider_meeting(neighbor, distance_forward, distance_backward, meeting, best);
                }
                arc_id = arc.backward_next;
            }
        }
    }
    if meeting < 0 { return false; }

    if track_path {
        var computed_path: i64[>..] = [source];
        var reverse_arcs: i64[>..] = [];
        var vertex = meeting;
        var steps: i64 = 0;
        while vertex != source {
            if vertex < 0 || vertex >= index.vertex_count || parent_arc[vertex] < 0 { return false; }
            reverse_arcs.push(parent_arc[vertex]);
            vertex = parent[vertex];
            steps += 1;
            if steps > index.vertex_count { return false; }
        }
        while reverse_arcs.len > 0 { ch_expand_arc(index, reverse_arcs.pop(), computed_path); }
        vertex = meeting;
        steps = 0;
        while vertex != target {
            if vertex < 0 || vertex >= index.vertex_count || next_arc[vertex] < 0 { return false; }
            ch_expand_arc(index, next_arc[vertex], computed_path);
            vertex = next[vertex];
            steps += 1;
            if steps > index.vertex_count { return false; }
        }
        if computed_path[computed_path.len - 1] != target { return false; }
        while path.len > 0 { path.pop(); }
        for item in computed_path { path.push(item); }
    }
    distance_out = best;
    return true;
}

fn contraction_hierarchy_distance(index: ContractionHierarchy&, source: i64, target: i64, distance: i64&) -> bool {
    var path: i64[>..] = [];
    var result: i64 = 0;
    if !ch_search(index, source, target, false, path, result) { return false; }
    distance = result;
    return true;
}

fn contraction_hierarchy_query(index: ContractionHierarchy&, source: i64, target: i64, path: i64[>..]&, distance: i64&) -> bool {
    return ch_search(index, source, target, true, path, distance);
}

fn ch_reference_distance(vertex_count: i64, edges: CHInputEdge[:], source: i64, target: i64) -> i64 {
    var distance: i64[>..] = [];
    var settled: bool[>..] = [];
    for _ in vertex_count { distance.push(CH_MAX_DISTANCE); settled.push(false); }
    distance[source] = 0;
    for _ in vertex_count {
        var current: i64 = -1;
        for vertex in vertex_count {
            if settled[vertex] || distance[vertex] == CH_MAX_DISTANCE { continue; }
            if current < 0 || distance[vertex] < distance[current] { current = vertex; }
        }
        if current < 0 { break; }
        if current == target { return distance[current]; }
        settled[current] = true;
        for edge in edges {
            if edge.from != current { continue; }
            var candidate: i64 = 0;
            if ch_add(distance[current], edge.weight, candidate) && candidate < distance[edge.to] { distance[edge.to] = candidate; }
        }
    }
    return distance[target];
}

fn ch_assert_matches(vertex_count: i64, edges: CHInputEdge[:]) {
    var index = ContractionHierarchy {};
    assert(contraction_hierarchy_init(index, vertex_count, edges));
    for source in vertex_count {
        for target in vertex_count {
            let want = ch_reference_distance(vertex_count, edges, source, target);
            var path: i64[>..] = [];
            var got: i64 = -1;
            let ok = contraction_hierarchy_query(index, source, target, path, got);
            if want == CH_MAX_DISTANCE { assert(!ok); continue; }
            assert(ok && got == want && path.len > 0 && path[0] == source && path[path.len - 1] == target);
            var total: i64 = 0;
            for position in 1..path.len {
                var edge_weight = CH_MAX_DISTANCE;
                for edge in edges {
                    if edge.from == path[position - 1] && edge.to == path[position] && edge.weight < edge_weight { edge_weight = edge.weight; }
                }
                assert(edge_weight < CH_MAX_DISTANCE);
                total += edge_weight;
            }
            assert(total == want);
        }
    }
}

fn main() {
    let fixture: CHInputEdge[>..] = [
        CHInputEdge { from: 0, to: 1, weight: 1 },
        CHInputEdge { from: 1, to: 2, weight: 1 },
        CHInputEdge { from: 2, to: 3, weight: 1 },
        CHInputEdge { from: 0, to: 3, weight: 10 },
        CHInputEdge { from: 3, to: 4, weight: 2 },
        CHInputEdge { from: 4, to: 5, weight: 2 },
        CHInputEdge { from: 1, to: 4, weight: 10 },
        CHInputEdge { from: 2, to: 2, weight: 0 },
        CHInputEdge { from: 0, to: 1, weight: 4 },
    ];
    ch_assert_matches(7, fixture);
    var index = ContractionHierarchy {};
    assert(contraction_hierarchy_init(index, 7, fixture));
    var path: i64[>..] = [];
    var distance: i64 = -1;
    assert(contraction_hierarchy_query(index, 0, 5, path, distance));
    assert(distance == 7 && path.len == 6);
    assert(contraction_hierarchy_query(index, 4, 4, path, distance) && distance == 0 && path.len == 1 && path[0] == 4);
    assert(!contraction_hierarchy_query(index, 0, 6, path, distance));
    assert(!contraction_hierarchy_distance(index, -1, 0, distance));
    assert(!contraction_hierarchy_init(index, 2, [CHInputEdge { from: 0, to: 1, weight: -1 }]));

    for trial in 20 {
        let vertex_count = 4 + trial % 8;
        var edges: CHInputEdge[>..] = [];
        for from in vertex_count {
            for to in vertex_count {
                if from == to || (from * 17 + to * 31 + trial * 13) % 7 >= 2 { continue; }
                edges.push(CHInputEdge { from: from, to: to, weight: (from * 7 + to * 11 + trial * 3) % 29 });
            }
        }
        ch_assert_matches(vertex_count, edges);
    }
    print("Goose contraction hierarchy: ok");
}
