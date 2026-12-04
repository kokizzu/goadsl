import std;
import .min_cost_max_flow;

const SUURBALLE_MAX: i64 = 9223372036854775807;

struct SuurballeInputEdge { from: i64, to: i64, weight: i64 }
struct SuurballeArc { from: i64, to: i64, weight: i64, next: i64 }
struct SuurballeResidualArc { from: i64, to: i64, cost: i64, edge_id: i64, reverse: bool, next: i64 }
struct SuurballeQueueItem { vertex: i64, distance: i64 }
struct SuurballePath { vertex_offset: i64, edge_offset: i64, length: i64, weight: i64 }

root struct SuurballeGraph {
    vertex_count: i64 = 0,
    head: i64[>..] = [],
    edges: SuurballeArc[>..] = [],
}

fn suurballe_graph_init(graph: SuurballeGraph&, vertex_count: i64, edges: SuurballeInputEdge[:]) -> bool {
    if vertex_count < 0 { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count || edge.weight < 0 { return false; }
    }
    graph.vertex_count = vertex_count;
    graph.head = [];
    graph.edges = [];
    for _ in vertex_count { graph.head.push(-1); }
    for edge in edges {
        graph.edges.push(SuurballeArc { from: edge.from, to: edge.to, weight: edge.weight, next: graph.head[edge.from] });
        graph.head[edge.from] = graph.edges.len - 1;
    }
    return true;
}

fn suurballe_queue_less(left: SuurballeQueueItem, right: SuurballeQueueItem) -> bool {
    return left.distance < right.distance || (left.distance == right.distance && left.vertex < right.vertex);
}

fn suurballe_queue_push(queue: SuurballeQueueItem[>..]&, item: SuurballeQueueItem) {
    queue.push(item);
    var child = queue.len - 1;
    while child > 0 {
        let parent = (child - 1) / 2;
        if !suurballe_queue_less(queue[child], queue[parent]) { break; }
        swap(queue[child], queue[parent]);
        child = parent;
    }
}

fn suurballe_queue_pop(queue: SuurballeQueueItem[>..]&) -> SuurballeQueueItem {
    let result = queue[0];
    let last = queue.pop();
    if queue.len == 0 { return result; }
    queue[0] = last;
    var parent = 0;
    loop {
        let left = parent * 2 + 1;
        if left >= queue.len { break; }
        var best = left;
        let right = left + 1;
        if right < queue.len && suurballe_queue_less(queue[right], queue[left]) { best = right; }
        if !suurballe_queue_less(queue[best], queue[parent]) { break; }
        swap(queue[parent], queue[best]);
        parent = best;
    }
    return result;
}

fn suurballe_first_dijkstra(graph: SuurballeGraph&, source: i64, distance: i64[>..]&, previous_edge: i64[>..]&) -> bool {
    if source < 0 || source >= graph.vertex_count { return false; }
    while distance.len > 0 { distance.pop(); previous_edge.pop(); }
    for _ in graph.vertex_count { distance.push(SUURBALLE_MAX); previous_edge.push(-1); }
    distance[source] = 0;
    var queue: SuurballeQueueItem[>..] = [];
    suurballe_queue_push(queue, SuurballeQueueItem { vertex: source, distance: 0 });
    while queue.len > 0 {
        let current = suurballe_queue_pop(queue);
        if current.distance != distance[current.vertex] { continue; }
        var edge_id = graph.head[current.vertex];
        while edge_id >= 0 {
            let edge = graph.edges[edge_id];
            if current.distance <= SUURBALLE_MAX - edge.weight {
                let candidate = current.distance + edge.weight;
                if candidate < distance[edge.to] {
                    distance[edge.to] = candidate;
                    previous_edge[edge.to] = edge_id;
                    suurballe_queue_push(queue, SuurballeQueueItem { vertex: edge.to, distance: candidate });
                }
            }
            edge_id = edge.next;
        }
    }
    return true;
}

