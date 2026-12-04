import std;
import os;
import .kruskal;
import .boruvka;
import .prim;

const MST_BENCH_VERTICES: i64 = 4096;
const MST_BENCH_EDGES: i64 = 32768;
const MST_BENCH_SAMPLE_NS: i64 = 200000000;

fn mst_splitmix(state: u64&) -> u64 {
    state += 0x9e3779b97f4a7c15;
    var value = state;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn mst_benchmark_input() -> WeightedEdge[>..] {
    var state: u64 = 20261204;
    var edges: WeightedEdge[>..] = [];
    for vertex in MST_BENCH_VERTICES - 1 {
        edges.push(WeightedEdge { from: vertex, to: vertex + 1, weight: (mst_splitmix(state) % 2000000001) as! i64 - 1000000000 });
    }
    while edges.len < MST_BENCH_EDGES {
        edges.push(WeightedEdge {
            from: (mst_splitmix(state) % MST_BENCH_VERTICES as u64) as! i64,
            to: (mst_splitmix(state) % MST_BENCH_VERTICES as u64) as! i64,
            weight: (mst_splitmix(state) % 2000000001) as! i64 - 1000000000,
        });
    }
    return edges;
}

fn mst_same_edges(left: WeightedEdge[:], right: WeightedEdge[:]) -> bool {
    if left.len != right.len { return false; }
    for index in left.len {
        if left[index].from != right[index].from || left[index].to != right[index].to || left[index].weight != right[index].weight { return false; }
    }
    return true;
}

fn mst_measure_boruvka(edges: WeightedEdge[:], want_weight: i64, want_forest: WeightedEdge[:]) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        var total = 0;
        var forest: WeightedEdge[>..] = [];
        while elapsed < MST_BENCH_SAMPLE_NS {
            let start = clock_ns();
            let ok = boruvka(MST_BENCH_VERTICES, edges, total, forest);
            elapsed += clock_ns() - start;
            assert(ok && total == want_weight && mst_same_edges(forest, want_forest));
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn mst_measure_kruskal(edges: WeightedEdge[:], want_weight: i64, want_forest: WeightedEdge[:]) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        var total = 0;
        var forest: WeightedEdge[>..] = [];
        while elapsed < MST_BENCH_SAMPLE_NS {
            let start = clock_ns();
            let ok = kruskal(MST_BENCH_VERTICES, edges, total, forest);
            elapsed += clock_ns() - start;
            assert(ok && total == want_weight && mst_same_edges(forest, want_forest));
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn mst_measure_prim(edges: WeightedEdge[:], want_weight: i64, want_forest: WeightedEdge[:]) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        var total = 0;
        var forest: WeightedEdge[>..] = [];
        while elapsed < MST_BENCH_SAMPLE_NS {
            let start = clock_ns();
            let ok = prim(MST_BENCH_VERTICES, edges, total, forest);
            elapsed += clock_ns() - start;
            assert(ok && total == want_weight && forest.len == want_forest.len);
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn mst_median(values: i64[3]) -> i64 {
    return values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2]));
}

fn mst_emit_row(name: u8[:], values: i64[3]) {
    var out: u8[>..] = [];
    append_text(out, "Goose");
    out.push('\t');
    append_text(out, name);
    out.push('\t');
    format(out, mst_median(values));
    out.push('\t');
    format(out, min(values[0], min(values[1], values[2])));
    out.push('\t');
    format(out, max(values[0], max(values[1], values[2])));
    out.push('\n');
    write_stdout(out);
}

fn append_text(out: u8[>..]&, text: u8[:]) {
    for index in text.len { out.push(text[index]); }
}

fn main() {
    let edges = mst_benchmark_input();
    var want_weight = 0;
    var want_forest: WeightedEdge[>..] = [];
    assert(kruskal(MST_BENCH_VERTICES, edges, want_weight, want_forest));
    var boruvka_weight = 0;
    var boruvka_forest: WeightedEdge[>..] = [];
    assert(boruvka(MST_BENCH_VERTICES, edges, boruvka_weight, boruvka_forest));
    assert(boruvka_weight == want_weight && mst_same_edges(boruvka_forest, want_forest));
    var prim_weight = 0;
    var prim_forest: WeightedEdge[>..] = [];
    assert(prim(MST_BENCH_VERTICES, edges, prim_weight, prim_forest));
    assert(prim_weight == want_weight && prim_forest.len == want_forest.len);

    let kruskal_samples = mst_measure_kruskal(edges, want_weight, want_forest);
    let boruvka_samples = mst_measure_boruvka(edges, want_weight, want_forest);
    let prim_samples = mst_measure_prim(edges, want_weight, want_forest);
    print("language\talgorithm\tmedian_ns_op\tmin_ns_op\tmax_ns_op");
    mst_emit_row("Kruskal", kruskal_samples);
    mst_emit_row("Boruvka", boruvka_samples);
    mst_emit_row("Prim", prim_samples);
}
