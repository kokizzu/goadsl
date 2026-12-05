import std;

struct SortItem { key: i64, order: i64 }
struct TimRun { base: i64, length: i64 }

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

struct PDQIndexOrder { left: i64, right: i64, swaps: i64 }
struct PDQChoice { pivot: i64, hint: i64 }
struct PDQPartition { pivot: i64, already_partitioned: bool }

fn pdq_order_index<T, F: fn(T, T) -> bool>(data: T[>..]&, left: i64, right: i64, swaps: i64) -> PDQIndexOrder {
    if F(data[right], data[left]) {
        return PDQIndexOrder{left: right, right: left, swaps: swaps + 1};
    }
    return PDQIndexOrder{left: left, right: right, swaps: swaps};
}

fn pdq_median_index<T, F: fn(T, T) -> bool>(data: T[>..]&, a: i64, b: i64, c: i64, swaps: i64) -> PDQChoice {
    let ab = pdq_order_index(data, a, b, swaps, F);
    let bc = pdq_order_index(data, ab.right, c, ab.swaps, F);
    let middle = pdq_order_index(data, ab.left, bc.left, bc.swaps, F);
    return PDQChoice{pivot: middle.right, hint: middle.swaps};
}

fn pdq_median_adjacent<T, F: fn(T, T) -> bool>(data: T[>..]&, at: i64, swaps: i64) -> PDQChoice {
    return pdq_median_index(data, at - 1, at, at + 1, swaps, F);
}

fn choose_pdq_pivot<T, F: fn(T, T) -> bool>(data: T[>..]&, low: i64, high: i64) -> PDQChoice {
    let length = high - low;
    var i = low + length / 4;
    var j = low + length / 2;
    var k = low + length / 4 * 3;
    var swaps = 0;
    if length >= 8 {
        if length >= 50 {
            let mi = pdq_median_adjacent(data, i, swaps, F);
            i = mi.pivot;
            swaps = mi.hint;
            let mj = pdq_median_adjacent(data, j, swaps, F);
            j = mj.pivot;
            swaps = mj.hint;
            let mk = pdq_median_adjacent(data, k, swaps, F);
            k = mk.pivot;
            swaps = mk.hint;
        }
        let center = pdq_median_index(data, i, j, k, swaps, F);
        j = center.pivot;
        swaps = center.hint;
    }
    if swaps == 0 { return PDQChoice{pivot: j, hint: 1}; }
    if swaps == 12 { return PDQChoice{pivot: j, hint: 2}; }
    return PDQChoice{pivot: j, hint: 0};
}

fn break_pdq_patterns<T>(data: T[>..]&, low: i64, high: i64) {
    let length = high - low;
    if length < 8 { return; }
    var state: u64 = length as! u64;
    var at = low + length / 2 - 1;
    while at <= low + length / 2 + 1 {
        state = state ^ (state << 13);
        state = state ^ (state >> 7);
        state = state ^ (state << 17);
        let other = low + (state % (length as! u64)) as! i64;
        swap(data[at], data[other]);
        at += 1;
    }
}

fn partition_pdq<T, F: fn(T, T) -> bool>(data: T[>..]&, low: i64, high: i64, pivot: i64) -> PDQPartition {
    swap(data[low], data[pivot]);
    var i = low + 1;
    var j = high - 1;
    while i <= j && F(data[i], data[low]) { i += 1; }
    while i <= j && !F(data[j], data[low]) { j -= 1; }
    if i > j {
        swap(data[j], data[low]);
        return PDQPartition{pivot: j, already_partitioned: true};
    }
    swap(data[i], data[j]);
    i += 1;
    j -= 1;
    loop {
        while i <= j && F(data[i], data[low]) { i += 1; }
        while i <= j && !F(data[j], data[low]) { j -= 1; }
        if i > j { break; }
        swap(data[i], data[j]);
        i += 1;
        j -= 1;
    }
    swap(data[j], data[low]);
    return PDQPartition{pivot: j, already_partitioned: false};
}

fn partition_pdq_equal<T, F: fn(T, T) -> bool>(data: T[>..]&, low: i64, high: i64, pivot: i64) -> i64 {
    swap(data[low], data[pivot]);
    var i = low + 1;
    var j = high - 1;
    loop {
        while i <= j && !F(data[low], data[i]) { i += 1; }
        while i <= j && F(data[low], data[j]) { j -= 1; }
        if i > j { break; }
        swap(data[i], data[j]);
        i += 1;
        j -= 1;
    }
    return i;
}

