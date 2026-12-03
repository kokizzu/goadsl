import std;

struct TwoSATClause { a: i64, b: i64 }
struct TwoSATFrame { vertex: i64, next_edge: i64 }

fn two_sat_literal_node(literal: i64) -> i64 {
    var variable = literal;
    if variable < 0 { variable = -variable; }
    let node = 2 * (variable - 1);
    if literal < 0 { return node + 1; }
    return node;
}

// Returns false for an invalid variable count or literal. For valid input,
// returns true and sets satisfiable plus a zero-based Boolean assignment.
fn solve_2sat(variable_count: i64, clauses: TwoSATClause[:], assignment: bool[>..]&, satisfiable: bool&) -> bool {
    if variable_count < 0 || variable_count > 4611686018427387903 { return false; }
    for clause in clauses {
        if clause.a == 0 || clause.a > variable_count || clause.a < -variable_count ||
            clause.b == 0 || clause.b > variable_count || clause.b < -variable_count { return false; }
    }

    let vertex_count = 2 * variable_count;
    var degree: i64[>..] = [];
    for _ in vertex_count { degree.push(0); }
    for clause in clauses {
        let a = two_sat_literal_node(clause.a);
        let b = two_sat_literal_node(clause.b);
        degree[a ^ 1] += 1;
        degree[b ^ 1] += 1;
    }
    var offsets: i64[>..] = [0];
    for vertex in vertex_count { offsets.push(offsets[vertex] + degree[vertex]); }
    var cursor: i64[>..] = [];
    for vertex in vertex_count { cursor.push(offsets[vertex]); }
    var implications: i64[>..] = [];
    for _ in 2 * clauses.len { implications.push(0); }
    for clause in clauses {
        let a = two_sat_literal_node(clause.a);
        let b = two_sat_literal_node(clause.b);
        implications[cursor[a ^ 1]] = b;
        cursor[a ^ 1] += 1;
        implications[cursor[b ^ 1]] = a;
        cursor[b ^ 1] += 1;
    }

    var indices: i64[>..] = [];
    var low: i64[>..] = [];
    var on_stack: bool[>..] = [];
    var component_ids: i64[>..] = [];
    for _ in vertex_count {
        indices.push(-1);
        low.push(0);
        on_stack.push(false);
        component_ids.push(-1);
    }
    var vertex_stack: i64[>..] = [];
    var frames: TwoSATFrame[>..] = [];
    var next_index = 0;
    var component_count = 0;

    for root in vertex_count {
        if indices[root] >= 0 { continue; }
        indices[root] = next_index;
        low[root] = next_index;
        next_index += 1;
        vertex_stack.push(root);
        on_stack[root] = true;
        frames.push(TwoSATFrame { vertex: root, next_edge: offsets[root] });

        while frames.len > 0 {
            let frame_index = frames.len - 1;
            let vertex = frames[frame_index].vertex;
            if frames[frame_index].next_edge < offsets[vertex + 1] {
                let edge_index = frames[frame_index].next_edge;
                frames[frame_index].next_edge += 1;
                let neighbor = implications[edge_index];
                if indices[neighbor] < 0 {
                    indices[neighbor] = next_index;
                    low[neighbor] = next_index;
                    next_index += 1;
                    vertex_stack.push(neighbor);
                    on_stack[neighbor] = true;
                    frames.push(TwoSATFrame { vertex: neighbor, next_edge: offsets[neighbor] });
                } else if on_stack[neighbor] && indices[neighbor] < low[vertex] {
                    low[vertex] = indices[neighbor];
                }
                continue;
            }

            if low[vertex] == indices[vertex] {
                loop {
                    let member = vertex_stack.pop();
                    on_stack[member] = false;
                    component_ids[member] = component_count;
                    if member == vertex { break; }
                }
                component_count += 1;
            }
            frames.pop();
            if frames.len > 0 {
                let parent = frames[frames.len - 1].vertex;
                if low[vertex] < low[parent] { low[parent] = low[vertex]; }
            }
        }
    }

    for variable in variable_count {
        let positive = 2 * variable;
        if component_ids[positive] == component_ids[positive + 1] {
            while assignment.len > 0 { assignment.pop(); }
            satisfiable = false;
            return true;
        }
    }
    while assignment.len > 0 { assignment.pop(); }
    for variable in variable_count {
        let positive = 2 * variable;
        assignment.push(component_ids[positive] < component_ids[positive + 1]);
    }
    satisfiable = true;
    return true;
}

fn two_sat_literal_value(literal: i64, mask: i64) -> bool {
    var variable = literal;
    if variable < 0 { variable = -variable; }
    let value = mask & (1 << (variable - 1)) != 0;
    if literal < 0 { return !value; }
    return value;
}

fn two_sat_brute_satisfiable(variable_count: i64, clauses: TwoSATClause[:]) -> bool {
    var mask = 0;
    while mask < (1 << variable_count) {
        var satisfied = true;
        for clause in clauses {
            if !two_sat_literal_value(clause.a, mask) && !two_sat_literal_value(clause.b, mask) {
                satisfied = false;
                break;
            }
        }
        if satisfied { return true; }
        mask += 1;
    }
    return false;
}

fn two_sat_assignment_valid(clauses: TwoSATClause[:], assignment: bool[:]) -> bool {
    for clause in clauses {
        var a = clause.a;
        if a < 0 { a = -a; }
        var b = clause.b;
        if b < 0 { b = -b; }
        var literal_a = assignment[a - 1];
        var literal_b = assignment[b - 1];
        if clause.a < 0 { literal_a = !literal_a; }
        if clause.b < 0 { literal_b = !literal_b; }
        if !literal_a && !literal_b { return false; }
    }
    return true;
}

fn main() {
    let formula: TwoSATClause[>..] = [
        TwoSATClause { a: 1, b: 2 }, TwoSATClause { a: -1, b: 2 },
    ];
    var assignment: bool[>..] = [];
    var satisfiable = false;
    assert(solve_2sat(2, formula, assignment, satisfiable) && satisfiable && assignment.len == 2 && assignment[1]);

    let contradiction: TwoSATClause[>..] = [
        TwoSATClause { a: 1, b: 1 }, TwoSATClause { a: -1, b: -1 },
    ];
    assert(solve_2sat(1, contradiction, assignment, satisfiable) && !satisfiable && assignment.len == 0);

    let invalid: TwoSATClause[>..] = [TwoSATClause { a: 0, b: 1 }];
    assignment.push(true);
    satisfiable = true;
    assert(!solve_2sat(1, invalid, assignment, satisfiable) && assignment.len == 1 && satisfiable);

    let empty: TwoSATClause[>..] = [];
    assert(solve_2sat(0, empty, assignment, satisfiable) && satisfiable && assignment.len == 0);

    for sample in 512 {
        var generated: TwoSATClause[>..] = [];
        for clause_index in 8 {
            var a = ((sample * 7 + clause_index * 3) % 4) + 1;
            var b = ((sample * 5 + clause_index * 11 + 1) % 4) + 1;
            if (sample + clause_index) % 2 == 0 { a = -a; }
            if (sample + clause_index * 3) % 2 == 1 { b = -b; }
            generated.push(TwoSATClause { a: a, b: b });
        }
        let expected = two_sat_brute_satisfiable(4, generated);
        assert(solve_2sat(4, generated, assignment, satisfiable) && satisfiable == expected);
        if satisfiable { assert(two_sat_assignment_valid(generated, assignment)); }
    }
    print("Goose 2-SAT with implication-graph SCCs: ok");
}
