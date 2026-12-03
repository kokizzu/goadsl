import std;

const MINCUT_MAX_I64 = 9223372036854775807;

struct MinCutEdge { from: i64, to: i64, weight: i64 }
struct MinCutWeight { high: u64, low: u64 }

fn mincut_add(first: MinCutWeight, second: MinCutWeight) -> MinCutWeight {
    let low = first.low + second.low;
    var carry: u64 = 0;
    if low < first.low { carry = 1; }
    return MinCutWeight { high: first.high + second.high + carry, low: low };
}

fn mincut_less(first: MinCutWeight, second: MinCutWeight) -> bool {
    if first.high != second.high { return first.high < second.high; }
    return first.low < second.low;
}

// Finds one global minimum cut. Parallel edges are summed and self-loops are
// ignored. Outputs change only on success; false means invalid input or a cut
// weight that cannot fit in i64.
fn stoer_wagner_min_cut(vertex_count: i64, edges: MinCutEdge[:], cut_weight: i64&, side: i64[>..]&) -> bool {
    if vertex_count < 2 || vertex_count > MINCUT_MAX_I64 / vertex_count { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count || edge.weight < 0 { return false; }
    }

    let matrix_length = vertex_count * vertex_count;
    var weights: MinCutWeight[>..] = [];
    var groups: bool[>..] = [];
    for _ in matrix_length {
        weights.push(MinCutWeight { high: 0, low: 0 });
        groups.push(false);
    }
    for edge in edges {
        if edge.from == edge.to { continue; }
        let weight = MinCutWeight { high: 0, low: edge.weight as u64 };
        let forward = edge.from * vertex_count + edge.to;
        let backward = edge.to * vertex_count + edge.from;
        weights[forward] = mincut_add(weights[forward], weight);
        weights[backward] = mincut_add(weights[backward], weight);
    }

    var active: bool[>..] = [];
    for vertex in vertex_count {
        active.push(true);
        groups[vertex * vertex_count + vertex] = true;
    }
    var active_count = vertex_count;
    var best = MinCutWeight { high: 0, low: 0 };
    var has_best = false;
    var best_side: i64[>..] = [];

    while active_count > 1 {
        var added: bool[>..] = [];
        var connection: MinCutWeight[>..] = [];
        for _ in vertex_count {
            added.push(false);
            connection.push(MinCutWeight { high: 0, low: 0 });
        }
        var previous: i64 = -1;
        for step in active_count {
            var selected: i64 = -1;
            for vertex in vertex_count {
                if !active[vertex] || added[vertex] { continue; }
                if selected < 0 || mincut_less(connection[selected], connection[vertex]) { selected = vertex; }
            }

            if step == active_count - 1 {
                if !has_best || mincut_less(connection[selected], best) {
                    best = connection[selected];
                    best_side = [];
                    for vertex in vertex_count {
                        if groups[selected * vertex_count + vertex] { best_side.push(vertex); }
                    }
                    has_best = true;
                }
                for vertex in vertex_count {
                    if !active[vertex] || vertex == previous || vertex == selected { continue; }
                    let merged = mincut_add(
                        weights[previous * vertex_count + vertex],
                        weights[selected * vertex_count + vertex]
                    );
                    weights[previous * vertex_count + vertex] = merged;
                    weights[vertex * vertex_count + previous] = merged;
                }
                for vertex in vertex_count {
                    if groups[selected * vertex_count + vertex] { groups[previous * vertex_count + vertex] = true; }
                }
                active[selected] = false;
                active_count -= 1;
                break;
            }

            added[selected] = true;
            previous = selected;
            for vertex in vertex_count {
                if active[vertex] && !added[vertex] {
                    connection[vertex] = mincut_add(connection[vertex], weights[selected * vertex_count + vertex]);
                }
            }
        }
    }

    if best.high != 0 || best.low > MINCUT_MAX_I64 { return false; }
    while side.len > 0 { side.pop(); }
    for vertex in best_side { side.push(vertex); }
    cut_weight = best.low as i64;
    return true;
}

