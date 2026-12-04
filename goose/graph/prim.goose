import std;
import .kruskal;

struct PrimArc { edge_index: i64, next: i64 }
root struct PrimHeap { values: i64[>..], positions: i64[>..] }

fn prim_vertex_less(left: i64, right: i64, best_edge: i64[:], edges: WeightedEdge[:]) -> bool {
    let left_edge = edges[best_edge[left]];
    let right_edge = edges[best_edge[right]];
    if kruskal_less(left_edge, right_edge) { return true; }
    if kruskal_less(right_edge, left_edge) { return false; }
    return left < right;
}

fn prim_heap_push_or_decrease(heap: PrimHeap&, vertex: i64, best_edge: i64[:], edges: WeightedEdge[:]) {
    var child = heap.positions[vertex];
    if child < 0 {
        heap.values.push(vertex);
        child = heap.values.len - 1;
        heap.positions[vertex] = child;
    }
    while child > 0 {
        let parent = (child - 1) / 2;
        if !prim_vertex_less(heap.values[child], heap.values[parent], best_edge, edges) { break; }
        swap(heap.values[child], heap.values[parent]);
        heap.positions[heap.values[child]] = child;
        heap.positions[heap.values[parent]] = parent;
        child = parent;
    }
}

fn prim_heap_pop(heap: PrimHeap&, best_edge: i64[:], edges: WeightedEdge[:]) -> i64 {
    let result = heap.values[0];
    let last = heap.values.pop();
    heap.positions[result] = -1;
    if heap.values.len == 0 { return result; }
    heap.values[0] = last;
    heap.positions[last] = 0;
    var parent = 0;
    loop {
        let left = parent * 2 + 1;
        if left >= heap.values.len { break; }
        var best = left;
        let right = left + 1;
        if right < heap.values.len && prim_vertex_less(heap.values[right], heap.values[left], best_edge, edges) { best = right; }
        if !prim_vertex_less(heap.values[best], heap.values[parent], best_edge, edges) { break; }
        swap(heap.values[parent], heap.values[best]);
        heap.positions[heap.values[parent]] = parent;
        heap.positions[heap.values[best]] = best;
        parent = best;
    }
    return result;
}

fn prim_offer_neighbors(vertex: i64, head: i64[:], arcs: PrimArc[:], edges: WeightedEdge[:], visited: bool[:], best_edge: i64[>..]&, heap: PrimHeap&) {
    var arc = head[vertex];
    while arc >= 0 {
        let edge_index = arcs[arc].edge_index;
        let edge = edges[edge_index];
        var neighbor = edge.from;
        if neighbor == vertex { neighbor = edge.to; }
        if !visited[neighbor] {
            let old_edge = best_edge[neighbor];
            if old_edge < 0 || kruskal_less(edge, edges[old_edge]) {
                best_edge[neighbor] = edge_index;
                prim_heap_push_or_decrease(heap, neighbor, best_edge, edges);
            }
        }
        arc = arcs[arc].next;
    }
}

// Returns a minimum spanning forest and total weight. Invalid endpoints or a
// total outside int64 return false without changing the outputs.
fn prim(vertex_count: i64, edges: WeightedEdge[:], total_weight: i64&, forest: WeightedEdge[>..]&) -> bool {
    if vertex_count < 0 { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count { return false; }
    }

    var head: i64[>..] = [];
    var visited: bool[>..] = [];
    var best_edge: i64[>..] = [];
    for _ in vertex_count {
        head.push(-1);
        visited.push(false);
        best_edge.push(-1);
    }
    var arcs: PrimArc[>..] = [];
    for edge_index in edges.len {
        let edge = edges[edge_index];
        arcs.push(PrimArc { edge_index: edge_index, next: head[edge.from] });
        head[edge.from] = arcs.len - 1;
        arcs.push(PrimArc { edge_index: edge_index, next: head[edge.to] });
        head[edge.to] = arcs.len - 1;
    }

    var selected: WeightedEdge[>..] = [];
    var sum = WideSum { positive_high: 0, positive_low: 0, negative_high: 0, negative_low: 0 };
    var heap = PrimHeap { values: [], positions: [] };
    for _ in vertex_count { heap.positions.push(-1); }
    for start in vertex_count {
        if visited[start] { continue; }
        visited[start] = true;
        prim_offer_neighbors(start, head, arcs, edges, visited, best_edge, heap);
        while heap.values.len > 0 {
            let vertex = prim_heap_pop(heap, best_edge, edges);
            if visited[vertex] { continue; }
            visited[vertex] = true;
            let edge_index = best_edge[vertex];
            best_edge[vertex] = -1;
            let edge = edges[edge_index];
            selected.push(edge);
            kruskal_sum_add(sum, edge.weight);
            prim_offer_neighbors(vertex, head, arcs, edges, visited, best_edge, heap);
        }
    }

    var computed_weight = 0;
    if !kruskal_sum_to_i64(sum, computed_weight) { return false; }
    kruskal_heap_sort(selected);
    while forest.len > 0 { forest.pop(); }
    for edge in selected { forest.push(edge); }
    total_weight = computed_weight;
    return true;
}