fn partial_pdq_insertion<T, F: fn(T, T) -> bool>(data: T[>..]&, low: i64, high: i64) -> bool {
    var i = low + 1;
    for _ in 5 {
        while i < high && !F(data[i], data[i - 1]) { i += 1; }
        if i == high { return true; }
        if high - low < 50 { return false; }
        swap(data[i], data[i - 1]);
        var left = i - 1;
        while left > low && F(data[left], data[left - 1]) {
            swap(data[left], data[left - 1]);
            left -= 1;
        }
        var right = i + 1;
        while right < high && F(data[right], data[right - 1]) {
            swap(data[right], data[right - 1]);
            right += 1;
        }
    }
    return false;
}

recursive fn pdq_sort_range<T, F: fn(T, T) -> bool>(data: T[>..]&, start: i64, end: i64, bad_allowed: i64) {
    var low = start;
    var high = end;
    var limit = bad_allowed;
    var was_balanced = true;
    var was_partitioned = true;
    loop {
        let length = high - low;
        if length <= 12 {
            insertion_sort_range(data, low, high, F);
            return;
        }
        if limit == 0 {
            heap_sort_range(data, low, high - low, F);
            return;
        }
        if !was_balanced {
            break_pdq_patterns(data, low, high);
            limit -= 1;
        }
        let choice = choose_pdq_pivot(data, low, high, F);
        var pivot = choice.pivot;
        var hint = choice.hint;
        if hint == 2 {
            reverse_range(data, low, high);
            pivot = high - 1 - (pivot - low);
            hint = 1;
        }
        if was_balanced && was_partitioned && hint == 1 && partial_pdq_insertion(data, low, high, F) {
            return;
        }
        if low > 0 && !F(data[low - 1], data[pivot]) {
            low = partition_pdq_equal(data, low, high, pivot, F);
            continue;
        }
        let part = partition_pdq(data, low, high, pivot, F);
        was_partitioned = part.already_partitioned;
        let left_len = part.pivot - low;
        let right_len = high - part.pivot - 1;
        let balance_threshold = length / 8;
        if left_len < right_len {
            was_balanced = left_len >= balance_threshold;
            pdq_sort_range(data, low, part.pivot, limit, F);
            low = part.pivot + 1;
        } else {
            was_balanced = right_len >= balance_threshold;
            pdq_sort_range(data, part.pivot + 1, high, limit, F);
            high = part.pivot;
        }
    }
}

fn pdq_sort<T, F: fn(T, T) -> bool>(data: T[>..]&) {
    var depth = 0;
    var remaining = data.len;
    while remaining > 1 {
        remaining /= 2;
        depth += 1;
    }
    pdq_sort_range(data, 0, data.len, depth, F);
}

fn tim_min_run(length: i64) -> i64 {
    var remaining = length;
    var rounded = 0;
    while remaining >= 32 {
        rounded |= remaining & 1;
        remaining /= 2;
    }
    return remaining + rounded;
}

fn tim_reverse<T>(data: T[>..]&, start: i64, end: i64) {
    var left = start;
    var right = end;
    while left < right - 1 {
        right -= 1;
        swap(data[left], data[right]);
        left += 1;
    }
}

fn tim_count_run<T, F: fn(T, T) -> bool>(data: T[>..]&, start: i64) -> i64 {
    var end = start + 2;
    if F(data[start + 1], data[start]) {
        while end < data.len && F(data[end], data[end - 1]) { end += 1; }
        tim_reverse(data, start, end);
        return end;
    }
    while end < data.len && !F(data[end], data[end - 1]) { end += 1; }
    return end;
}

fn tim_binary_insertion<T, F: fn(T, T) -> bool>(data: T[>..]&, start: i64, end: i64, sorted_end: i64) {
    for index in sorted_end..end {
        let value = data[index];
        var low = start;
        var high = index;
        while low < high {
            let middle = low + (high - low) / 2;
            if F(value, data[middle]) { high = middle; }
            else { low = middle + 1; }
        }
        var at = index;
        while at > low {
            data[at] .= data[at - 1];
            at -= 1;
        }
        data[low] .= value;
    }
}

