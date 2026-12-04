import std;
import os;
import .strongly_connected_components;
import .kosaraju_scc;
import .gabow_scc;
import .scc_bench_common;

fn scc_bench_measure_tarjan(offsets: i64[:], edges: i64[:], expected_count: i64) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < SCC_BENCH_SAMPLE_NS {
            let start = clock_ns();
            var ids: i64[>..] = [];
            var component_offsets: i64[>..] = [];
            var component_vertices: i64[>..] = [];
            let ok = strongly_connected_components(SCC_BENCH_VERTEX_COUNT, offsets, edges, ids, component_offsets, component_vertices);
            elapsed += clock_ns() - start;
            assert(ok && ids.len == SCC_BENCH_VERTEX_COUNT && component_offsets.len == expected_count + 1 && component_vertices.len == SCC_BENCH_VERTEX_COUNT);
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn scc_bench_measure_kosaraju(offsets: i64[:], edges: i64[:], expected_count: i64) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < SCC_BENCH_SAMPLE_NS {
            let start = clock_ns();
            var ids: i64[>..] = [];
            var component_offsets: i64[>..] = [];
            var component_vertices: i64[>..] = [];
            let ok = kosaraju_strongly_connected_components(SCC_BENCH_VERTEX_COUNT, offsets, edges, ids, component_offsets, component_vertices);
            elapsed += clock_ns() - start;
            assert(ok && ids.len == SCC_BENCH_VERTEX_COUNT && component_offsets.len == expected_count + 1 && component_vertices.len == SCC_BENCH_VERTEX_COUNT);
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn scc_bench_measure_gabow(offsets: i64[:], edges: i64[:], expected_count: i64) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < SCC_BENCH_SAMPLE_NS {
            let start = clock_ns();
            var ids: i64[>..] = [];
            var component_offsets: i64[>..] = [];
            var component_vertices: i64[>..] = [];
            let ok = gabow_strongly_connected_components(SCC_BENCH_VERTEX_COUNT, offsets, edges, ids, component_offsets, component_vertices);
            elapsed += clock_ns() - start;
            assert(ok && ids.len == SCC_BENCH_VERTEX_COUNT && component_offsets.len == expected_count + 1 && component_vertices.len == SCC_BENCH_VERTEX_COUNT);
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn scc_bench_run(mode: i64, name: u8[:]) {
    var offsets: i64[>..] = [];
    var edges: i64[>..] = [];
    var expected_ids: i64[>..] = [];
    let expected_count = scc_bench_fixture(mode, offsets, edges, expected_ids);
    var tarjan_ids: i64[>..] = [];
    var tarjan_offsets: i64[>..] = [];
    var tarjan_vertices: i64[>..] = [];
    var kosaraju_ids: i64[>..] = [];
    var kosaraju_offsets: i64[>..] = [];
    var kosaraju_vertices: i64[>..] = [];
    var gabow_ids: i64[>..] = [];
    var gabow_offsets: i64[>..] = [];
    var gabow_vertices: i64[>..] = [];
    assert(strongly_connected_components(SCC_BENCH_VERTEX_COUNT, offsets, edges, tarjan_ids, tarjan_offsets, tarjan_vertices));
    assert(kosaraju_strongly_connected_components(SCC_BENCH_VERTEX_COUNT, offsets, edges, kosaraju_ids, kosaraju_offsets, kosaraju_vertices));
    assert(gabow_strongly_connected_components(SCC_BENCH_VERTEX_COUNT, offsets, edges, gabow_ids, gabow_offsets, gabow_vertices));
    assert(scc_bench_result_matches(tarjan_ids, tarjan_offsets, tarjan_vertices, expected_ids, expected_count));
    assert(scc_bench_result_matches(kosaraju_ids, kosaraju_offsets, kosaraju_vertices, expected_ids, expected_count));
    assert(scc_bench_result_matches(gabow_ids, gabow_offsets, gabow_vertices, expected_ids, expected_count));
    scc_bench_emit(name, "Tarjan", scc_bench_measure_tarjan(offsets, edges, expected_count));
    scc_bench_emit(name, "Kosaraju", scc_bench_measure_kosaraju(offsets, edges, expected_count));
    scc_bench_emit(name, "Gabow", scc_bench_measure_gabow(offsets, edges, expected_count));
}

fn main() {
    scc_bench_run(0, "Many components");
    scc_bench_run(1, "One large component");
}
