import std;

const HUNGARIAN_MAX_I64 = 9223372036854775807;
const HUNGARIAN_MIN_I64 = -9223372036854775808;

fn hungarian_add(first: i64, second: i64, result: i64&) -> bool {
    if second > 0 && first > HUNGARIAN_MAX_I64 - second { return false; }
    if second < 0 && first < HUNGARIAN_MIN_I64 - second { return false; }
    result = first + second;
    return true;
}

fn hungarian_subtract(first: i64, second: i64, result: i64&) -> bool {
    if second > 0 && first < HUNGARIAN_MIN_I64 + second { return false; }
    if second < 0 && first > HUNGARIAN_MAX_I64 + second { return false; }
    result = first - second;
    return true;
}

fn hungarian_cost_at(costs: i64[:], column_count: i64, transposed: bool, row: i64, column: i64) -> i64 {
    if transposed { return costs[column * column_count + row]; }
    return costs[row * column_count + column];
}

// Finds a minimum-cost maximum-cardinality assignment. Costs are row-major;
// assignment maps original rows to columns and uses -1 for unmatched rows.
// Returns false for invalid dimensions or checked int64 arithmetic overflow.
// Output values change only on success.
fn hungarian_min_cost(row_count: i64, column_count: i64, costs: i64[:], assignment: i64[>..]&, total_cost: i64&) -> bool {
    if row_count < 0 || column_count < 0 { return false; }
    if column_count > 0 && row_count > HUNGARIAN_MAX_I64 / column_count { return false; }
    if costs.len != row_count * column_count { return false; }

    var computed_assignment: i64[>..] = [];
    for _ in row_count { computed_assignment.push(-1); }
    if row_count == 0 || column_count == 0 {
        while assignment.len > 0 { assignment.pop(); }
        for column in computed_assignment { assignment.push(column); }
        total_cost = 0;
        return true;
    }

    let transposed = row_count > column_count;
    var small_count = row_count;
    var large_count = column_count;
    if transposed { small_count = column_count; large_count = row_count; }

    var row_potential: i64[>..] = [];
    var column_potential: i64[>..] = [];
    var matched_row: i64[>..] = [];
    var previous_column: i64[>..] = [];
    for _ in small_count + 1 { row_potential.push(0); }
    for _ in large_count + 1 { column_potential.push(0); matched_row.push(0); previous_column.push(0); }

    for row_offset in small_count {
        let row = row_offset + 1;
        matched_row[0] = row;
        var minimum: i64[>..] = [];
        var has_minimum: bool[>..] = [];
        var used: bool[>..] = [];
        for _ in large_count + 1 { minimum.push(0); has_minimum.push(false); used.push(false); }

        var column: i64 = 0;
        loop {
            used[column] = true;
            let current_row = matched_row[column];
            var has_delta = false;
            var delta: i64 = 0;
            var next_column: i64 = -1;
            for candidate_offset in large_count {
                let candidate_column = candidate_offset + 1;
                if used[candidate_column] { continue; }
                let cost = hungarian_cost_at(costs, column_count, transposed, current_row - 1, candidate_column - 1);
                var reduced_cost = 0;
                if !hungarian_subtract(cost, row_potential[current_row], reduced_cost) { return false; }
                if !hungarian_subtract(reduced_cost, column_potential[candidate_column], reduced_cost) { return false; }
                if !has_minimum[candidate_column] || reduced_cost < minimum[candidate_column] {
                    minimum[candidate_column] = reduced_cost;
                    has_minimum[candidate_column] = true;
                    previous_column[candidate_column] = column;
                }
                if !has_delta || minimum[candidate_column] < delta {
                    delta = minimum[candidate_column];
                    next_column = candidate_column;
                    has_delta = true;
                }
            }
            if !has_delta { return false; }

            let finishes_augment = matched_row[next_column] == 0;
            for candidate_column in large_count + 1 {
                if used[candidate_column] {
                    let matched = matched_row[candidate_column];
                    if matched > 0 {
                        var updated = 0;
                        if !hungarian_add(row_potential[matched], delta, updated) { return false; }
                        row_potential[matched] = updated;
                    }
                    if candidate_column != 0 {
                        var updated = 0;
                        if !hungarian_subtract(column_potential[candidate_column], delta, updated) { return false; }
                        column_potential[candidate_column] = updated;
                    }
                } else if !finishes_augment && has_minimum[candidate_column] {
                    var updated = 0;
                    if !hungarian_subtract(minimum[candidate_column], delta, updated) { return false; }
                    minimum[candidate_column] = updated;
                }
            }

            column = next_column;
            if matched_row[column] == 0 { break; }
        }

        loop {
            let previous = previous_column[column];
            matched_row[column] = matched_row[previous];
            column = previous;
            if column == 0 { break; }
        }
    }

    for column_offset in large_count {
        let column = column_offset + 1;
        if matched_row[column] == 0 { continue; }
        if transposed { computed_assignment[column - 1] = matched_row[column] - 1; }
        else { computed_assignment[matched_row[column] - 1] = column - 1; }
    }

    var computed_total: i64 = 0;
    for row in row_count {
        let column = computed_assignment[row];
        if column < 0 { continue; }
        var updated = 0;
        if !hungarian_add(computed_total, costs[row * column_count + column], updated) { return false; }
        computed_total = updated;
    }

    while assignment.len > 0 { assignment.pop(); }
    for column in computed_assignment { assignment.push(column); }
    total_cost = computed_total;
    return true;
}

