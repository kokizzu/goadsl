import std;
import os;
import .floyd_warshall;
import .johnson;

const APSP_BENCH_VERTICES: i64 = 256;
const APSP_BENCH_SAMPLE_NS: i64 = 1000000000;

fn apsp_bench_splitmix(state: u64&) -> u64 {
    state += 0x9e3779b97f4a7c15;
    var value = state;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn apsp_bench_add_edge(from: i64, to: i64, state: u64&, potential: i64[:], present: bool[>..]&, floyd_edges: FloydEdge[>..]&, johnson_edges: WeightedEdge[>..]&) {
    let index = from * APSP_BENCH_VERTICES + to;
    assert(!present[index]);
    present[index] = true;
    let reduced_cost = (apsp_bench_splitmix(state) % 20 + 1) as! i64;
    let weight = reduced_cost + potential[to] - potential[from];
    floyd_edges.push(FloydEdge { from: from, to: to, weight: weight });
    johnson_edges.push(WeightedEdge { from: from, to: to, weight: weight });
}

fn apsp_bench_input(edge_count: i64, floyd_edges: FloydEdge[>..]&, johnson_edges: WeightedEdge[>..]&) {
    var state: u64 = 20261205;
    var potential: i64[>..] = [];
    for vertex in APSP_BENCH_VERTICES { potential.push(vertex * 17 - 1000); }
    var present: bool[>..] = [];
    for _ in APSP_BENCH_VERTICES * APSP_BENCH_VERTICES { present.push(false); }
    for from in APSP_BENCH_VERTICES {
        apsp_bench_add_edge(from, (from + 1) % APSP_BENCH_VERTICES, state, potential, present, floyd_edges, johnson_edges);
    }
    while floyd_edges.len < edge_count {
        let from = (apsp_bench_splitmix(state) % APSP_BENCH_VERTICES as u64) as! i64;
        let to = (apsp_bench_splitmix(state) % APSP_BENCH_VERTICES as u64) as! i64;
        if from == to || present[from * APSP_BENCH_VERTICES + to] { continue; }
        apsp_bench_add_edge(from, to, state, potential, present, floyd_edges, johnson_edges);
    }
}

fn apsp_bench_same_distances(left: i64[:], right: i64[:]) -> bool {
    if left.len != APSP_BENCH_VERTICES * APSP_BENCH_VERTICES || right.len != left.len { return false; }
    for index in left.len { if left[index] != right[index] { return false; } }
    for vertex in APSP_BENCH_VERTICES {
        if left[vertex * APSP_BENCH_VERTICES + vertex] != 0 { return false; }
    }
    return true;
}

fn apsp_bench_edge_checksum(edges: WeightedEdge[:]) -> u64 {
    var checksum: u64 = 14695981039346656037;
    for index in edges.len {
        let edge = edges[index];
        checksum = (checksum ^ (edge.from as! u64)) * 1099511628211;
        checksum = (checksum ^ (edge.to as! u64)) * 1099511628211;
        var weight_code: u64 = 0;
        if edge.weight < 0 {
            weight_code = ((-edge.weight) as! u64) * 2 - 1;
        } else {
            weight_code = (edge.weight as! u64) * 2;
        }
        checksum = (checksum ^ weight_code) * 1099511628211;
    }
    return checksum;
}

fn apsp_bench_measure_floyd(edges: FloydEdge[:]) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        var distances: i64[>..] = [];
        while elapsed < APSP_BENCH_SAMPLE_NS {
            let start = clock_ns();
            let ok = floyd_warshall(APSP_BENCH_VERTICES, edges, distances);
            elapsed += clock_ns() - start;
            assert(ok && distances.len == APSP_BENCH_VERTICES * APSP_BENCH_VERTICES);
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn apsp_bench_measure_johnson(edges: WeightedEdge[:]) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        var distances: i64[>..] = [];
        while elapsed < APSP_BENCH_SAMPLE_NS {
            let start = clock_ns();
            let ok = johnson(APSP_BENCH_VERTICES, edges, distances);
            elapsed += clock_ns() - start;
            assert(ok && distances.len == APSP_BENCH_VERTICES * APSP_BENCH_VERTICES);
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn apsp_bench_median(values: i64[3]) -> i64 {
    return values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2]));
}

fn apsp_bench_append(out: u8[>..]&, value: u8[:]) {
    for index in value.len { out.push(value[index]); }
}

fn apsp_bench_emit(workload: u8[:], method: u8[:], values: i64[3]) {
    var out: u8[>..] = [];
    apsp_bench_append(out, "Goose"); out.push('\t');
    apsp_bench_append(out, workload); out.push('\t');
    apsp_bench_append(out, method); out.push('\t');
    format(out, apsp_bench_median(values)); out.push('\t');
    format(out, min(values[0], min(values[1], values[2]))); out.push('\t');
    format(out, max(values[0], max(values[1], values[2]))); out.push('\n');
    write_stdout(out);
}

fn apsp_bench_run(name: u8[:], edge_count: i64) {
    var floyd_edges: FloydEdge[>..] = [];
    var johnson_edges: WeightedEdge[>..] = [];
    apsp_bench_input(edge_count, floyd_edges, johnson_edges);
    if edge_count == APSP_BENCH_VERTICES * 8 {
        assert(apsp_bench_edge_checksum(johnson_edges) == 0x8c3cb03f81e3b2db);
    } else {
        assert(edge_count == APSP_BENCH_VERTICES * 48);
        assert(apsp_bench_edge_checksum(johnson_edges) == 0xd313cb6fee61c8cf);
    }
    var floyd_distances: i64[>..] = [];
    var johnson_distances: i64[>..] = [];
    assert(floyd_warshall(APSP_BENCH_VERTICES, floyd_edges, floyd_distances));
    assert(johnson(APSP_BENCH_VERTICES, johnson_edges, johnson_distances));
    assert(apsp_bench_same_distances(floyd_distances, johnson_distances));
    apsp_bench_emit(name, "Floyd-Warshall", apsp_bench_measure_floyd(floyd_edges));
    apsp_bench_emit(name, "Johnson", apsp_bench_measure_johnson(johnson_edges));
}

fn main() {
    apsp_bench_run("Sparse (V=256, E=2,048)", APSP_BENCH_VERTICES * 8);
    apsp_bench_run("Dense (V=256, E=12,288)", APSP_BENCH_VERTICES * 48);
}