fn tim_merge_at<T, F: fn(T, T) -> bool>(data: T[>..]&, runs: TimRun[>..]&, index: i64, temporary: T[>..]&) {
    let left = runs[index];
    let right = runs[index + 1];
    let left_end = left.base + left.length;
    let right_end = right.base + right.length;
    if F(data[right.base], data[left_end - 1]) {
        while temporary.len > 0 { temporary.pop(); }
        if left.length <= right.length {
            for at in left.base..left_end { temporary.push(data[at]); }
            var left_at = 0;
            var right_at = right.base;
            var output = left.base;
            while left_at < temporary.len && right_at < right_end {
                if F(data[right_at], temporary[left_at]) {
                    data[output] .= data[right_at];
                    right_at += 1;
                } else {
                    data[output] .= temporary[left_at];
                    left_at += 1;
                }
                output += 1;
            }
            while left_at < temporary.len {
                data[output] .= temporary[left_at];
                left_at += 1;
                output += 1;
            }
        } else {
            for at in right.base..right_end { temporary.push(data[at]); }
            var left_at = left_end - 1;
            var right_at = temporary.len - 1;
            var output = right_end - 1;
            while left_at >= left.base && right_at >= 0 {
                if F(temporary[right_at], data[left_at]) {
                    data[output] .= data[left_at];
                    left_at -= 1;
                } else {
                    data[output] .= temporary[right_at];
                    right_at -= 1;
                }
                output -= 1;
            }
            while right_at >= 0 {
                data[output] .= temporary[right_at];
                right_at -= 1;
                output -= 1;
            }
        }
    }
    runs[index].length = left.length + right.length;
    runs.remove_at(index + 1);
}

fn tim_collapse_runs<T, F: fn(T, T) -> bool>(data: T[>..]&, runs: TimRun[>..]&, temporary: T[>..]&) {
    loop {
        let count = runs.len;
        if count < 2 { return; }
        var index = count - 2;
        if (count >= 3 && runs[count - 3].length <= runs[count - 2].length + runs[count - 1].length) ||
            (count >= 4 && runs[count - 4].length <= runs[count - 2].length + runs[count - 1].length) {
            if count >= 3 && runs[count - 3].length < runs[count - 1].length { index -= 1; }
        } else if runs[index].length > runs[index + 1].length {
            return;
        }
        tim_merge_at(data, runs, index, temporary, F);
    }
}