fn main() {
    let costs: i64[>..] = [4, 1, 3, 9, 2, 0, 5, 9, 3, 2, 2, 9];
    var assignment: i64[>..] = [77];
    var total: i64 = -77;
    assert(hungarian_min_cost(3, 4, costs, assignment, total));
    assert(assignment.len == 3 && assignment[0] == 1 && assignment[1] == 0 && assignment[2] == 2 && total == 5);

    let negative: i64[>..] = [-5, -2, 0, -1];
    assert(hungarian_min_cost(2, 2, negative, assignment, total));
    assert(assignment[0] == 0 && assignment[1] == 1 && total == -6);

    let more_rows: i64[>..] = [100, 100, 1, 10, 10, 1];
    assert(hungarian_min_cost(3, 2, more_rows, assignment, total));
    assert(assignment.len == 3 && assignment[0] == -1 && assignment[1] == 0 && assignment[2] == 1 && total == 2);

    let minimum_cost: i64[>..] = [HUNGARIAN_MIN_I64];
    assert(hungarian_min_cost(1, 1, minimum_cost, assignment, total));
    assert(assignment[0] == 0 && total == HUNGARIAN_MIN_I64);
    let maximum_cost: i64[>..] = [HUNGARIAN_MAX_I64];
    assert(hungarian_min_cost(1, 1, maximum_cost, assignment, total));
    assert(assignment[0] == 0 && total == HUNGARIAN_MAX_I64);

    let overflowing: i64[>..] = [
        HUNGARIAN_MAX_I64, HUNGARIAN_MAX_I64,
        HUNGARIAN_MAX_I64, HUNGARIAN_MAX_I64,
    ];
    var preserved_assignment: i64[>..] = [42];
    var preserved_total: i64 = 43;
    assert(!hungarian_min_cost(2, 2, overflowing, preserved_assignment, preserved_total));
    assert(preserved_assignment.len == 1 && preserved_assignment[0] == 42 && preserved_total == 43);
    let invalid_shape: i64[>..] = [1, 2, 3];
    assert(!hungarian_min_cost(2, 2, invalid_shape, preserved_assignment, preserved_total));
    assert(preserved_assignment.len == 1 && preserved_assignment[0] == 42 && preserved_total == 43);
    print("Goose Hungarian minimum-cost assignment: ok");
}
