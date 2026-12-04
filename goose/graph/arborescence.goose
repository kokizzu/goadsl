import std;

const ARBO_MAX = 9223372036854775807;
const ARBO_MIN = -9223372036854775808;

struct ArborescenceWeight { high: i64, low: u64 }
struct ArborescenceEdge { from: i64, to: i64, weight: ArborescenceWeight, original_weight: i64, original_id: i64 }
struct ArborescenceLevel {
    vertex_count: i64,
    edges_offset: i64,
    incoming_offset: i64,
    contracted_vertex_count: i64,
    contracted_root: i64,
    next_map_offset: i64,
    next_edge_count: i64,
}

fn arborescence_weight_from_i64(value: i64) -> ArborescenceWeight {
    var high: i64 = 0;
    if value < 0 { high = -1; }
    return ArborescenceWeight { high: high, low: value as u64 };
}

fn arborescence_weight_less(a: ArborescenceWeight, b: ArborescenceWeight) -> bool {
    if a.high != b.high { return a.high < b.high; }
    return a.low < b.low;
}

fn arborescence_weight_subtract(a: ArborescenceWeight, b: ArborescenceWeight) -> ArborescenceWeight {
    var borrow: i64 = 0;
    if a.low < b.low { borrow = 1; }
    return ArborescenceWeight { high: a.high - b.high - borrow, low: a.low - b.low };
}

fn arborescence_weight_add_i64(a: ArborescenceWeight, value: i64) -> ArborescenceWeight {
    let low = a.low + (value as u64);
    var carry: i64 = 0;
    if low < a.low { carry = 1; }
    var high = a.high + carry;
    if value < 0 { high -= 1; }
    return ArborescenceWeight { high: high, low: low };
}

fn arborescence_weight_to_i64(weight: ArborescenceWeight, result: i64&) -> bool {
    if weight.high == 0 && weight.low <= ARBO_MAX {
        result = weight.low as i64;
        return true;
    }
    let min_magnitude: u64 = ARBO_MAX as u64 + 1;
    if weight.high == -1 && weight.low >= min_magnitude {
        result = weight.low as i64;
        return true;
    }
    return false;
}

