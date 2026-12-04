import std;
import os;
import .contraction_hierarchy;
import .bidirectional_dijkstra;
import .landmark_astar;

const CH_BENCH_SIDE: i64 = 24;
const CH_BENCH_SAMPLE_NS: i64 = 200000000;

root struct CHBenchAdjacency {
    head: i64[>..] = [],
    next: i64[>..] = [],
    to: i64[>..] = [],
    weight: i64[>..] = [],
}
struct CHBenchCandidate { vertex: i64, distance: i64 }

fn ch_bench_less(left: CHBenchCandidate, right: CHBenchCandidate) -> bool {
    if left.distance != right.distance { return left.distance < right.distance; }
    return left.vertex < right.vertex;
}

fn ch_bench_heap_push(heap: CHBenchCandidate[>..]&, value: CHBenchCandidate) {
    heap.push(value);
    var child = heap.len - 1;
    while child > 0 {
        let parent = (child - 1) / 2;
        if !ch_bench_less(heap[child], heap[parent]) { break; }
        swap(heap[child], heap[parent]);
        child = parent;
    }
}

fn ch_bench_heap_pop(heap: CHBenchCandidate[>..]&) -> CHBenchCandidate {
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
        if right < heap.len && ch_bench_less(heap[right], heap[left]) { best = right; }
        if !ch_bench_less(heap[best], heap[parent]) { break; }
        swap(heap[parent], heap[best]);
        parent = best;
    }
    return result;
}

fn ch_bench_input() -> CHInputEdge[>..] {
    var edges: CHInputEdge[>..] = [];
    for y in CH_BENCH_SIDE {
        for x in CH_BENCH_SIDE {
            let from = y * CH_BENCH_SIDE + x;
            if x + 1 < CH_BENCH_SIDE {
                let to = from + 1;
                let weight = 1 + (from * 7 + to * 3) % 9;
                edges.push(CHInputEdge { from: from, to: to, weight: weight });
                edges.push(CHInputEdge { from: to, to: from, weight: weight });
            }
            if y + 1 < CH_BENCH_SIDE {
                let to = from + CH_BENCH_SIDE;
                let weight = 1 + (from * 5 + to * 11) % 13;
                edges.push(CHInputEdge { from: from, to: to, weight: weight });
                edges.push(CHInputEdge { from: to, to: from, weight: weight });
            }
        }
    }
    return edges;
}

fn ch_bench_adjacency(result: CHBenchAdjacency&, vertex_count: i64, edges: CHInputEdge[:]) {
    result.head = [];
    result.next = [];
    result.to = [];
    result.weight = [];
    for _ in vertex_count { result.head.push(-1); }
    for edge in edges {
        result.to.push(edge.to);
        result.weight.push(edge.weight);
        result.next.push(result.head[edge.from]);
        result.head[edge.from] = result.to.len - 1;
    }
}

fn ch_bench_dijkstra(adjacency: CHBenchAdjacency&, vertex_count: i64, source: i64, target: i64) -> i64 {
    var distance: i64[>..] = [];
    for _ in vertex_count { distance.push(CH_MAX_DISTANCE); }
    distance[source] = 0;
    var heap: CHBenchCandidate[>..] = [];
    ch_bench_heap_push(heap, CHBenchCandidate { vertex: source, distance: 0 });
    while heap.len > 0 {
        let current = ch_bench_heap_pop(heap);
        if current.distance != distance[current.vertex] { continue; }
        if current.vertex == target { return current.distance; }
        var edge_id = adjacency.head[current.vertex];
        while edge_id >= 0 {
            let weight = adjacency.weight[edge_id];
            if current.distance <= CH_MAX_DISTANCE - weight {
                let candidate = current.distance + weight;
                let neighbor = adjacency.to[edge_id];
                if candidate < distance[neighbor] {
                    distance[neighbor] = candidate;
                    ch_bench_heap_push(heap, CHBenchCandidate { vertex: neighbor, distance: candidate });
                }
            }
            edge_id = adjacency.next[edge_id];
        }
    }
    return CH_MAX_DISTANCE;
}

fn ch_bench_median(values: i64[3]) -> i64 {
    return values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2]));
}