fn prim_same_edges(left: WeightedEdge[:], right: WeightedEdge[:]) -> bool {
    if left.len != right.len { return false; }
    for index in left.len {
        if left[index].from != right[index].from || left[index].to != right[index].to || left[index].weight != right[index].weight { return false; }
    }
    return true;
}

fn prim_test_next(state: u64&) -> u64 {
    state += 0x9e3779b97f4a7c15;
    var value = state;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn main() {
    let edges: WeightedEdge[>..] = [
        WeightedEdge { from: 0, to: 1, weight: 1 },
        WeightedEdge { from: 0, to: 2, weight: 4 },
        WeightedEdge { from: 1, to: 2, weight: 2 },
        WeightedEdge { from: 1, to: 3, weight: 5 },
        WeightedEdge { from: 2, to: 3, weight: 3 },
        WeightedEdge { from: 1, to: 0, weight: 1 },
        WeightedEdge { from: 2, to: 2, weight: -10 },
    ];
    var total = -1;
    var forest: WeightedEdge[>..] = [];
    assert(prim(4, edges, total, forest));
    assert(total == 6 && forest.len == 3);

    let disconnected: WeightedEdge[>..] = [
        WeightedEdge { from: 0, to: 1, weight: -3 },
        WeightedEdge { from: 2, to: 3, weight: 8 },
        WeightedEdge { from: 0, to: 0, weight: -99 },
    ];
    assert(prim(5, disconnected, total, forest));
    assert(total == 5 && forest.len == 2);
    assert(prim(0, [], total, forest) && total == 0 && forest.len == 0);

    let balanced: WeightedEdge[>..] = [
        WeightedEdge { from: 0, to: 1, weight: -9223372036854775808 },
        WeightedEdge { from: 1, to: 2, weight: -1 },
        WeightedEdge { from: 2, to: 3, weight: 9223372036854775807 },
    ];
    assert(prim(4, balanced, total, forest) && total == -2 && forest.len == 3);
    let overflow: WeightedEdge[>..] = [
        WeightedEdge { from: 0, to: 1, weight: 9223372036854775807 },
        WeightedEdge { from: 1, to: 2, weight: 1 },
    ];
    total = 73;
    assert(!prim(3, overflow, total, forest) && total == 73);
    let invalid: WeightedEdge[>..] = [WeightedEdge { from: 0, to: 2, weight: 1 }];
    assert(!prim(2, invalid, total, forest) && total == 73);

    var state: u64 = 20261204;
    for _ in 128 {
        let vertex_count = (prim_test_next(state) % 8) as i64 + 1;
        let edge_count = (prim_test_next(state) % 40) as i64;
        var random_edges: WeightedEdge[>..] = [];
        for _ in edge_count {
            random_edges.push(WeightedEdge {
                from: (prim_test_next(state) % vertex_count as u64) as! i64,
                to: (prim_test_next(state) % vertex_count as u64) as! i64,
                weight: (prim_test_next(state) % 101) as i64 - 50,
            });
        }
        var expected_weight = 0;
        var expected_forest: WeightedEdge[>..] = [];
        assert(kruskal(vertex_count, random_edges, expected_weight, expected_forest));
        assert(prim(vertex_count, random_edges, total, forest));
        assert(total == expected_weight && forest.len == expected_forest.len);
        var set = KruskalDSU { nodes: [] };
        for vertex in vertex_count { set.nodes.push(KruskalNode { parent: vertex, size: 1 }); }
        for edge in forest { assert(kruskal_union(set, edge.from, edge.to)); }
    }
    print("Goose Prim minimum spanning forest: ok");
}