// Finds the Chu–Liu/Edmonds minimum rooted arborescence. Returns false for an
// invalid root/edge, an unreachable vertex, or total-weight overflow. The
// output arrays are replaced only on success. Signed 128-bit reduced costs
// preserve valid int64 input cases whose contraction costs exceed int64.
fn minimum_arborescence(vertex_count: i64, root: i64, edges: ArborescenceEdge[:], total_weight: i64&, parents: i64[>..]&, parent_edges: i64[>..]&) -> bool {
    if vertex_count <= 0 || root < 0 || root >= vertex_count { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count { return false; }
    }

    var current_vertex_count = vertex_count;
    var current_root = root;
    var current_edges: ArborescenceEdge[>..] = [];
    for edge in edges { current_edges.push(edge); }
    var levels: ArborescenceLevel[>..] = [];
    var saved_edges: ArborescenceEdge[>..] = [];
    var saved_incoming: i64[>..] = [];
    var saved_next_maps: i64[>..] = [];
    var selected: i64[>..] = [];

    loop {
        var incoming: i64[>..] = [];
        for _ in current_vertex_count { incoming.push(-1); }
        for edge_index in current_edges.len {
            let edge = current_edges[edge_index];
            if edge.to == current_root || edge.from == edge.to { continue; }
            let previous = incoming[edge.to];
            if previous < 0 || arborescence_weight_less(edge.weight, current_edges[previous].weight) ||
                (!arborescence_weight_less(current_edges[previous].weight, edge.weight) && edge.original_id < current_edges[previous].original_id) {
                incoming[edge.to] = edge_index;
            }
        }
        for vertex in current_vertex_count {
            if vertex != current_root && incoming[vertex] < 0 { return false; }
        }

        var component: i64[>..] = [];
        var seen: i64[>..] = [];
        for _ in current_vertex_count { component.push(-1); seen.push(-1); }
        var cycle_count = 0;
        for start in current_vertex_count {
            var vertex = start;
            while vertex != current_root && component[vertex] < 0 && seen[vertex] != start {
                seen[vertex] = start;
                vertex = current_edges[incoming[vertex]].from;
            }
            if vertex == current_root || component[vertex] >= 0 { continue; }
            var member = vertex;
            loop {
                component[member] = cycle_count;
                member = current_edges[incoming[member]].from;
                if member == vertex { break; }
            }
            cycle_count += 1;
        }
        if cycle_count == 0 {
            selected = copy(incoming);
            break;
        }

        var component_count = cycle_count;
        for vertex in current_vertex_count {
            if component[vertex] < 0 {
                component[vertex] = component_count;
                component_count += 1;
            }
        }
        let contracted_root = component[current_root];
        var next_edges: ArborescenceEdge[>..] = [];
        var next_edge_previous: i64[>..] = [];
        for edge_index in current_edges.len {
            let edge = current_edges[edge_index];
            let from = component[edge.from];
            let to = component[edge.to];
            if from == to || to == contracted_root { continue; }
            let reduced = arborescence_weight_subtract(edge.weight, current_edges[incoming[edge.to]].weight);
            next_edges.push(ArborescenceEdge {
                from: from, to: to, weight: reduced,
                original_weight: edge.original_weight, original_id: edge.original_id,
            });
            next_edge_previous.push(edge_index);
        }
        let edges_offset = saved_edges.len;
        for edge in current_edges { saved_edges.push(edge); }
        let incoming_offset = saved_incoming.len;
        for edge_index in incoming { saved_incoming.push(edge_index); }
        let next_map_offset = saved_next_maps.len;
        for previous_edge in next_edge_previous { saved_next_maps.push(previous_edge); }
        levels.push(ArborescenceLevel {
            vertex_count: current_vertex_count,
            edges_offset: edges_offset,
            incoming_offset: incoming_offset,
            contracted_vertex_count: component_count,
            contracted_root: contracted_root,
            next_map_offset: next_map_offset,
            next_edge_count: next_edge_previous.len,
        });
        current_vertex_count = component_count;
        current_root = contracted_root;
        current_edges = copy(next_edges);
    }

    var level_index = levels.len;
    while level_index > 0 {
        level_index -= 1;
        let level = levels[level_index];
        var expanded: i64[>..] = [];
        for vertex in level.vertex_count { expanded.push(saved_incoming[level.incoming_offset + vertex]); }
        for component in level.contracted_vertex_count {
            if component == level.contracted_root { continue; }
            let contracted_edge = selected[component];
            if contracted_edge < 0 || contracted_edge >= level.next_edge_count { return false; }
            let previous_edge = saved_next_maps[level.next_map_offset + contracted_edge];
            let previous = saved_edges[level.edges_offset + previous_edge];
            expanded[previous.to] = previous_edge;
        }
        selected = copy(expanded);
    }

    var computed_parents: i64[>..] = [];
    var computed_parent_edges: i64[>..] = [];
    for vertex in vertex_count { computed_parents.push(-1); computed_parent_edges.push(-1); }
    var sum = ArborescenceWeight { high: 0, low: 0 };
    for vertex in vertex_count {
        if vertex == root { continue; }
        let edge_index = selected[vertex];
        if edge_index < 0 || edge_index >= edges.len { return false; }
        let edge = edges[edge_index];
        computed_parents[vertex] = edge.from;
        computed_parent_edges[vertex] = edge_index;
        sum = arborescence_weight_add_i64(sum, edge.original_weight);
    }
    var computed_weight = 0;
    if !arborescence_weight_to_i64(sum, computed_weight) { return false; }
    while parents.len > 0 { parents.pop(); }
    while parent_edges.len > 0 { parent_edges.pop(); }
    for vertex in vertex_count {
        parents.push(computed_parents[vertex]);
        parent_edges.push(computed_parent_edges[vertex]);
    }
    total_weight = computed_weight;
    return true;
}

fn arborescence_edge(from: i64, to: i64, weight: i64, id: i64) -> ArborescenceEdge {
    return ArborescenceEdge {
        from: from, to: to, weight: arborescence_weight_from_i64(weight),
        original_weight: weight, original_id: id,
    };
}

fn arborescence_popcount(value: i64) -> i64 {
    var remaining = value;
    var count = 0;
    while remaining != 0 {
        count += remaining & 1;
        remaining >>= 1;
    }
    return count;
}

fn arborescence_brute(vertex_count: i64, root: i64, edges: ArborescenceEdge[:], best_weight: i64&) -> bool {
    if edges.len >= 62 { return false; }
    var found = false;
    let limit = 1 << edges.len;
    var mask = 0;
    while mask < limit {
        if arborescence_popcount(mask) == vertex_count - 1 {
            var selected: i64[>..] = [];
            for _ in vertex_count { selected.push(-1); }
            var valid = true;
            for edge_index in edges.len {
                if mask & (1 << edge_index) == 0 { continue; }
                let edge = edges[edge_index];
                if edge.from == edge.to || edge.to == root || selected[edge.to] >= 0 {
                    valid = false;
                    break;
                }
                selected[edge.to] = edge_index;
            }
            if valid {
                for vertex in vertex_count {
                    if vertex != root && selected[vertex] < 0 { valid = false; break; }
                }
            }
            if valid {
                for start in vertex_count {
                    var vertex = start;
                    var steps = 0;
                    while vertex != root && steps < vertex_count {
                        vertex = edges[selected[vertex]].from;
                        steps += 1;
                    }
                    if vertex != root { valid = false; break; }
                }
            }
            if valid {
                var weight: i64 = 0;
                for vertex in vertex_count {
                    if vertex != root { weight += edges[selected[vertex]].original_weight; }
                }
                if !found || weight < best_weight { best_weight = weight; found = true; }
            }
        }
        mask += 1;
    }
    return found;
}

