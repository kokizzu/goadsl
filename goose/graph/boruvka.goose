import std;
import .kruskal;

// Returns a minimum spanning forest and total weight. Invalid endpoints or a
// total outside int64 return false without changing the outputs.
fn boruvka(vertex_count: i64, edges: WeightedEdge[:], total_weight: i64&, forest: WeightedEdge[>..]&) -> bool {
    if vertex_count < 0 { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count { return false; }
    }

    var set = KruskalDSU { nodes: [] };
    for vertex in vertex_count { set.nodes.push(KruskalNode { parent: vertex, size: 1 }); }
    var selected: WeightedEdge[>..] = [];
    var sum = WideSum { positive_high: 0, positive_low: 0, negative_high: 0, negative_low: 0 };
    var cheapest: i64[>..] = [];
    var roots: i64[>..] = [];
    for _ in vertex_count { cheapest.push(-1); }
    loop {
        while roots.len > 0 { roots.pop(); }
        for edge_index in edges.len {
            let edge = edges[edge_index];
            let from_root = kruskal_find(set, edge.from);
            let to_root = kruskal_find(set, edge.to);
            if from_root == to_root { continue; }
            if cheapest[from_root] < 0 {
                roots.push(from_root);
                cheapest[from_root] = edge_index;
            } else if kruskal_less(edge, edges[cheapest[from_root]]) { cheapest[from_root] = edge_index; }
            if cheapest[to_root] < 0 {
                roots.push(to_root);
                cheapest[to_root] = edge_index;
            } else if kruskal_less(edge, edges[cheapest[to_root]]) { cheapest[to_root] = edge_index; }
        }

        var merged = false;
        for root in roots {
            let edge_index = cheapest[root];
            cheapest[root] = -1;
            let edge = edges[edge_index];
            if !kruskal_union(set, edge.from, edge.to) { continue; }
            selected.push(edge);
            kruskal_sum_add(sum, edge.weight);
            merged = true;
        }
        if !merged { break; }
    }

    var computed_weight = 0;
    if !kruskal_sum_to_i64(sum, computed_weight) { return false; }
    kruskal_heap_sort(selected);
    while forest.len > 0 { forest.pop(); }
    for edge in selected { forest.push(edge); }
    total_weight = computed_weight;
    return true;
}

fn boruvka_same_edges(left: WeightedEdge[:], right: WeightedEdge[:]) -> bool {
    if left.len != right.len { return false; }
    for index in left.len {
        if left[index].from != right[index].from || left[index].to != right[index].to || left[index].weight != right[index].weight { return false; }
    }
    return true;
}

fn boruvka_test_next(state: u64&) -> u64 {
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
    assert(boruvka(4, edges, total, forest));
    assert(total == 6 && forest.len == 3);
    assert(kruskal_less(forest[0], forest[1]) && kruskal_less(forest[1], forest[2]));

    let disconnected: WeightedEdge[>..] = [
        WeightedEdge { from: 0, to: 1, weight: -3 },
        WeightedEdge { from: 2, to: 3, weight: 8 },
        WeightedEdge { from: 0, to: 0, weight: -99 },
    ];
    assert(boruvka(5, disconnected, total, forest));
    assert(total == 5 && forest.len == 2);
    assert(boruvka(0, [], total, forest) && total == 0 && forest.len == 0);

    let balanced: WeightedEdge[>..] = [
        WeightedEdge { from: 0, to: 1, weight: -9223372036854775808 },
        WeightedEdge { from: 1, to: 2, weight: -1 },
        WeightedEdge { from: 2, to: 3, weight: 9223372036854775807 },
    ];
    assert(boruvka(4, balanced, total, forest) && total == -2 && forest.len == 3);

    let overflow: WeightedEdge[>..] = [
        WeightedEdge { from: 0, to: 1, weight: 9223372036854775807 },
        WeightedEdge { from: 1, to: 2, weight: 1 },
    ];
    total = 73;
    assert(!boruvka(3, overflow, total, forest) && total == 73);
    let invalid: WeightedEdge[>..] = [WeightedEdge { from: 0, to: 2, weight: 1 }];
    assert(!boruvka(2, invalid, total, forest) && total == 73);

    var state: u64 = 19901103;
    for _ in 128 {
        let vertex_count = (boruvka_test_next(state) % 8) as i64 + 1;
        let edge_count = (boruvka_test_next(state) % 40) as i64;
        var random_edges: WeightedEdge[>..] = [];
        for _ in edge_count {
            random_edges.push(WeightedEdge {
                from: (boruvka_test_next(state) % vertex_count as u64) as! i64,
                to: (boruvka_test_next(state) % vertex_count as u64) as! i64,
                weight: (boruvka_test_next(state) % 101) as i64 - 50,
            });
        }
        var expected_weight = 0;
        var expected_forest: WeightedEdge[>..] = [];
        assert(kruskal(vertex_count, random_edges, expected_weight, expected_forest));
        assert(boruvka(vertex_count, random_edges, total, forest));
        assert(total == expected_weight && boruvka_same_edges(forest, expected_forest));
    }
    print("Goose Boruvka minimum spanning forest: ok");
}
