import std;

struct Item { weight: i64, value: i64 }

fn knapsack_01(items: Item[:], capacity: i64, selected: i64[>..]&) -> i64 {
    for _ in selected.len { selected.pop(); }
    if capacity < 0 { return -1; }
    for item in items { if item.weight < 0 { return -1; } }
    let width = capacity + 1;
    let rows = items.len + 1;
    var dp: i64[>..] = [];
    for _ in rows * width { dp.push(0); }
    for i in items.len {
        let item = items[i];
        let old_row = i * width;
        let new_row = (i + 1) * width;
        for c in width {
            var best = dp[old_row + c];
            if item.weight <= c && item.value > 0 {
                let base = dp[old_row + c - item.weight];
                if base > 9223372036854775807 - item.value { return -1; }
                let candidate = base + item.value;
                if candidate > best { best = candidate; }
            }
            dp[new_row + c] = best;
        }
    }
    var remaining = capacity;
    var i = items.len;
    while i > 0 {
        if dp[i * width + remaining] != dp[(i - 1) * width + remaining] {
            selected.push(i - 1);
            remaining -= items[i - 1].weight;
        }
        i -= 1;
    }
    var left = 0;
    var right = selected.len - 1;
    while left < right { swap(selected[left], selected[right]); left += 1; right -= 1; }
    return dp[items.len * width + capacity];
}

fn knapsack_unbounded(items: Item[:], capacity: i64, counts: i64[>..]&) -> i64 {
    for _ in counts.len { counts.pop(); }
    if capacity < 0 { return -1; }
    for item in items { if item.weight <= 0 { return -1; } }
    var best: i64[>..] = [];
    var choice: i64[>..] = [];
    for _ in capacity + 1 { best.push(0); choice.push(-1); }
    for c in 1..capacity + 1 {
        for i in items.len {
            let item = items[i];
            if item.weight > c || item.value <= 0 { continue; }
            let base = best[c - item.weight];
            if base > 9223372036854775807 - item.value { return -1; }
            let candidate = base + item.value;
            if candidate > best[c] { best[c] = candidate; choice[c] = i; }
        }
    }
    for _ in items.len { counts.push(0); }
    var remaining = capacity;
    while remaining > 0 && choice[remaining] >= 0 {
        let index = choice[remaining];
        counts[index] += 1;
        remaining -= items[index].weight;
    }
    return best[capacity];
}

fn main() {
    let items: Item[>..] = [
        Item { weight: 6, value: 30 }, Item { weight: 5, value: 24 },
        Item { weight: 5, value: 20 }, Item { weight: 3, value: 14 },
    ];
    var selected: i64[>..] = [];
    assert(knapsack_01(items, 11, selected) == 54);
    assert(selected.len == 2 && selected[0] == 0 && selected[1] == 1);
    let repeatable: Item[>..] = [
        Item { weight: 6, value: 30 }, Item { weight: 5, value: 24 }, Item { weight: 3, value: 14 },
    ];
    var counts: i64[>..] = [];
    assert(knapsack_unbounded(repeatable, 11, counts) == 54);
    assert(counts[0] == 1 && counts[1] == 1 && counts[2] == 0);
    assert(knapsack_unbounded([Item { weight: 0, value: 3 }], 10, counts) == -1);
    let huge: Item[>..] = [Item { weight: 1, value: 9223372036854775807 }, Item { weight: 1, value: 1 }];
    assert(knapsack_01(huge, 2, selected) == -1);
    assert(knapsack_unbounded(huge[..1], 2, counts) == -1);
    print("Goose knapsack: ok");
}
