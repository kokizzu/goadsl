import std;
import os;
import .yen_k_shortest;

const YEN_BENCH_SIDE: i64 = 12;
const YEN_BENCH_K: i64 = 8;
const YEN_BENCH_SAMPLE_NS: i64 = 200000000;

fn yen_bench_input(edges: YenInputEdge[>..]&) {
    for y in YEN_BENCH_SIDE {
        for x in YEN_BENCH_SIDE {
            let from = y * YEN_BENCH_SIDE + x;
            if x + 1 < YEN_BENCH_SIDE {
                let to = from + 1;
                let weight = 1 + (from * 7 + to * 3) % 9;
                edges.push(YenInputEdge { from: from, to: to, weight: weight });
                edges.push(YenInputEdge { from: to, to: from, weight: weight });
            }
            if y + 1 < YEN_BENCH_SIDE {
                let to = from + YEN_BENCH_SIDE;
                let weight = 1 + (from * 5 + to * 11) % 13;
                edges.push(YenInputEdge { from: from, to: to, weight: weight });
                edges.push(YenInputEdge { from: to, to: from, weight: weight });
            }
        }
    }
}

fn yen_bench_checksum(paths: YenPath[:], vertices: i64[:]) -> i64 {
    var checksum: i64 = 0;
    for path_id in paths.len {
        let path = paths[path_id];
        checksum += path.distance * 31;
        for index in path.length { checksum += vertices[path.offset + index] + 1; }
    }
    return checksum;
}

fn yen_bench_measure(graph: YenGraph&, expected: i64) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < YEN_BENCH_SAMPLE_NS {
            let start = clock_ns();
            var paths: YenPath[>..] = [];
            var vertices: i64[>..] = [];
            let ok = yen_k_shortest_loopless_paths(graph, 0, YEN_BENCH_SIDE * YEN_BENCH_SIDE - 1, YEN_BENCH_K, paths, vertices);
            elapsed += clock_ns() - start;
            assert(ok && paths.len == YEN_BENCH_K);
            assert(yen_bench_checksum(paths, vertices) == expected);
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn yen_bench_emit(values: i64[3]) {
    var out: u8[>..] = [];
    format(out, values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2])));
    out.push('\t');
    format(out, min(values[0], min(values[1], values[2])));
    out.push('\t');
    format(out, max(values[0], max(values[1], values[2])));
    out.push('\n');
    write_stdout(out);
}

fn main() {
    var input: YenInputEdge[>..] = [];
    yen_bench_input(input);
    var graph = YenGraph {};
    assert(yen_graph_init(graph, YEN_BENCH_SIDE * YEN_BENCH_SIDE, input));
    var expected_paths: YenPath[>..] = [];
    var expected_vertices: i64[>..] = [];
    assert(yen_k_shortest_loopless_paths(graph, 0, YEN_BENCH_SIDE * YEN_BENCH_SIDE - 1, YEN_BENCH_K, expected_paths, expected_vertices));
    assert(expected_paths.len == YEN_BENCH_K);
    let expected = yen_bench_checksum(expected_paths, expected_vertices);
    yen_bench_emit(yen_bench_measure(graph, expected));
}
