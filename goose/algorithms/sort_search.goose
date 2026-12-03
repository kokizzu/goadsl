import std;

fn insertion_sort<T, F: fn(T, T) -> bool>(data: T[>..]&) {
    for i in 1..data.len {
        var j = i;
        while j > 0 && F(data[j], data[j - 1]) {
            swap(data[j], data[j - 1]);
            j -= 1;
        }
    }
}

fn cocktail_sort<T, F: fn(T, T) -> bool>(data: T[>..]&) {
    var left = 0;
    var right = data.len - 1;
    while left < right {
        var last = left;
        for i in left..right {
            if F(data[i + 1], data[i]) {
                swap(data[i], data[i + 1]);
                last = i;
            }
        }
        right = last;
        if left >= right { break; }
        last = right;
        var i = right;
        while i > left {
            if F(data[i], data[i - 1]) {
                swap(data[i], data[i - 1]);
                last = i - 1;
            }
            i -= 1;
        }
        left = last;
    }
}

fn comb_sort<T, F: fn(T, T) -> bool>(data: T[>..]&) {
    var gap = data.len;
    var swapped = true;
    while gap > 1 || swapped {
        gap = gap * 10 / 13;
        if gap < 1 { gap = 1; }
        swapped = false;
        var i = 0;
        while i + gap < data.len {
            if F(data[i + gap], data[i]) {
                swap(data[i], data[i + gap]);
                swapped = true;
            }
            i += 1;
        }
    }
}

fn heap_sift_down<T, F: fn(T, T) -> bool>(data: T[>..]&, root_start: i64, end: i64) {
    var root = root_start;
    loop {
        let left = root * 2 + 1;
        if left >= end { return; }
        var child = left;
        if left + 1 < end && F(data[left], data[left + 1]) { child = left + 1; }
        if !F(data[root], data[child]) { return; }
        swap(data[root], data[child]);
        root = child;
    }
}

fn heap_sort<T, F: fn(T, T) -> bool>(data: T[>..]&) {
    var root = data.len / 2;
    while root > 0 {
        root -= 1;
        heap_sift_down(data, root, data.len, F);
    }
    var end = data.len;
    while end > 1 {
        end -= 1;
        swap(data[0], data[end]);
        heap_sift_down(data, 0, end, F);
    }
}

fn heap_sort_range<T, F: fn(T, T) -> bool>(data: T[>..]&, base: i64, length: i64) {
    var root = length / 2;
    while root > 0 {
        root -= 1;
        heap_sift_down(data, base + root, base + length, F);
    }
    var end = length;
    while end > 1 {
        end -= 1;
        swap(data[base], data[base + end]);
        heap_sift_down(data, base, base + end, F);
    }
}

fn insertion_sort_range<T, F: fn(T, T) -> bool>(data: T[>..]&, low: i64, high: i64) {
    for i in (low + 1)..high {
        var at = i;
        while at > low && F(data[at], data[at - 1]) {
            swap(data[at], data[at - 1]);
            at -= 1;
        }
    }
}

recursive fn quick_sort_range<T, F: fn(T, T) -> bool>(data: T[>..]&, start: i64, end: i64, depth_start: i64) {
    var low = start;
    var high = end;
    var depth = depth_start;
    loop {
        if high - low <= 16 {
            insertion_sort_range(data, low, high, F);
            return;
        }
        if depth == 0 {
            heap_sort_range(data, low, high - low, F);
            return;
        }
        depth -= 1;
        let pivot = copy(data[low + (high - low) / 2]);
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
        if less_end - low < high - greater_start {
            quick_sort_range(data, low, less_end, depth, F);
            low = greater_start;
        } else {
            quick_sort_range(data, greater_start, high, depth, F);
            high = less_end;
        }
    }
}

fn quick_sort<T, F: fn(T, T) -> bool>(data: T[>..]&) {
    var depth = 0;
    var remaining = data.len;
    while remaining > 1 {
        remaining /= 2;
        depth += 2;
    }
    quick_sort_range(data, 0, data.len, depth, F);
}