fn ch_bench_measure_hierarchy(index: ContractionHierarchy&, sources: i64[:], targets: i64[:], expected: i64[:]) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        var checksum: i64 = 0;
        var expected_checksum: i64 = 0;
        while elapsed < CH_BENCH_SAMPLE_NS {
            let query = operations % sources.len;
            var distance: i64 = -1;
            let start = clock_ns();
            let ok = contraction_hierarchy_distance(index, sources[query], targets[query], distance);
            elapsed += clock_ns() - start;
            assert(ok);
            checksum += distance;
            expected_checksum += expected[query];
            operations += 1;
        }
        assert(checksum == expected_checksum);
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn ch_bench_measure_dijkstra(adjacency: CHBenchAdjacency&, vertex_count: i64, sources: i64[:], targets: i64[:], expected: i64[:]) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        var checksum: i64 = 0;
        var expected_checksum: i64 = 0;
        while elapsed < CH_BENCH_SAMPLE_NS {
            let query = operations % sources.len;
            let start = clock_ns();
            let distance = ch_bench_dijkstra(adjacency, vertex_count, sources[query], targets[query]);
            elapsed += clock_ns() - start;
            checksum += distance;
            expected_checksum += expected[query];
            operations += 1;
        }
        assert(checksum == expected_checksum);
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn ch_bench_measure_bidirectional(graph: BidirectionalGraph&, sources: i64[:], targets: i64[:], expected: i64[:]) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        var checksum: i64 = 0;
        var expected_checksum: i64 = 0;
        while elapsed < CH_BENCH_SAMPLE_NS {
            let query = operations % sources.len;
            var distance: i64 = -1;
            let start = clock_ns();
            let ok = bidirectional_dijkstra_distance(graph, sources[query], targets[query], distance);
            elapsed += clock_ns() - start;
            assert(ok);
            checksum += distance;
            expected_checksum += expected[query];
            operations += 1;
        }
        assert(checksum == expected_checksum);
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn ch_bench_measure_landmarks(index: LandmarkIndex&, sources: i64[:], targets: i64[:], expected: i64[:]) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        var checksum: i64 = 0;
        var expected_checksum: i64 = 0;
        while elapsed < CH_BENCH_SAMPLE_NS {
            let query = operations % sources.len;
            var distance: i64 = -1;
            let start = clock_ns();
            let ok = landmark_astar_distance(index, sources[query], targets[query], distance);
            elapsed += clock_ns() - start;
            assert(ok);
            checksum += distance;
            expected_checksum += expected[query];
            operations += 1;
        }
        assert(checksum == expected_checksum);
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn ch_bench_append_text(out: u8[>..]&, text: u8[:]) {
    for index in text.len { out.push(text[index]); }
}

fn ch_bench_emit_row(name: u8[:], values: i64[3]) {
    var out: u8[>..] = [];
    ch_bench_append_text(out, "Goose");
    out.push('\t');
    ch_bench_append_text(out, name);
    out.push('\t');
    format(out, ch_bench_median(values));
    out.push('\t');
    format(out, min(values[0], min(values[1], values[2])));
    out.push('\t');
    format(out, max(values[0], max(values[1], values[2])));
    out.push('\n');
    write_stdout(out);
}

fn main() {
    let vertex_count = CH_BENCH_SIDE * CH_BENCH_SIDE;
    let edges = ch_bench_input();
    var index = ContractionHierarchy {};
    assert(contraction_hierarchy_init(index, vertex_count, edges));
    var bidirectional_edges: BDInputEdge[>..] = [];
    for edge in edges { bidirectional_edges.push(BDInputEdge { from: edge.from, to: edge.to, weight: edge.weight }); }
    var bidirectional = BidirectionalGraph {};
    assert(bidirectional_graph_init(bidirectional, vertex_count, bidirectional_edges));
    var landmark_edges: ALTInputEdge[>..] = [];
    for edge in edges { landmark_edges.push(ALTInputEdge { from: edge.from, to: edge.to, weight: edge.weight }); }
    let landmark_vertices: i64[>..] = [0, CH_BENCH_SIDE - 1, vertex_count - CH_BENCH_SIDE, vertex_count - 1];
    var landmark_index = LandmarkIndex {};
    assert(landmark_index_init(landmark_index, vertex_count, landmark_edges, landmark_vertices));
    var adjacency = CHBenchAdjacency {};
    ch_bench_adjacency(adjacency, vertex_count, edges);
    var sources: i64[>..] = [];
    var targets: i64[>..] = [];
    var expected: i64[>..] = [];
    for query in 128 {
        let source = query * 37 % vertex_count;
        let target = vertex_count - 1 - source;
        sources.push(source);
        targets.push(target);
        let want = ch_bench_dijkstra(adjacency, vertex_count, source, target);
        var got: i64 = -1;
        assert(contraction_hierarchy_distance(index, source, target, got) && got == want);
        assert(bidirectional_dijkstra_distance(bidirectional, source, target, got) && got == want);
        assert(landmark_astar_distance(landmark_index, source, target, got) && got == want);
        expected.push(want);
    }

    let hierarchy_samples = ch_bench_measure_hierarchy(index, sources, targets, expected);
    let bidirectional_samples = ch_bench_measure_bidirectional(bidirectional, sources, targets, expected);
    let landmark_samples = ch_bench_measure_landmarks(landmark_index, sources, targets, expected);
    let dijkstra_samples = ch_bench_measure_dijkstra(adjacency, vertex_count, sources, targets, expected);
    print("language\talgorithm\tmedian_ns_op\tmin_ns_op\tmax_ns_op");
    ch_bench_emit_row("Contraction hierarchy N=576", hierarchy_samples);
    ch_bench_emit_row("Bidirectional Dijkstra N=576", bidirectional_samples);
    ch_bench_emit_row("Landmark A* N=576", landmark_samples);
    ch_bench_emit_row("Dijkstra N=576", dijkstra_samples);
}
