import std;

struct SelectionBand { low: i64, high: i64 }

fn selection_insertion_sort_range<T, F: fn(T, T) -> bool>(data: T[>..]&, low: i64, high: i64) {
    for index in (low + 1)..high {
        var at = index;
        while at > low && F(data[at], data[at - 1]) {
            swap(data[at], data[at - 1]);
            at -= 1;
        }
    }
}

fn selection_median_three<T, F: fn(T, T) -> bool>(a: T, b: T, c: T) -> T {
    var left = a;
    var middle = b;
    var right = c;
    if F(middle, left) { swap(left, middle); }
    if F(right, middle) { swap(middle, right); }
    if F(middle, left) { swap(left, middle); }
    return middle;
}

fn selection_partition_range<T, F: fn(T, T) -> bool>(data: T[>..]&, low: i64, high: i64, pivot: T) -> SelectionBand {
    var less_end = low;
    var current = low;
    var greater_start = high;
    while current < greater_start {
        if F(data[current], pivot) {
            swap(data[less_end], data[current]);
            less_end += 1;
            current += 1;
        } else if F(pivot, data[current]) {
            greater_start -= 1;
            swap(data[current], data[greater_start]);
        } else {
            current += 1;
        }
    }
    return SelectionBand { low: less_end, high: greater_start };
}

recursive fn selection_bfprt_range<T, F: fn(T, T) -> bool>(data: T[>..]&, low_start: i64, high_start: i64, nth_start: i64) -> T {
    var low = low_start;
    var high = high_start;
    loop {
        if high - low <= 5 {
            selection_insertion_sort_range(data, low, high, F);
            return data[nth_start];
        }
        let pivot = selection_median_of_medians(data, low, high, F);
        let band = selection_partition_range(data, low, high, pivot, F);
        if nth_start < band.low { high = band.low; }
        else if nth_start >= band.high { low = band.high; }
        else { return pivot; }
    }
}

recursive fn selection_median_of_medians<T, F: fn(T, T) -> bool>(data: T[>..]&, low: i64, high: i64) -> T {
    var medians = 0;
    var start = low;
    while start < high {
        let end = min(start + 5, high);
        selection_insertion_sort_range(data, start, end, F);
        let median = start + (end - start) / 2;
        swap(data[low + medians], data[median]);
        medians += 1;
        start = end;
    }
    return selection_bfprt_range(data, low, low + medians, low + medians / 2, F);
}

fn selection_introselect<T, F: fn(T, T) -> bool>(data: T[>..]&, nth: i64, initial_budget: i64) -> bool {
    var low: i64 = 0;
    var high = data.len;
    var budget = initial_budget;
    while high - low > 1 {
        if budget <= 0 {
            selection_bfprt_range(data, low, high, nth, F);
            return true;
        }
        budget -= high - low;
        let pivot = selection_median_three(data[low], data[low + (high - low) / 2], data[high - 1], F);
        let band = selection_partition_range(data, low, high, pivot, F);
        if nth < band.low { high = band.low; }
        else if nth >= band.high { low = band.high; }
        else { return true; }
    }
    return true;
}

fn select_nth<T, F: fn(T, T) -> bool>(data: T[>..]&, nth: i64) -> bool {
    if nth < 0 || nth >= data.len { return false; }
    return selection_introselect(data, nth, data.len * 2, F);
}

fn selection_less_i64(left: i64, right: i64) -> bool { return left < right; }
fn selection_greater_i64(left: i64, right: i64) -> bool { return left > right; }

fn selection_verify(input: i64[:], force_fallback: bool) {
    var sorted: i64[>..] = [];
    for value in input { sorted.push(value); }
    selection_insertion_sort_range(sorted, 0, sorted.len, selection_less_i64);
    for nth in sorted.len {
        var selected: i64[>..] = [];
        for value in input { selected.push(value); }
        if force_fallback { assert(selection_introselect(selected, nth, 0, selection_less_i64)); }
        else { assert(select_nth(selected, nth, selection_less_i64)); }
        assert(selected[nth] == sorted[nth]);
        for index in nth { assert(!selection_less_i64(selected[nth], selected[index])); }
        for index in (nth + 1)..selected.len { assert(!selection_less_i64(selected[index], selected[nth])); }
    }
}

fn main() {
    selection_verify([5, 1, 5, 3, 9, 3, 0, 5, -2, 9, 1], false);
    selection_verify([5, 1, 5, 3, 9, 3, 0, 5, -2, 9, 1], true);
    var ascending: i64[>..] = [];
    var descending: i64[>..] = [];
    var duplicates: i64[>..] = [];
    for index in 65 {
        ascending.push(index);
        descending.push(64 - index);
        duplicates.push(7);
    }
    selection_verify(ascending, false);
    selection_verify(ascending, true);
    selection_verify(descending, false);
    selection_verify(descending, true);
    selection_verify(duplicates, false);
    selection_verify(duplicates, true);
    var descending_order: i64[>..] = [4, 1, 9, 2, 7, 4, 9];
    selection_insertion_sort_range(descending_order, 0, descending_order.len, selection_greater_i64);
    var descending_selected: i64[>..] = [4, 1, 9, 2, 7, 4, 9];
    assert(selection_introselect(descending_selected, 2, 0, selection_greater_i64));
    assert(descending_selected[2] == descending_order[2]);
    for index in 2 { assert(!selection_greater_i64(descending_selected[2], descending_selected[index])); }
    for index in 3..descending_selected.len { assert(!selection_greater_i64(descending_selected[index], descending_selected[2])); }
    var empty: i64[>..] = [];
    assert(!select_nth(empty, 0, selection_less_i64));
    var one: i64[>..] = [3];
    assert(!select_nth(one, -1, selection_less_i64));
    assert(!select_nth(one, 1, selection_less_i64));
    selection_verify([4, 1, 9, 2, 7, 4, 9], false);
    print("Goose generic introselect with BFPRT fallback: ok");
}