fn shell_sort<T, F: fn(T, T) -> bool>(data: T[>..]&) {
    var gaps: i64[>..] = [1, 4, 10, 23, 57, 132, 301, 701];
    var next = gaps[gaps.len - 1] * 9 / 4;
    while next < data.len {
        gaps.push(next);
        next = next * 9 / 4;
    }
    var gap_index = gaps.len;
    while gap_index > 0 {
        gap_index -= 1;
        let gap = gaps[gap_index];
        for i in gap..data.len {
            var at = i;
            while at >= gap && F(data[at], data[at - gap]) {
                swap(data[at], data[at - gap]);
                at -= gap;
            }
        }
    }
}

fn lower_bound<T, F: fn(T, T) -> bool>(data: T[:], value: T) -> i64 {
    var lo = 0;
    var hi = data.len;
    while lo < hi {
        let mid = lo + (hi - lo) / 2;
        if F(data[mid], value) { lo = mid + 1; }
        else { hi = mid; }
    }
    return lo;
}

fn binary_search<T, F: fn(T, T) -> bool>(data: T[:], value: T) -> i64 {
    let at = lower_bound(data, value, F);
    if at < data.len && !F(value, data[at]) { return at; }
    return -1;
}

fn jump_search<T, F: fn(T, T) -> bool>(data: T[:], value: T) -> i64 {
    if data.len == 0 { return -1; }
    var step = 1;
    while step < data.len / step { step += 1; }
    var start = 0;
    var end = step;
    while start < data.len {
        let last = if end < data.len { end } else { data.len };
        if !F(data[last - 1], value) { break; }
        start = end;
        end += step;
    }
    if start >= data.len { return -1; }
    let last = if end < data.len { end } else { data.len };
    for i in start..last {
        if !F(data[i], value) {
            if !F(value, data[i]) { return i; }
            return -1;
        }
    }
    return -1;
}

fn upper_bound<T, F: fn(T, T) -> bool>(data: T[:], value: T) -> i64 {
    var lo = 0;
    var hi = data.len;
    while lo < hi {
        let mid = lo + (hi - lo) / 2;
        if !F(value, data[mid]) { lo = mid + 1; }
        else { hi = mid; }
    }
    return lo;
}

fn reverse_range<T>(data: T[>..]&, start: i64, end: i64) {
    var left = start;
    var right = end;
    while left < right - 1 {
        right -= 1;
        swap(data[left], data[right]);
        left += 1;
    }
}

fn rotate_range<T>(data: T[>..]&, first: i64, middle: i64, last: i64) {
    reverse_range(data, first, middle);
    reverse_range(data, middle, last);
    reverse_range(data, first, last);
}

recursive fn inplace_merge<T, F: fn(T, T) -> bool>(data: T[>..]&, first: i64, middle: i64, last: i64) {
    if first == middle || middle == last || !F(data[middle], data[middle - 1]) { return; }
    if last - first == 2 {
        swap(data[first], data[middle]);
        return;
    }
    var first_cut = first;
    var second_cut = middle;
    if middle - first > last - middle {
        first_cut = first + (middle - first) / 2;
        second_cut = middle + lower_bound(data[middle..last], data[first_cut], F);
    } else {
        second_cut = middle + (last - middle) / 2;
        first_cut = first + upper_bound(data[first..middle], data[second_cut], F);
    }
    let new_middle = first_cut + second_cut - middle;
    rotate_range(data, first_cut, middle, second_cut);
    inplace_merge(data, first, first_cut, new_middle, F);
    inplace_merge(data, new_middle, second_cut, last, F);
}

fn in_place_merge_sort<T, F: fn(T, T) -> bool>(data: T[>..]&) {
    var width = 1;
    while width < data.len {
        var start = 0;
        while start + width < data.len {
            let middle = start + width;
            let end = if start + width * 2 < data.len { start + width * 2 } else { data.len };
            inplace_merge(data, start, middle, end, F);
            start += width * 2;
        }
        width *= 2;
    }
}