fn tim_sort<T, F: fn(T, T) -> bool>(data: T[>..]&) {
    if data.len < 2 { return; }
    let min_run = tim_min_run(data.len);
    var runs: TimRun[>..] = [];
    var temporary: T[>..] = [];
    var start = 0;
    while start < data.len {
        var run_end = tim_count_run(data, start, F);
        var force_end = start + min_run;
        if force_end > data.len { force_end = data.len; }
        if run_end < force_end {
            tim_binary_insertion(data, start, force_end, run_end, F);
            run_end = force_end;
        }
        runs.push(TimRun { base: start, length: run_end - start });
        tim_collapse_runs(data, runs, temporary, F);
        start = run_end;
    }
    while runs.len > 1 {
        var index = runs.len - 2;
        if index > 0 && runs[index - 1].length < runs[index + 1].length { index -= 1; }
        tim_merge_at(data, runs, index, temporary, F);
    }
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
    var lo = 0;
    var hi = data.len;
    while lo < hi {
        let mid = lo + (hi - lo) / 2;
        if F(data[mid], value) { lo = mid + 1; }
        else if F(value, data[mid]) { hi = mid; }
        else { return mid; }
    }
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

const IN_PLACE_MERGE_THRESHOLD: i64 = 32;

fn rotate_range<T>(data: T[>..]&, first: i64, middle: i64, last: i64) {
    reverse_range(data, first, middle);
    reverse_range(data, middle, last);
    reverse_range(data, first, last);
}

fn insertion_merge<T, F: fn(T, T) -> bool>(data: T[>..]&, first: i64, middle: i64, last: i64) {
	var i = first;
	var j = middle;
	while i < j && j < last {
		if !F(data[j], data[i]) {
			i += 1;
			continue;
		}
		let value = copy(data[j]);
		var move_from = j;
		while move_from > i {
			data[move_from] .= data[move_from - 1];
			move_from -= 1;
		}
		data[i] .= value;
		i += 1;
		j += 1;
	}
}

recursive fn inplace_merge<T, F: fn(T, T) -> bool>(data: T[>..]&, first: i64, middle: i64, last: i64, threshold: i64) {
    if first == middle || middle == last || !F(data[middle], data[middle - 1]) { return; }
    if threshold > 0 && last - first <= threshold {
        insertion_merge(data, first, middle, last, F);
        return;
    }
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
    inplace_merge(data, first, first_cut, new_middle, threshold, F);
    inplace_merge(data, new_middle, second_cut, last, threshold, F);
}

fn swap_ranges<T>(data: T[>..]&, first: i64, second: i64, length: i64) {
    for offset in length { swap(data[first + offset], data[second + offset]); }
}

fn rotate_by_block_swaps<T>(data: T[>..]&, first: i64, middle: i64, last: i64) {
    var left = middle - first;
    var right = last - middle;
    while left != right {
        if left > right {
            swap_ranges(data, middle - left, middle, right);
            left -= right;
        } else {
            swap_ranges(data, middle - left, middle + right - left, left);
            right -= left;
        }
    }
    swap_ranges(data, middle - left, middle, left);
}

recursive fn inplace_merge_symmetric<T, F: fn(T, T) -> bool>(data: T[>..]&, first: i64, middle: i64, last: i64, threshold: i64) {
    if first == middle || middle == last || !F(data[middle], data[middle - 1]) { return; }
    if threshold > 0 && last - first <= threshold {
        insertion_merge(data, first, middle, last, F);
        return;
    }

    if middle - first == 1 {
        var low = middle;
        var high = last;
        while low < high {
            let mid = low + (high - low) / 2;
            if F(data[mid], data[first]) { low = mid + 1; }
            else { high = mid; }
        }
        var at = first;
        while at < low - 1 {
            swap(data[at], data[at + 1]);
            at += 1;
        }
        return;
    }
    if last - middle == 1 {
        var low = first;
        var high = middle;
        while low < high {
            let mid = low + (high - low) / 2;
            if !F(data[middle], data[mid]) { low = mid + 1; }
            else { high = mid; }
        }
        var at = middle;
        while at > low {
            swap(data[at], data[at - 1]);
            at -= 1;
        }
        return;
    }

    let mid = first + (last - first) / 2;
    let n = mid + middle;
    var start = first;
    var right = middle;
    if middle > mid {
        start = n - last;
        right = mid;
    }
    let p = n - 1;
    while start < right {
        let cut = start + (right - start) / 2;
        if !F(data[p - cut], data[cut]) { start = cut + 1; }
        else { right = cut; }
    }

    let end = n - start;
    if start < middle && middle < end {
        rotate_by_block_swaps(data, start, middle, end);
    }
    if first < start && start < mid {
        inplace_merge_symmetric(data, first, start, mid, threshold, F);
    }
    if mid < end && end < last {
        inplace_merge_symmetric(data, mid, end, last, threshold, F);
    }
}

fn in_place_merge_sort_with_threshold<T, F: fn(T, T) -> bool>(data: T[>..]&, threshold: i64) {
    var width = 1;
    while width < data.len {
        var start = 0;
        while start + width < data.len {
            let middle = start + width;
            let end = if start + width * 2 < data.len { start + width * 2 } else { data.len };
            inplace_merge(data, start, middle, end, threshold, F);
            start += width * 2;
        }
        width *= 2;
    }
}

fn in_place_merge_symmetric_sort_with_threshold<T, F: fn(T, T) -> bool>(data: T[>..]&, threshold: i64) {
    var width = 1;
    while width < data.len {
        var start = 0;
        while start + width < data.len {
            let middle = start + width;
            let end = if start + width * 2 < data.len { start + width * 2 } else { data.len };
            inplace_merge_symmetric(data, start, middle, end, threshold, F);
            start += width * 2;
        }
        width *= 2;
    }
}

fn in_place_merge_sort<T, F: fn(T, T) -> bool>(data: T[>..]&) {
	in_place_merge_symmetric_sort_with_threshold(data, IN_PLACE_MERGE_THRESHOLD, F);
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

fn radix_scatter<T>(source_values: T[:], source_keys: u64[:], target_values: T[>..]&, target_keys: u64[>..]&, shift: u64) {
    var counts: i64[256] = [0; 256];
    for key in source_keys {
        let digit = ((key >> shift) & 255) as! i64;
        counts[digit] += 1;
    }
    var offsets: i64[256] = [0; 256];
    var total = 0;
    for digit in 256 {
        offsets[digit] = total;
        total += counts[digit];
    }
    for index in source_keys.len {
        let key = source_keys[index];
        let digit = ((key >> shift) & 255) as! i64;
        let at = offsets[digit];
        target_values[at] .= source_values[index];
        target_keys[at] = key;
        offsets[digit] += 1;
    }
}

fn radix_sort_keys<T>(data: T[>..]&, keys: u64[>..]&) {
    if data.len < 2 { return; }
    let first = keys[0];
    var differing: u64 = 0;
    for key in keys { differing |= key ^ first; }
    if differing == 0 { return; }

    var passes = 0;
    while differing > 0 { passes += 1; differing >>= 8; }
    var first_values: T[>..] = copy(data);
    var second_values: T[>..] = [];
    second_values.resize(data.len, default<T>());
    var first_keys = copy(keys);
    var second_keys: u64[>..] = [];
    second_keys.resize(keys.len, 0);
    var source_is_first = true;
    for pass in passes {
        let shift = (pass * 8) as! u64;
        if source_is_first {
            radix_scatter(first_values, first_keys, second_values, second_keys, shift);
        } else {
            radix_scatter(second_values, second_keys, first_values, first_keys, shift);
        }
        source_is_first = !source_is_first;
    }
    for index in data.len {
        if source_is_first { data[index] .= first_values[index]; }
        else { data[index] .= second_values[index]; }
    }
}

fn radix_sort_u64<T, F: fn(T) -> u64>(data: T[>..]&) {
    var keys: u64[>..] = [];
    for value in data { keys.push(F(value)); }
    radix_sort_keys(data, keys);
}

fn radix_sort_i64<T, F: fn(T) -> i64>(data: T[>..]&) {
    const SIGN_BIT: u64 = 9223372036854775808;
    var keys: u64[>..] = [];
    for value in data { keys.push((F(value) as! u64) ^ SIGN_BIT); }
    radix_sort_keys(data, keys);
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
fn less_sort_item(a: SortItem, b: SortItem) -> bool { a.key < b.key }
fn sort_item_key_i64(item: SortItem) -> i64 { item.key }
fn radix_identity_u64(value: u64) -> u64 { value }

fn main() {
    var source: i64[>..] = [9, 3, 3, -4, 0, 20, 3, -10];
    let cases = ["insertion", "cocktail", "comb", "shell", "heap", "quick", "pdq", "tim", "stable", "in-place"];
    for case in cases {
        var data = copy(source);
        if case == "insertion" { insertion_sort(data, less_i64); }
        else if case == "cocktail" { cocktail_sort(data, less_i64); }
        else if case == "comb" { comb_sort(data, less_i64); }
        else if case == "shell" { shell_sort(data, less_i64); }
        else if case == "heap" { heap_sort(data, less_i64); }
        else if case == "quick" { quick_sort(data, less_i64); }
        else if case == "pdq" { pdq_sort(data, less_i64); }
        else if case == "tim" { tim_sort(data, less_i64); }
        else if case == "stable" { stable_merge_sort(data, less_i64); }
        else { in_place_merge_sort(data, less_i64); }
        assert(data == [-10, -4, 0, 3, 3, 3, 9, 20]);
    }
    var pdq_ascending: i64[>..] = [];
    var pdq_descending: i64[>..] = [];
    var pdq_equal: i64[>..] = [];
    var pdq_duplicates: i64[>..] = [];
    var pdq_organ_pipe: i64[>..] = [];
    var pdq_permutation: i64[>..] = [];
    var pdq_sparse: i64[>..] = [];
    for i in 2048 {
        pdq_ascending.push(i);
        pdq_descending.push(2048 - i);
        pdq_equal.push(7);
        pdq_duplicates.push((i * 7919 + i / 7) % 19);
        pdq_organ_pipe.push(if i <= 1024 { i } else { 2048 - i });
        pdq_permutation.push((i * 7919) % 2048);
        pdq_sparse.push(i);
    }
    var sparse_at = 257;
    while sparse_at + 1 < 2048 {
        swap(pdq_sparse[sparse_at], pdq_sparse[sparse_at + 1]);
        sparse_at += 509;
    }
    pdq_sort(pdq_ascending, less_i64);
    pdq_sort(pdq_descending, less_i64);
    pdq_sort(pdq_equal, less_i64);
    pdq_sort(pdq_duplicates, less_i64);
    pdq_sort(pdq_organ_pipe, less_i64);
    pdq_sort(pdq_permutation, less_i64);
    pdq_sort(pdq_sparse, less_i64);
    for i in 1..2048 {
        assert(pdq_ascending[i - 1] <= pdq_ascending[i]);
        assert(pdq_descending[i - 1] <= pdq_descending[i]);
        assert(pdq_equal[i - 1] <= pdq_equal[i]);
        assert(pdq_duplicates[i - 1] <= pdq_duplicates[i]);
        assert(pdq_organ_pipe[i - 1] <= pdq_organ_pipe[i]);
        assert(pdq_permutation[i - 1] <= pdq_permutation[i]);
        assert(pdq_sparse[i - 1] <= pdq_sparse[i]);
    }
    var pdq_bytes: u8[>..] = [3, 1, 2, 1, 0, 255, 2, 3, 0];
    pdq_sort(pdq_bytes, less_u8);
    let expected_pdq_bytes: u8[>..] = [0, 0, 1, 1, 2, 2, 3, 3, 255];
    assert(pdq_bytes == expected_pdq_bytes);
    var stable_items: SortItem[>..] = [];
    for i in 256 { stable_items.push(SortItem { key: (i * 73 + i / 9) % 17, order: i }); }
    tim_sort(stable_items, less_sort_item);
    for i in 1..256 {
        assert(stable_items[i - 1].key <= stable_items[i].key);
        if stable_items[i - 1].key == stable_items[i].key {
            assert(stable_items[i - 1].order < stable_items[i].order);
        }
    }
    var radix_signed: SortItem[>..] = [
        SortItem { key: 9223372036854775807, order: 0 },
        SortItem { key: -1, order: 1 },
        SortItem { key: 0, order: 2 },
        SortItem { key: -9223372036854775807 - 1, order: 3 },
        SortItem { key: -1, order: 4 },
        SortItem { key: 1, order: 5 },
    ];
    radix_sort_i64(radix_signed, sort_item_key_i64);
    let signed_expected: i64[6] = [-9223372036854775807 - 1, -1, -1, 0, 1, 9223372036854775807];
    let signed_orders: i64[6] = [3, 1, 4, 2, 5, 0];
    for i in signed_expected.len {
        assert(radix_signed[i].key == signed_expected[i]);
        assert(radix_signed[i].order == signed_orders[i]);
    }
    var radix_random: SortItem[>..] = [];
    var radix_state: u64 = 20261204;
    var radix_checksum_before: i64 = 0;
    for i in 4096 {
        radix_state += 0x9e3779b97f4a7c15;
        var mixed = radix_state;
        mixed = (mixed ^ (mixed >> 30)) * 0xbf58476d1ce4e5b9;
        mixed = (mixed ^ (mixed >> 27)) * 0x94d049bb133111eb;
        mixed = mixed ^ (mixed >> 31);
        let order = i;
        radix_random.push(SortItem { key: ((mixed % 129) as! i64) - 64, order: order });
        radix_checksum_before += order;
    }
    radix_sort_i64(radix_random, sort_item_key_i64);
    for i in 1..radix_random.len {
        assert(radix_random[i - 1].key <= radix_random[i].key);
        if radix_random[i - 1].key == radix_random[i].key {
            assert(radix_random[i - 1].order < radix_random[i].order);
        }
    }
    var radix_checksum_after: i64 = 0;
    for i in radix_random.len { radix_checksum_after += radix_random[i].order; }
    assert(radix_checksum_before == radix_checksum_after);
    var radix_unsigned: u64[>..] = [18446744073709551615, 0, 9223372036854775808, 7, 7, 1];
    radix_sort_u64(radix_unsigned, radix_identity_u64);
    let unsigned_expected: u64[6] = [0, 1, 7, 7, 9223372036854775808, 18446744073709551615];
    assert(radix_unsigned == unsigned_expected);
    var sorted: i64[>..] = [-10, -4, 0, 3, 3, 3, 9, 20];
    let binary_at = binary_search(sorted, 3, less_i64);
    assert(binary_at >= 0 && sorted[binary_at] == 3);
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
