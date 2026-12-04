import std;
import os;

const SCC_BENCH_VERTEX_COUNT: i64 = 8192;
const SCC_BENCH_SAMPLE_NS: i64 = 200000000;

fn scc_bench_fixture(mode: i64, offsets: i64[>..]&, edges: i64[>..]&, expected_ids: i64[>..]&) -> i64 {
    var group_size = 8;
    var group_count = SCC_BENCH_VERTEX_COUNT / group_size;
    if mode == 1 {
        group_size = SCC_BENCH_VERTEX_COUNT;
        group_count = 1;
    }
    offsets.push(0);
    for vertex in SCC_BENCH_VERTEX_COUNT {
        expected_ids.push(vertex / group_size);
        if mode == 0 {
            let group = vertex / group_size;
            let offset = vertex % group_size;
            let base = group * group_size;
            edges.push(base + (offset + 1) % group_size);
            edges.push(base + (offset + 5) % group_size);
            if group + 1 < group_count {
                let next_base = base + group_size;
                edges.push(next_base + offset);
                edges.push(next_base + (offset + 3) % group_size);
            }
        } else {
            edges.push((vertex + 1) % SCC_BENCH_VERTEX_COUNT);
            edges.push((vertex + 17) % SCC_BENCH_VERTEX_COUNT);
            edges.push((vertex + 101) % SCC_BENCH_VERTEX_COUNT);
            edges.push((vertex + 367) % SCC_BENCH_VERTEX_COUNT);
        }
        offsets.push(edges.len);
    }
    return group_count;
}

fn scc_bench_same_partition(left: i64[:], right: i64[:]) -> bool {
    if left.len != right.len { return false; }
    var left_to_right: i64[>..] = [];
    var right_to_left: i64[>..] = [];
    for _ in left.len { left_to_right.push(-1); right_to_left.push(-1); }
    for vertex in left.len {
        let left_id = left[vertex];
        let right_id = right[vertex];
        if left_id < 0 || left_id >= left.len || right_id < 0 || right_id >= right.len { return false; }
        if left_to_right[left_id] >= 0 && left_to_right[left_id] != right_id { return false; }
        if right_to_left[right_id] >= 0 && right_to_left[right_id] != left_id { return false; }
        left_to_right[left_id] = right_id;
        right_to_left[right_id] = left_id;
    }
    return true;
}

fn scc_bench_result_matches(ids: i64[:], component_offsets: i64[:], component_vertices: i64[:], expected_ids: i64[:], expected_count: i64) -> bool {
    if ids.len != expected_ids.len || component_offsets.len != expected_count + 1 || component_vertices.len != ids.len { return false; }
    if component_offsets[0] != 0 || component_offsets[expected_count] != component_vertices.len { return false; }
    if !scc_bench_same_partition(ids, expected_ids) { return false; }
    var seen: bool[>..] = [];
    for _ in ids.len { seen.push(false); }
    for component in expected_count {
        if component_offsets[component] > component_offsets[component + 1] { return false; }
        for position in component_offsets[component]..component_offsets[component + 1] {
            let vertex = component_vertices[position];
            if vertex < 0 || vertex >= ids.len || seen[vertex] || ids[vertex] != component { return false; }
            seen[vertex] = true;
        }
    }
    for vertex in ids.len { if !seen[vertex] { return false; } }
    return true;
}

fn scc_bench_median(values: i64[3]) -> i64 {
    return values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2]));
}

fn scc_bench_append(out: u8[>..]&, value: u8[:]) {
    for index in value.len { out.push(value[index]); }
}

fn scc_bench_emit(workload: u8[:], method: u8[:], values: i64[3]) {
    var out: u8[>..] = [];
    scc_bench_append(out, "Goose"); out.push('\t');
    scc_bench_append(out, workload); out.push('\t');
    scc_bench_append(out, method); out.push('\t');
    format(out, scc_bench_median(values)); out.push('\t');
    format(out, min(values[0], min(values[1], values[2]))); out.push('\t');
    format(out, max(values[0], max(values[1], values[2]))); out.push('\n');
    write_stdout(out);
}