fn stable_merge_sort<T, F: fn(T, T) -> bool>(data: T[>..]&) {
    var temporary: T[>..] = [];
    temporary.resize(data.len, default<T>());
    var width = 1;
    while width < data.len {
        var start = 0;
        while start < data.len {
            let middle = if start + width < data.len { start + width } else { data.len };
            let end = if start + width * 2 < data.len { start + width * 2 } else { data.len };
            var left = start;
            var right = middle;
            var output = start;
            while left < middle && right < end {
                if F(data[right], data[left]) {
                    temporary[output] .= data[right];
                    right += 1;
                } else {
                    temporary[output] .= data[left];
                    left += 1;
                }
                output += 1;
            }
            while left < middle {
                temporary[output] .= data[left];
                left += 1;
                output += 1;
            }
            while right < end {
                temporary[output] .= data[right];
                right += 1;
                output += 1;
            }
            start += width * 2;
        }
        for i in data.len { data[i] .= temporary[i]; }
        width *= 2;
    }
}

fn interpolation_search(data: i64[:], value: i64) -> i64 {
    if data.len == 0 { return -1; }
    var low = 0;
    var high = data.len - 1;
    const SIGN_BIT: u64 = 9223372036854775808;
    while low <= high && value >= data[low] && value <= data[high] {
        if data[low] == data[high] {
            if data[low] == value { return low; }
            return -1;
        }
        let low_key = (data[low] as! u64) ^ SIGN_BIT;
        let high_key = (data[high] as! u64) ^ SIGN_BIT;
        let value_key = (value as! u64) ^ SIGN_BIT;
        let delta: f64 = value_key - low_key;
        let span: f64 = high_key - low_key;
        let fraction = delta / span;
        let index_distance: f64 = high - low;
        var at = low + (fraction * index_distance) as! i64;
        if at < low { at = low; }
        if at > high { at = high; }
        if data[at] == value { return at; }
        if data[at] < value { low = at + 1; }
        else { high = at - 1; }
    }
    return -1;
}

fn less_i64(a: i64, b: i64) -> bool { a < b }
fn less_u8(a: u8, b: u8) -> bool { a < b }

fn main() {
    var source: i64[>..] = [9, 3, 3, -4, 0, 20, 3, -10];
    let cases = ["insertion", "cocktail", "comb", "shell", "heap", "quick", "stable", "in-place"];
    for case in cases {
        var data = copy(source);
        if case == "insertion" { insertion_sort(data, less_i64); }
        else if case == "cocktail" { cocktail_sort(data, less_i64); }
        else if case == "comb" { comb_sort(data, less_i64); }
        else if case == "shell" { shell_sort(data, less_i64); }
        else if case == "heap" { heap_sort(data, less_i64); }
        else if case == "quick" { quick_sort(data, less_i64); }
        else if case == "stable" { stable_merge_sort(data, less_i64); }
        else { in_place_merge_sort(data, less_i64); }
        assert(data == [-10, -4, 0, 3, 3, 3, 9, 20]);
    }
    var sorted: i64[>..] = [-10, -4, 0, 3, 3, 3, 9, 20];
    assert(binary_search(sorted, 3, less_i64) == 3);
    assert(jump_search(sorted, 9, less_i64) == 6);
    assert(jump_search(sorted, 12, less_i64) == -1);
    assert(interpolation_search(sorted, -10) == 0);
    assert(interpolation_search(sorted, 3) >= 0);
    assert(interpolation_search(sorted, 12) == -1);
    var bytes: u8[>..] = [5, 1, 4, 1, 3];
    insertion_sort(bytes, less_u8);
    let expected_bytes: u8[>..] = [1, 1, 3, 4, 5];
    assert(bytes == expected_bytes);
    print("Goose generic sorting and searching: ok");
}
