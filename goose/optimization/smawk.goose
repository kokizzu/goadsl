import std;

const SMAWK_MAX_INT: i64 = 9223372036854775807;

struct SMAWKLevel {
    row_start: i64,
    row_step: i64,
    row_count: i64,
    reduced_start: i64,
    reduced_count: i64,
}

// Returns the leftmost minimum column for each row of a totally monotone
// matrix. At evaluates an entry lazily; ties choose the smaller column index.
// The caller must ensure leftmost minima are nondecreasing in every submatrix.
// Uses O(rows+columns) value evaluations and auxiliary space. Negative
// dimensions return false without changing minima. With zero columns, rows
// receive -1; zero rows clear the result.
fn smawk_row_minima<T, At: fn(T[:], i64, i64) -> T, Less: fn(T, T) -> bool>(
    context: T[:], row_count: i64, column_count: i64, minima: i64[>..]&
) -> bool {
    if row_count < 0 || column_count < 0 || row_count > SMAWK_MAX_INT - column_count { return false; }

    var computed: i64[>..] = [];
    computed.resize(row_count, -1);
    if row_count > 0 && column_count > 0 {
        var workspace: i64[>..] = [];
        workspace.resize(row_count + column_count, 0);
        var levels: SMAWKLevel[>..] = [];
        var used = 0;
        var row_start = 0;
        var row_step = 1;
        var rows_at_level = row_count;
        var input_start = -1;
        var input_count = column_count;

        while rows_at_level > 0 {
            let reduced_start = used;
            var reduced_count = 0;
            var input_index = 0;
            while input_index < input_count {
                var column = input_index;
                if input_start >= 0 { column = workspace[input_start + input_index]; }
                while reduced_count > 0 {
                    let row = row_start + (reduced_count - 1) * row_step;
                    let previous = workspace[reduced_start + reduced_count - 1];
                    if !Less(At(context, row, column), At(context, row, previous)) { break; }
                    reduced_count -= 1;
                }
                if reduced_count < rows_at_level {
                    workspace[reduced_start + reduced_count] = column;
                    reduced_count += 1;
                }
                input_index += 1;
            }

            levels.push(SMAWKLevel {
                row_start: row_start,
                row_step: row_step,
                row_count: rows_at_level,
                reduced_start: reduced_start,
                reduced_count: reduced_count,
            });
            used = reduced_start + reduced_count;
            if rows_at_level == 1 {
                computed[row_start] = workspace[reduced_start];
                break;
            }

            input_start = reduced_start;
            input_count = reduced_count;
            row_start += row_step;
            if row_step > SMAWK_MAX_INT / 2 { return false; }
            row_step *= 2;
            rows_at_level /= 2;
        }

        var level_index = levels.len;
        while level_index > 1 {
            level_index -= 1;
            let level = levels[level_index - 1];
            var left = 0;
            var right = 0;
            var index = 0;
            while index < level.row_count {
                if index > 0 {
                    let previous_row = level.row_start + (index - 1) * level.row_step;
                    let previous_minimum = computed[previous_row];
                    while left < level.reduced_count && workspace[level.reduced_start + left] != previous_minimum {
                        left += 1;
                    }
                }
                if index + 1 < level.row_count {
                    if right < left { right = left; }
                    let next_row = level.row_start + (index + 1) * level.row_step;
                    let next_minimum = computed[next_row];
                    while right < level.reduced_count && workspace[level.reduced_start + right] != next_minimum {
                        right += 1;
                    }
                } else {
                    right = level.reduced_count - 1;
                }

                let row = level.row_start + index * level.row_step;
                var best = left;
                var candidate = left + 1;
                while candidate <= right {
                    let candidate_column = workspace[level.reduced_start + candidate];
                    let best_column = workspace[level.reduced_start + best];
                    if Less(At(context, row, candidate_column), At(context, row, best_column)) { best = candidate; }
                    candidate += 1;
                }
                computed[row] = workspace[level.reduced_start + best];
                index += 2;
            }
        }
    }

    while minima.len > 0 { minima.pop(); }
    for minimum in computed { minima.push(minimum); }
    return true;
}

fn smawk_test_quadratic_value(targets: i64[:], row: i64, column: i64) -> i64 {
    let delta = column * 2 - targets[row];
    return delta * delta;
}

fn smawk_test_constant_value(_context: i64[:], _row: i64, _column: i64) -> i64 { return 0; }

fn smawk_test_less(first: i64, second: i64) -> bool { return first < second; }

fn smawk_test_random(state: u64&) -> u64 {
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return state;
}

fn main() {
    let targets: i64[>..] = [0, 1, 2, 5, 8];
    let expected: i64[>..] = [0, 0, 1, 2, 4];
    var minima: i64[>..] = [99];
    assert(smawk_row_minima(targets, 5, 5, minima, smawk_test_quadratic_value, smawk_test_less));
    assert(minima.len == expected.len);
    for row in 5 { assert(minima[row] == expected[row]); }

    var tied: i64[>..] = [];
    assert(smawk_row_minima(targets, 5, 7, tied, smawk_test_constant_value, smawk_test_less));
    for row in 5 { assert(tied[row] == 0); }

    var state: u64 = 0x123456789abcdef;
    for _ in 200 {
        let row_count = (smawk_test_random(state) % 24 + 1) as i64;
        let column_count = (smawk_test_random(state) % 24 + 1) as i64;
        let largest_target = 2 * (column_count - 1);
        var target = 0;
        var sample_targets: i64[>..] = [];
        for _ in row_count {
            target += (smawk_test_random(state) % 3) as i64;
            if target > largest_target { target = largest_target; }
            sample_targets.push(target);
        }
        var sample_minima: i64[>..] = [];
        assert(smawk_row_minima(sample_targets, row_count, column_count, sample_minima, smawk_test_quadratic_value, smawk_test_less));
        var row = 0;
        while row < row_count {
            var best = 0;
            var column = 1;
            while column < column_count {
                if smawk_test_quadratic_value(sample_targets, row, column) < smawk_test_quadratic_value(sample_targets, row, best) {
                    best = column;
                }
                column += 1;
            }
            assert(sample_minima[row] == best);
            row += 1;
        }
    }

    var empty_columns: i64[>..] = [77];
    assert(smawk_row_minima(targets, 3, 0, empty_columns, smawk_test_quadratic_value, smawk_test_less));
    assert(empty_columns.len == 3);
    for row in 3 { assert(empty_columns[row] == -1); }
    assert(smawk_row_minima(targets, 0, 4, empty_columns, smawk_test_quadratic_value, smawk_test_less));
    assert(empty_columns.len == 0);
    empty_columns.push(55);
    assert(!smawk_row_minima(targets, -1, 2, empty_columns, smawk_test_quadratic_value, smawk_test_less));
    assert(empty_columns.len == 1 && empty_columns[0] == 55);
    print("Goose SMAWK row minima: ok");
}
