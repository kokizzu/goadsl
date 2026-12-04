import std;
import os;

const MAX_FLOW_BENCH_SAMPLE_NS: i64 = 200000000;

struct MaxFlowBenchArc { from: i64, to: i64, capacity: i64 }

fn max_flow_bench_fixture(layers: i64, width: i64, edges: MaxFlowBenchArc[>..]&) -> i64 {
    let sink = 1 + layers * width;
    var source_capacity: i64 = 0;
    var sink_capacity: i64 = 0;
    for vertex in width {
        let capacity = 1 + (vertex * 37 + 17) % 100;
        edges.push(MaxFlowBenchArc { from: 0, to: 1 + vertex, capacity: capacity });
        source_capacity += capacity;
    }
    let internal_capacity = 100 * width + 1;
    for layer in layers {
        if layer + 1 == layers { break; }
        let from_base = 1 + layer * width;
        let to_base = from_base + width;
        for from in width {
            for to in width {
                edges.push(MaxFlowBenchArc {
                    from: from_base + from,
                    to: to_base + to,
                    capacity: internal_capacity,
                });
            }
        }
    }
    let last_base = 1 + (layers - 1) * width;
    for vertex in width {
        let capacity = 1 + (vertex * 53 + 29) % 100;
        edges.push(MaxFlowBenchArc { from: last_base + vertex, to: sink, capacity: capacity });
        sink_capacity += capacity;
    }
    return min(source_capacity, sink_capacity);
}

fn max_flow_bench_median(values: i64[3]) -> i64 {
    return values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2]));
}

fn max_flow_bench_append(out: u8[>..]&, value: u8[:]) {
    for index in value.len { out.push(value[index]); }
}

fn max_flow_bench_emit(algorithm: u8[:], workload: u8[:], values: i64[3]) {
    var out: u8[>..] = [];
    max_flow_bench_append(out, "Goose"); out.push('\t');
    max_flow_bench_append(out, workload); out.push('\t');
    max_flow_bench_append(out, algorithm); out.push('\t');
    format(out, max_flow_bench_median(values)); out.push('\t');
    format(out, min(values[0], min(values[1], values[2]))); out.push('\t');
    format(out, max(values[0], max(values[1], values[2]))); out.push('\n');
    write_stdout(out);
}