fn suurballe_second_dijkstra(vertex_count: i64, head: i64[:], arcs: SuurballeResidualArc[:], source: i64, distance: i64[>..]&, previous_arc: i64[>..]&) -> bool {
    if source < 0 || source >= vertex_count || head.len != vertex_count { return false; }
    while distance.len > 0 { distance.pop(); previous_arc.pop(); }
    for _ in vertex_count { distance.push(SUURBALLE_MAX); previous_arc.push(-1); }
    distance[source] = 0;
    var queue: SuurballeQueueItem[>..] = [];
    suurballe_queue_push(queue, SuurballeQueueItem { vertex: source, distance: 0 });
    while queue.len > 0 {
        let current = suurballe_queue_pop(queue);
        if current.distance != distance[current.vertex] { continue; }
        var arc_id = head[current.vertex];
        while arc_id >= 0 {
            let arc = arcs[arc_id];
            if current.distance <= SUURBALLE_MAX - arc.cost {
                let candidate = current.distance + arc.cost;
                if candidate < distance[arc.to] {
                    distance[arc.to] = candidate;
                    previous_arc[arc.to] = arc_id;
                    suurballe_queue_push(queue, SuurballeQueueItem { vertex: arc.to, distance: candidate });
                }
            }
            arc_id = arc.next;
        }
    }
    return true;
}