fn mincut_crossing_weight(vertex_count: i64, edges: MinCutEdge[:], side: i64[:]) -> i64 {
    var included: bool[>..] = [];
    for _ in vertex_count { included.push(false); }
    for vertex in side { included[vertex] = true; }
    var total: i64 = 0;
    for edge in edges {
        if included[edge.from] != included[edge.to] { total += edge.weight; }
    }
    return total;
}

fn mincut_brute(vertex_count: i64, edges: MinCutEdge[:]) -> i64 {
    var best = MINCUT_MAX_I64;
    let limit = (1 as! i64) << vertex_count;
    var mask: i64 = 1;
    while mask < limit - 1 {
        if mask & 1 != 0 {
            var total: i64 = 0;
            for edge in edges {
                let from_in = (mask >> edge.from) & 1;
                let to_in = (mask >> edge.to) & 1;
                if from_in != to_in { total += edge.weight; }
            }
            if total < best { best = total; }
        }
        mask += 1;
    }
    return best;
}

fn main() {
    let known: MinCutEdge[>..] = [
        MinCutEdge { from: 0, to: 1, weight: 3 },
        MinCutEdge { from: 0, to: 2, weight: 1 },
        MinCutEdge { from: 1, to: 2, weight: 2 },
        MinCutEdge { from: 1, to: 3, weight: 4 },
        MinCutEdge { from: 2, to: 3, weight: 5 },
    ];
    var cut: i64 = -1;
    var side: i64[>..] = [];
    assert(stoer_wagner_min_cut(4, known, cut, side));
    assert(cut == 4 && mincut_crossing_weight(4, known, side) == cut);

    let wide: MinCutEdge[>..] = [
        MinCutEdge { from: 0, to: 1, weight: MINCUT_MAX_I64 },
        MinCutEdge { from: 0, to: 1, weight: MINCUT_MAX_I64 },
        MinCutEdge { from: 1, to: 2, weight: 1 },
        MinCutEdge { from: 1, to: 1, weight: MINCUT_MAX_I64 },
    ];
    assert(stoer_wagner_min_cut(3, wide, cut, side));
    assert(cut == 1 && side.len == 1 && side[0] == 2);

    let disconnected: MinCutEdge[>..] = [
        MinCutEdge { from: 0, to: 1, weight: 9 },
        MinCutEdge { from: 2, to: 3, weight: 7 },
    ];
    assert(stoer_wagner_min_cut(4, disconnected, cut, side));
    assert(cut == 0 && side.len > 0 && side.len < 4);

    var seed: i64 = 0;
    for graph_mask in 1024 {
        var generated: MinCutEdge[>..] = [];
        var bit = 0;
        for from in 5 {
            for to in from + 1..5 {
                if graph_mask & ((1 as! i64) << bit) != 0 {
                    generated.push(MinCutEdge { from: from, to: to, weight: (graph_mask + bit * 7 + seed) % 11 });
                }
                bit += 1;
            }
        }
        assert(stoer_wagner_min_cut(5, generated, cut, side));
        let want = mincut_brute(5, generated);
        assert(cut == want && mincut_crossing_weight(5, generated, side) == want);
        seed = (seed + 3) % 11;
    }

    let too_heavy: MinCutEdge[>..] = [
        MinCutEdge { from: 0, to: 1, weight: MINCUT_MAX_I64 },
        MinCutEdge { from: 0, to: 1, weight: 1 },
    ];
    cut = 73;
    side = [88];
    assert(!stoer_wagner_min_cut(2, too_heavy, cut, side));
    assert(cut == 73 && side.len == 1 && side[0] == 88);
    let invalid: MinCutEdge[>..] = [MinCutEdge { from: 0, to: 2, weight: 1 }];
    assert(!stoer_wagner_min_cut(2, invalid, cut, side));
    assert(cut == 73 && side.len == 1 && side[0] == 88);
    let negative: MinCutEdge[>..] = [MinCutEdge { from: 0, to: 1, weight: -1 }];
    assert(!stoer_wagner_min_cut(2, negative, cut, side));
    assert(cut == 73 && side.len == 1 && side[0] == 88);
    print("Goose Stoer-Wagner global minimum cut: ok");
}