fn arborescence_result_valid(vertex_count: i64, root: i64, edges: ArborescenceEdge[:], weight: i64, parents: i64[:], parent_edges: i64[:]) -> bool {
    if parents.len != vertex_count || parent_edges.len != vertex_count || parents[root] != -1 || parent_edges[root] != -1 { return false; }
    var sum: i64 = 0;
    for vertex in vertex_count {
        if vertex == root { continue; }
        let edge_index = parent_edges[vertex];
        if edge_index < 0 || edge_index >= edges.len { return false; }
        if edges[edge_index].from != parents[vertex] || edges[edge_index].to != vertex { return false; }
        sum += edges[edge_index].original_weight;
        var current = vertex;
        var steps = 0;
        while current != root && steps < vertex_count {
            current = parents[current];
            steps += 1;
        }
        if current != root { return false; }
    }
    return sum == weight;
}

fn arborescence_random(state: u64&) -> u64 {
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return state;
}

fn main() {
    let cycle: ArborescenceEdge[>..] = [
        arborescence_edge(0, 1, 10, 0), arborescence_edge(0, 2, 3, 1),
        arborescence_edge(0, 2, 7, 2), arborescence_edge(1, 2, 1, 3),
        arborescence_edge(2, 1, 1, 4), arborescence_edge(2, 3, -4, 5),
        arborescence_edge(3, 2, 0, 6), arborescence_edge(3, 0, -100, 7),
    ];
    var weight: i64 = -99;
    var parents: i64[>..] = [];
    var parent_edges: i64[>..] = [];
    assert(minimum_arborescence(4, 0, cycle, weight, parents, parent_edges));
    assert(weight == 0 && parents[1] == 2 && parents[2] == 0 && parents[3] == 2);
    assert(arborescence_result_valid(4, 0, cycle, weight, parents, parent_edges));

    let wide: ArborescenceEdge[>..] = [
        arborescence_edge(0, 1, ARBO_MAX, 0),
        arborescence_edge(1, 2, ARBO_MIN, 1),
        arborescence_edge(2, 1, ARBO_MIN, 2),
    ];
    assert(minimum_arborescence(3, 0, wide, weight, parents, parent_edges));
    assert(weight == -1 && parents[1] == 0 && parents[2] == 1);
    assert(arborescence_result_valid(3, 0, wide, weight, parents, parent_edges));

    let unreachable: ArborescenceEdge[>..] = [arborescence_edge(0, 1, 1, 0), arborescence_edge(2, 2, -9, 1)];
    assert(!minimum_arborescence(3, 0, unreachable, weight, parents, parent_edges));
    assert(parents.len == 3 && parents[1] == 0);
    let disconnected_cycle: ArborescenceEdge[>..] = [arborescence_edge(1, 2, -2, 0), arborescence_edge(2, 1, -1, 1)];
    assert(!minimum_arborescence(3, 0, disconnected_cycle, weight, parents, parent_edges));
    assert(parents.len == 3 && parents[1] == 0);
    let overflow: ArborescenceEdge[>..] = [arborescence_edge(0, 1, ARBO_MAX, 0), arborescence_edge(1, 2, ARBO_MAX, 1)];
    assert(!minimum_arborescence(3, 0, overflow, weight, parents, parent_edges));
    assert(parents.len == 3 && parents[1] == 0);
    let singleton: ArborescenceEdge[>..] = [arborescence_edge(0, 0, ARBO_MIN, 0)];
    assert(minimum_arborescence(1, 0, singleton, weight, parents, parent_edges));
    assert(weight == 0 && parents.len == 1 && parents[0] == -1 && parent_edges[0] == -1);

    var state: u64 = 0x123456789abcdef;
    for trial in 128 {
        let vertex_count = (arborescence_random(state) % 4 + 2) as i64;
        let root = (arborescence_random(state) % (vertex_count as u64)) as i64;
        var generated: ArborescenceEdge[>..] = [];
        for vertex in vertex_count {
            if vertex != root {
                let value = (arborescence_random(state) % 41) as i64 - 20;
                generated.push(arborescence_edge(root, vertex, value, generated.len));
            }
        }
        for from in vertex_count {
            for to in vertex_count {
                if from == to || arborescence_random(state) % 3 != 0 { continue; }
                let value = (arborescence_random(state) % 41) as i64 - 20;
                generated.push(arborescence_edge(from, to, value, generated.len));
                if arborescence_random(state) % 8 == 0 {
                    let parallel_value = (arborescence_random(state) % 41) as i64 - 20;
                    generated.push(arborescence_edge(from, to, parallel_value, generated.len));
                }
            }
        }
        var expected: i64 = 0;
        let possible = arborescence_brute(vertex_count, root, generated, expected);
        let actual = minimum_arborescence(vertex_count, root, generated, weight, parents, parent_edges);
        assert(actual == possible);
        if possible {
            assert(weight == expected);
            assert(arborescence_result_valid(vertex_count, root, generated, weight, parents, parent_edges));
        }
    }
    print("Goose Chu-Liu/Edmonds minimum arborescence: ok");
}