fn suurballe_two_edge_disjoint_paths(graph: SuurballeGraph&, source: i64, target: i64, result_paths: SuurballePath[>..]&, result_vertices: i64[>..]&, result_edge_ids: i64[>..]&, total_weight: i64&) -> bool {
    if source < 0 || source >= graph.vertex_count || target < 0 || target >= graph.vertex_count || source == target { return false; }
    var distance: i64[>..] = [];
    var first_previous: i64[>..] = [];
    if !suurballe_first_dijkstra(graph, source, distance, first_previous) || distance[target] == SUURBALLE_MAX { return false; }
    var first_reverse: i64[>..] = [];
    var vertex = target;
    var steps: i64 = 0;
    while vertex != source {
        let edge_id = first_previous[vertex];
        if edge_id < 0 || graph.edges[edge_id].to != vertex { return false; }
        first_reverse.push(edge_id);
        vertex = graph.edges[edge_id].from;
        steps += 1;
        if steps > graph.vertex_count { return false; }
    }
    var first_edges: i64[>..] = [];
    while first_reverse.len > 0 { first_edges.push(first_reverse.pop()); }
    var on_first: bool[>..] = [];
    for _ in graph.edges.len { on_first.push(false); }
    for edge_id in first_edges { on_first[edge_id] = true; }

    var residual_head: i64[>..] = [];
    for _ in graph.vertex_count { residual_head.push(-1); }
    var residual: SuurballeResidualArc[>..] = [];
    for edge_id in graph.edges.len {
        let edge = graph.edges[edge_id];
        if on_first[edge_id] {
            residual.push(SuurballeResidualArc { from: edge.to, to: edge.from, cost: 0, edge_id: edge_id, reverse: true, next: residual_head[edge.to] });
            residual_head[edge.to] = residual.len - 1;
            continue;
        }
        if distance[edge.from] == SUURBALLE_MAX || distance[edge.from] > SUURBALLE_MAX - edge.weight { continue; }
        let through = distance[edge.from] + edge.weight;
        if through >= SUURBALLE_MAX || distance[edge.to] == SUURBALLE_MAX { continue; }
        if through < distance[edge.to] { return false; }
        let reduced = through - distance[edge.to];
        residual.push(SuurballeResidualArc { from: edge.from, to: edge.to, cost: reduced, edge_id: edge_id, reverse: false, next: residual_head[edge.from] });
        residual_head[edge.from] = residual.len - 1;
    }

    var second_distance: i64[>..] = [];
    var second_previous: i64[>..] = [];
    if !suurballe_second_dijkstra(graph.vertex_count, residual_head, residual, source, second_distance, second_previous) || second_distance[target] == SUURBALLE_MAX { return false; }
    var second_reverse: i64[>..] = [];
    vertex = target;
    steps = 0;
    while vertex != source {
        let arc_id = second_previous[vertex];
        if arc_id < 0 || residual[arc_id].to != vertex { return false; }
        second_reverse.push(arc_id);
        vertex = residual[arc_id].from;
        steps += 1;
        if steps > graph.vertex_count { return false; }
    }
    var second_arcs: i64[>..] = [];
    while second_reverse.len > 0 { second_arcs.push(second_reverse.pop()); }

    var used_edges = copy(on_first);
    for arc_id in second_arcs {
        let arc = residual[arc_id];
        if arc.reverse {
            if !used_edges[arc.edge_id] { return false; }
            used_edges[arc.edge_id] = false;
        } else {
            if used_edges[arc.edge_id] { return false; }
            used_edges[arc.edge_id] = true;
        }
    }

    var built_paths: SuurballePath[>..] = [];
    var built_vertices: i64[>..] = [];
    var built_edges: i64[>..] = [];
    var total: i64 = 0;
    for _ in 2 {
        var visited: bool[>..] = [];
        var previous_edge: i64[>..] = [];
        for _ in graph.vertex_count { visited.push(false); previous_edge.push(-1); }
        visited[source] = true;
        var bfs: i64[>..] = [source];
        var bfs_index: i64 = 0;
        while bfs_index < bfs.len && !visited[target] {
            let current = bfs[bfs_index];
            var edge_id = graph.head[current];
            while edge_id >= 0 {
                let edge = graph.edges[edge_id];
                if used_edges[edge_id] && !visited[edge.to] {
                    visited[edge.to] = true;
                    previous_edge[edge.to] = edge_id;
                    bfs.push(edge.to);
                }
                edge_id = edge.next;
            }
            bfs_index += 1;
        }
        if !visited[target] { return false; }
        var reverse_path: i64[>..] = [];
        vertex = target;
        while vertex != source {
            let edge_id = previous_edge[vertex];
            if edge_id < 0 || graph.edges[edge_id].to != vertex || !used_edges[edge_id] { return false; }
            reverse_path.push(edge_id);
            used_edges[edge_id] = false;
            vertex = graph.edges[edge_id].from;
        }
        let edge_count = reverse_path.len;
        let vertex_offset = built_vertices.len;
        let edge_offset = built_edges.len;
        var path_weight: i64 = 0;
        built_vertices.push(source);
        while reverse_path.len > 0 {
            let edge_id = reverse_path.pop();
            let edge = graph.edges[edge_id];
            if path_weight > SUURBALLE_MAX - edge.weight { return false; }
            path_weight += edge.weight;
            built_edges.push(edge_id);
            built_vertices.push(edge.to);
        }
        if total > SUURBALLE_MAX - path_weight { return false; }
        total += path_weight;
        built_paths.push(SuurballePath { vertex_offset: vertex_offset, edge_offset: edge_offset, length: edge_count, weight: path_weight });
    }
    while result_paths.len > 0 { result_paths.pop(); }
    while result_vertices.len > 0 { result_vertices.pop(); }
    while result_edge_ids.len > 0 { result_edge_ids.pop(); }
    for path in built_paths { result_paths.push(path); }
    for item in built_vertices { result_vertices.push(item); }
    for item in built_edges { result_edge_ids.push(item); }
    total_weight = total;
    return true;
}

fn suurballe_solve(vertex_count: i64, edges: SuurballeInputEdge[:], source: i64, target: i64, result_paths: SuurballePath[>..]&, result_vertices: i64[>..]&, result_edge_ids: i64[>..]&, total_weight: i64&) -> bool {
    var graph = SuurballeGraph {};
    if !suurballe_graph_init(graph, vertex_count, edges) { return false; }
    return suurballe_two_edge_disjoint_paths(graph, source, target, result_paths, result_vertices, result_edge_ids, total_weight);
}

