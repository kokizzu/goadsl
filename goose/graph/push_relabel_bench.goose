import std;
import os;
import .push_relabel;
import .max_flow_bench_common;

fn max_flow_bench_measure_push_relabel(vertex_count: i64, edges: FlowEdge[:], sink: i64, expected: i64) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < MAX_FLOW_BENCH_SAMPLE_NS {
            let start = clock_ns();
            var flow: i64 = 0;
            let ok = push_relabel(vertex_count, edges, 0, sink, flow);
            elapsed += clock_ns() - start;
            assert(ok && flow == expected);
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn max_flow_bench_run_push_relabel(layers: i64, width: i64, name: u8[:]) {
    var arcs: MaxFlowBenchArc[>..] = [];
    let expected = max_flow_bench_fixture(layers, width, arcs);
    var edges: FlowEdge[>..] = [];
    for arc in arcs {
        edges.push(FlowEdge { from: arc.from, to: arc.to, capacity: arc.capacity });
    }
    let vertex_count = 2 + layers * width;
    let sink = vertex_count - 1;
    var flow: i64 = -1;
    assert(push_relabel(vertex_count, edges, 0, sink, flow) && flow == expected);
    max_flow_bench_emit("Highest-label push-relabel", name, max_flow_bench_measure_push_relabel(vertex_count, edges, sink, expected));
}

fn main() {
    max_flow_bench_run_push_relabel(8, 32, "Dense layered 8x32");
    max_flow_bench_run_push_relabel(64, 8, "Sparse layered 64x8");
}
