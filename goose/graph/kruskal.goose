import std;

const MAX_WEIGHT = 9223372036854775807;
const MIN_WEIGHT = -9223372036854775808;

struct WeightedEdge { from: i64, to: i64, weight: i64 }
struct KruskalNode { parent: i64, size: i64 }
struct KruskalDSU { nodes: KruskalNode[>..] }
struct WideSum { positive_high: u64, positive_low: u64, negative_high: u64, negative_low: u64 }

fn kruskal_less(a: WeightedEdge, b: WeightedEdge) -> bool {
    if a.weight != b.weight { return a.weight < b.weight; }
    if a.from != b.from { return a.from < b.from; }
    return a.to < b.to;
}

fn kruskal_sift_down(edges: WeightedEdge[>..]&, root_start: i64, end: i64) {
    var root = root_start;
    loop {
        let left = root * 2 + 1;
        if left >= end { break; }
        var largest = left;
        let right = left + 1;
        if right < end && kruskal_less(edges[largest], edges[right]) { largest = right; }
        if !kruskal_less(edges[root], edges[largest]) { break; }
        swap(edges[root], edges[largest]);
        root = largest;
    }
}

fn kruskal_heap_sort(edges: WeightedEdge[>..]&) {
    var start = edges.len / 2;
    while start > 0 {
        start -= 1;
        kruskal_sift_down(edges, start, edges.len);
    }
    var end = edges.len;
    while end > 1 {
        end -= 1;
        swap(edges[0], edges[end]);
        kruskal_sift_down(edges, 0, end);
    }
}

fn kruskal_find(set: KruskalDSU&, vertex: i64) -> i64 {
    var root = vertex;
    while set.nodes[root].parent != root {
        set.nodes[root].parent = set.nodes[set.nodes[root].parent].parent;
        root = set.nodes[root].parent;
    }
    return root;
}

fn kruskal_union(set: KruskalDSU&, a: i64, b: i64) -> bool {
    var root_a = kruskal_find(set, a);
    var root_b = kruskal_find(set, b);
    if root_a == root_b { return false; }
    if set.nodes[root_a].size < set.nodes[root_b].size { swap(root_a, root_b); }
    set.nodes[root_b].parent = root_a;
    set.nodes[root_a].size += set.nodes[root_b].size;
    return true;
}

fn kruskal_wide_add(high: u64&, low: u64&, value: u64) {
    let old_low = low;
    low += value;
    if low < old_low { high += 1; }
}

fn kruskal_sum_add(sum: WideSum&, value: i64) {
    if value >= 0 {
        kruskal_wide_add(sum.positive_high, sum.positive_low, value as u64);
    } else {
        let magnitude = (-(value + 1)) as u64 + 1;
        kruskal_wide_add(sum.negative_high, sum.negative_low, magnitude);
    }
}

fn kruskal_sum_to_i64(sum: WideSum&, result: i64&) -> bool {
    let min_magnitude: u64 = MAX_WEIGHT as u64 + 1;
    if sum.positive_high > sum.negative_high || sum.positive_high == sum.negative_high && sum.positive_low >= sum.negative_low {
        var borrow: u64 = 0;
        if sum.positive_low < sum.negative_low { borrow = 1; }
        let magnitude_low = sum.positive_low - sum.negative_low;
        let magnitude_high = sum.positive_high - sum.negative_high - borrow;
        if magnitude_high != 0 || magnitude_low > MAX_WEIGHT { return false; }
        result = magnitude_low as i64;
        return true;
    }
    var borrow: u64 = 0;
    if sum.negative_low < sum.positive_low { borrow = 1; }
    let magnitude_low = sum.negative_low - sum.positive_low;
    let magnitude_high = sum.negative_high - sum.positive_high - borrow;
    if magnitude_high != 0 || magnitude_low > min_magnitude { return false; }
    if magnitude_low == min_magnitude { result = MIN_WEIGHT; return true; }
    result = -(magnitude_low as i64);
    return true;
}

// Returns the minimum spanning forest of an undirected graph in weight order.
// Returns false for invalid endpoints or total-weight overflow; outputs change
// only after success.
fn kruskal(vertex_count: i64, edges: WeightedEdge[:], total_weight: i64&, forest: WeightedEdge[>..]&) -> bool {
    if vertex_count < 0 { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count { return false; }
    }
    var ordered: WeightedEdge[>..] = [];
    for edge in edges { ordered.push(edge); }
    kruskal_heap_sort(ordered);

    var set = KruskalDSU { nodes: [] };
    for vertex in vertex_count { set.nodes.push(KruskalNode { parent: vertex, size: 1 }); }
    var selected: WeightedEdge[>..] = [];
    var sum = WideSum { positive_high: 0, positive_low: 0, negative_high: 0, negative_low: 0 };
    for edge in ordered {
        if !kruskal_union(set, edge.from, edge.to) { continue; }
        kruskal_sum_add(sum, edge.weight);
        selected.push(edge);
    }

    var computed_weight = 0;
    if !kruskal_sum_to_i64(sum, computed_weight) { return false; }
    while forest.len > 0 { forest.pop(); }
    for edge in selected { forest.push(edge); }
    total_weight = computed_weight;
    return true;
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
    assert(kruskal(4, edges, total, forest));
    assert(total == 6 && forest.len == 3);
    assert(kruskal_less(forest[0], forest[1]) && kruskal_less(forest[1], forest[2]));

    let disconnected: WeightedEdge[>..] = [
        WeightedEdge { from: 0, to: 1, weight: -3 },
        WeightedEdge { from: 2, to: 3, weight: 8 },
        WeightedEdge { from: 0, to: 0, weight: -99 },
    ];
    assert(kruskal(5, disconnected, total, forest));
    assert(total == 5 && forest.len == 2);
    assert(kruskal(0, [], total, forest) && total == 0 && forest.len == 0);

    let balanced: WeightedEdge[>..] = [
        WeightedEdge { from: 0, to: 1, weight: MIN_WEIGHT },
        WeightedEdge { from: 1, to: 2, weight: -1 },
        WeightedEdge { from: 2, to: 3, weight: MAX_WEIGHT },
    ];
    assert(kruskal(4, balanced, total, forest) && total == -2 && forest.len == 3);

    let overflow: WeightedEdge[>..] = [
        WeightedEdge { from: 0, to: 1, weight: MAX_WEIGHT },
        WeightedEdge { from: 1, to: 2, weight: 1 },
    ];
    total = 73;
    assert(!kruskal(3, overflow, total, forest) && total == 73);
    let negative_overflow: WeightedEdge[>..] = [
        WeightedEdge { from: 0, to: 1, weight: MIN_WEIGHT },
        WeightedEdge { from: 1, to: 2, weight: -1 },
    ];
    assert(!kruskal(3, negative_overflow, total, forest) && total == 73);
    let invalid: WeightedEdge[>..] = [WeightedEdge { from: 0, to: 2, weight: 1 }];
    assert(!kruskal(2, invalid, total, forest) && total == 73);
    print("Goose Kruskal minimum spanning forest: ok");
}