fn main() {
    let fixture: SuurballeInputEdge[>..] = [
        SuurballeInputEdge { from: 0, to: 1, weight: 0 },
        SuurballeInputEdge { from: 0, to: 2, weight: 0 },
        SuurballeInputEdge { from: 1, to: 2, weight: 0 },
        SuurballeInputEdge { from: 1, to: 3, weight: 1 },
        SuurballeInputEdge { from: 2, to: 3, weight: 0 },
    ];
    var paths: SuurballePath[>..] = [];
    var vertices: i64[>..] = [];
    var edge_ids: i64[>..] = [];
    var total: i64 = -1;
    assert(suurballe_solve(4, fixture, 0, 3, paths, vertices, edge_ids, total));
    assert(paths.len == 2 && total == 1);
    var used: bool[5] = [false, false, false, false, false];
    var flow_edges: CostFlowInput[>..] = [];
    for edge in fixture { flow_edges.push(CostFlowInput { from: edge.from, to: edge.to, capacity: 1, cost: edge.weight }); }
    var flow: i64 = 0;
    var flow_cost: i64 = 0;
    assert(min_cost_max_flow(4, flow_edges, 0, 3, 2, flow, flow_cost));
    assert(flow == 2 && flow_cost == total);
    for path_id in paths.len {
        let path = paths[path_id];
        assert(path.length > 0 && vertices[path.vertex_offset] == 0 && vertices[path.vertex_offset + path.length] == 3);
        var path_weight: i64 = 0;
        for index in path.length {
            let edge_id = edge_ids[path.edge_offset + index];
            assert(edge_id >= 0 && edge_id < fixture.len && !used[edge_id]);
            used[edge_id] = true;
            let edge = fixture[edge_id];
            assert(edge.from == vertices[path.vertex_offset + index] && edge.to == vertices[path.vertex_offset + index + 1]);
            path_weight += edge.weight;
            for earlier in index { assert(vertices[path.vertex_offset + earlier] != edge.to); }
        }
        assert(path_weight == path.weight);
    }
    let parallel: SuurballeInputEdge[2] = [
        SuurballeInputEdge { from: 0, to: 1, weight: 2 },
        SuurballeInputEdge { from: 0, to: 1, weight: 5 },
    ];
    assert(suurballe_solve(2, parallel, 0, 1, paths, vertices, edge_ids, total));
    assert(paths.len == 2 && total == 7 && edge_ids[0] != edge_ids[1]);
    let one_route: SuurballeInputEdge[2] = [
        SuurballeInputEdge { from: 0, to: 1, weight: 1 },
        SuurballeInputEdge { from: 1, to: 2, weight: 1 },
    ];
    assert(!suurballe_solve(3, one_route, 0, 2, paths, vertices, edge_ids, total));
    assert(!suurballe_solve(3, one_route, 1, 1, paths, vertices, edge_ids, total));
    assert(!suurballe_solve(2, [SuurballeInputEdge { from: 0, to: 2, weight: 1 }], 0, 1, paths, vertices, edge_ids, total));
    assert(!suurballe_solve(2, [SuurballeInputEdge { from: 0, to: 1, weight: -1 }], 0, 1, paths, vertices, edge_ids, total));
    let overflow: SuurballeInputEdge[2] = [
        SuurballeInputEdge { from: 0, to: 1, weight: SUURBALLE_MAX - 1 },
        SuurballeInputEdge { from: 0, to: 1, weight: SUURBALLE_MAX - 2 },
    ];
    assert(!suurballe_solve(2, overflow, 0, 1, paths, vertices, edge_ids, total));
    print("Goose Suurballe two edge-disjoint shortest paths: ok");
}
