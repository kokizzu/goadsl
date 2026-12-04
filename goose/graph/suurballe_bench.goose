import std;
import os;
import .suurballe;
import .min_cost_max_flow;

const SU_BENCH_SIDE: i64 = 12;
const SU_BENCH_SAMPLE_NS: i64 = 200000000;

fn su_bench_input(edges: SuurballeInputEdge[>..]&, flow_edges: CostFlowInput[>..]&) {
    for y in SU_BENCH_SIDE {
        for x in SU_BENCH_SIDE {
            let from = y * SU_BENCH_SIDE + x;
            if x + 1 < SU_BENCH_SIDE {
                let to = from + 1;
                let weight = 1 + (from * 7 + to * 3) % 9;
                edges.push(SuurballeInputEdge { from: from, to: to, weight: weight });
                edges.push(SuurballeInputEdge { from: to, to: from, weight: weight });
                flow_edges.push(CostFlowInput { from: from, to: to, capacity: 1, cost: weight });
                flow_edges.push(CostFlowInput { from: to, to: from, capacity: 1, cost: weight });
            }
            if y + 1 < SU_BENCH_SIDE {
                let to = from + SU_BENCH_SIDE;
                let weight = 1 + (from * 5 + to * 11) % 13;
                edges.push(SuurballeInputEdge { from: from, to: to, weight: weight });
                edges.push(SuurballeInputEdge { from: to, to: from, weight: weight });
                flow_edges.push(CostFlowInput { from: from, to: to, capacity: 1, cost: weight });
                flow_edges.push(CostFlowInput { from: to, to: from, capacity: 1, cost: weight });
            }
        }
    }
}

fn su_bench_measure_suurballe(edges: SuurballeInputEdge[:], expected: i64) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < SU_BENCH_SAMPLE_NS {
            let start = clock_ns();
            var paths: SuurballePath[>..] = [];
            var vertices: i64[>..] = [];
            var edge_ids: i64[>..] = [];
            var total: i64 = -1;
            let ok = suurballe_solve(SU_BENCH_SIDE * SU_BENCH_SIDE, edges, 0, SU_BENCH_SIDE * SU_BENCH_SIDE - 1, paths, vertices, edge_ids, total);
            elapsed += clock_ns() - start;
            assert(ok && paths.len == 2 && total == expected);
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn su_bench_measure_flow(edges: CostFlowInput[:], expected: i64) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < SU_BENCH_SAMPLE_NS {
            let start = clock_ns();
            var flow: i64 = 0;
            var cost: i64 = 0;
            let ok = min_cost_max_flow(SU_BENCH_SIDE * SU_BENCH_SIDE, edges, 0, SU_BENCH_SIDE * SU_BENCH_SIDE - 1, 2, flow, cost);
            elapsed += clock_ns() - start;
            assert(ok && flow == 2 && cost == expected);
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn su_bench_emit(name: u8[:], values: i64[3]) {
    var out: u8[>..] = [];
    for character in name { out.push(character); }
    out.push('\t');
    format(out, values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2])));
    out.push('\t');
    format(out, min(values[0], min(values[1], values[2])));
    out.push('\t');
    format(out, max(values[0], max(values[1], values[2])));
    out.push('\n');
    write_stdout(out);
}

fn main() {
    var edges: SuurballeInputEdge[>..] = [];
    var flow_edges: CostFlowInput[>..] = [];
    su_bench_input(edges, flow_edges);
    var expected_paths: SuurballePath[>..] = [];
    var expected_vertices: i64[>..] = [];
    var expected_edge_ids: i64[>..] = [];
    var expected: i64 = -1;
    assert(suurballe_solve(SU_BENCH_SIDE * SU_BENCH_SIDE, edges, 0, SU_BENCH_SIDE * SU_BENCH_SIDE - 1, expected_paths, expected_vertices, expected_edge_ids, expected));
    var flow: i64 = 0;
    var flow_cost: i64 = 0;
    assert(min_cost_max_flow(SU_BENCH_SIDE * SU_BENCH_SIDE, flow_edges, 0, SU_BENCH_SIDE * SU_BENCH_SIDE - 1, 2, flow, flow_cost));
    assert(flow == 2 && flow_cost == expected);
    su_bench_emit("Suurballe", su_bench_measure_suurballe(edges, expected));
    su_bench_emit("MinCostMaxFlow_2", su_bench_measure_flow(flow_edges, expected));
}
