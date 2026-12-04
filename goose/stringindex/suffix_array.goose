import std;

root struct SuffixArray {
    length: i64 = 0,
    text: u8[>..] = [],
    suffixes: i64[>..] = [],
    lcp: i64[>..] = [],
}

struct SuffixArrayFrame {
    values_start: i64 = 0,
    values_length: i64 = 0,
    is_s_start: i64 = 0,
    sum_s_start: i64 = 0,
    sum_s_length: i64 = 0,
    sum_l_start: i64 = 0,
    sum_l_length: i64 = 0,
    lms_start: i64 = 0,
    lms_length: i64 = 0,
}

fn suffix_array_key(suffix: i64, ranks: i64[:], length: i64, offset: i64, second: bool) -> i64 {
    if second {
        if offset >= length - suffix { return 0; }
        return ranks[suffix + offset] + 1;
    }
    return ranks[suffix] + 1;
}

fn suffix_array_counting_sort(order: i64[:], ranks: i64[:], classes: i64, length: i64, offset: i64, second: bool) -> i64[>..] {
    var counts: i64[>..] = [];
    for _ in classes + 1 { counts.push(0); }
    for suffix in order {
        let key = suffix_array_key(suffix, ranks, length, offset, second);
        counts[key] += 1;
    }
    var position = 0;
    for key in classes + 1 {
        let count = counts[key];
        counts[key] = position;
        position += count;
    }
    var sorted: i64[>..] = [];
    for _ in order.len { sorted.push(0); }
    for suffix in order {
        let key = suffix_array_key(suffix, ranks, length, offset, second);
        sorted[counts[key]] = suffix;
        counts[key] += 1;
    }
    return sorted;
}

fn suffix_array_second_rank(ranks: i64[:], suffix: i64, length: i64, offset: i64) -> i64 {
    if offset >= length - suffix { return -1; }
    return ranks[suffix + offset];
}

fn suffix_array_induce(values: i64[:], is_s: bool[:], sum_s: i64[:], sum_l: i64[:], lms_order: i64[:], suffixes: i64[>..]&) {
    for index in suffixes.len { suffixes[index] = -1; }
    var buffer: i64[>..] = [];
    for value in sum_s { buffer.push(value); }
    for suffix in lms_order {
        let bucket = values[suffix];
        suffixes[buffer[bucket]] = suffix;
        buffer[bucket] += 1;
    }
    buffer = [];
    for value in sum_l { buffer.push(value); }
    let last_bucket = values[values.len - 1];
    suffixes[buffer[last_bucket]] = values.len - 1;
    buffer[last_bucket] += 1;
    for index in suffixes.len {
        let suffix = suffixes[index];
        if suffix >= 1 && !is_s[suffix - 1] {
            let bucket = values[suffix - 1];
            suffixes[buffer[bucket]] = suffix - 1;
            buffer[bucket] += 1;
        }
    }
    buffer = [];
    for value in sum_l { buffer.push(value); }
    var index = suffixes.len - 1;
    while index >= 0 {
        let suffix = suffixes[index];
        if suffix >= 1 && is_s[suffix - 1] {
            let bucket = values[suffix - 1] + 1;
            buffer[bucket] -= 1;
            suffixes[buffer[bucket]] = suffix - 1;
        }
        index -= 1;
    }
}

fn suffix_array_induced(values: i64[:], upper: i64) -> i64[>..] {
    if values.len == 0 { return []; }
    if values.len == 1 { return [0]; }
    var current: i64[>..] = [];
    for value in values { current.push(value); }
    var current_upper = upper;
    var frames: SuffixArrayFrame[>..] = [];
    var saved_values: i64[>..] = [];
    var saved_is_s: bool[>..] = [];
    var saved_sum_s: i64[>..] = [];
    var saved_sum_l: i64[>..] = [];
    var saved_lms: i64[>..] = [];
    var order: i64[>..] = [];
    var complete = false;
    while !complete {
        let length = current.len;
        var is_s: bool[>..] = [];
        for _ in length { is_s.push(false); }
        is_s[length - 1] = true;
        var index = length - 2;
        while index >= 0 {
            is_s[index] = current[index] < current[index + 1] || (current[index] == current[index + 1] && is_s[index + 1]);
            index -= 1;
        }
        var sum_l: i64[>..] = [];
        var sum_s: i64[>..] = [];
        for _ in current_upper + 2 { sum_l.push(0); }
        for _ in current_upper + 1 { sum_s.push(0); }
        for position in length {
            let value = current[position];
            if is_s[position] { sum_l[value + 1] += 1; }
            else { sum_s[value] += 1; }
        }
        for value in current_upper + 1 {
            sum_s[value] += sum_l[value];
            sum_l[value + 1] += sum_s[value];
        }

        var suffixes: i64[>..] = [];
        var lms_map: i64[>..] = [];
        var lms: i64[>..] = [];
        for _ in length { suffixes.push(0); lms_map.push(-1); }
        for position in 1..length {
            if !is_s[position - 1] && is_s[position] {
                lms_map[position] = lms.len;
                lms.push(position);
            }
        }
        suffix_array_induce(current, is_s, sum_s, sum_l, lms, suffixes);
        if lms.len == 0 {
            order = copy(suffixes);
            complete = true;
            continue;
        }

        var sorted_lms: i64[>..] = [];
        for suffix in suffixes {
            if suffix >= 0 && lms_map[suffix] >= 0 { sorted_lms.push(suffix); }
        }
        var reduced: i64[>..] = [];
        for _ in lms.len { reduced.push(0); }
        var classes: i64 = 0;
        for sorted_index in 1..sorted_lms.len {
            let left = sorted_lms[sorted_index - 1];
            let right = sorted_lms[sorted_index];
            var left_end = length;
            var right_end = length;
            let next_left = lms_map[left] + 1;
            let next_right = lms_map[right] + 1;
            if next_left < lms.len { left_end = lms[next_left]; }
            if next_right < lms.len { right_end = lms[next_right]; }
            var equal = left_end - left == right_end - right;
            var offset: i64 = 0;
            while equal && left + offset < left_end {
                if current[left + offset] != current[right + offset] || is_s[left + offset] != is_s[right + offset] { equal = false; }
                offset += 1;
            }
            if !equal { classes += 1; }
            reduced[lms_map[sorted_lms[sorted_index]]] = classes;
        }

        var reduced_order: i64[>..] = [];
        if classes + 1 == lms.len {
            for _ in lms.len { reduced_order.push(0); }
            for position in reduced.len { reduced_order[reduced[position]] = position; }
            var ordered_lms: i64[>..] = [];
            for reduced_index in reduced_order { ordered_lms.push(lms[reduced_index]); }
            suffix_array_induce(current, is_s, sum_s, sum_l, ordered_lms, suffixes);
            order = copy(suffixes);
            complete = true;
        } else {
            let frame = SuffixArrayFrame {
                values_start: saved_values.len,
                values_length: current.len,
                is_s_start: saved_is_s.len,
                sum_s_start: saved_sum_s.len,
                sum_s_length: sum_s.len,
                sum_l_start: saved_sum_l.len,
                sum_l_length: sum_l.len,
                lms_start: saved_lms.len,
                lms_length: lms.len,
            };
            for value in current { saved_values.push(value); }
            for value in is_s { saved_is_s.push(value); }
            for value in sum_s { saved_sum_s.push(value); }
            for value in sum_l { saved_sum_l.push(value); }
            for value in lms { saved_lms.push(value); }
            current = copy(reduced);
            current_upper = classes;
            frames.push(frame);
        }
    }

    while frames.len > 0 {
        let frame = frames[frames.len - 1];
        frames.pop();
        var frame_values: i64[>..] = [];
        var frame_is_s: bool[>..] = [];
        var frame_sum_s: i64[>..] = [];
        var frame_sum_l: i64[>..] = [];
        var frame_lms: i64[>..] = [];
        for offset in frame.values_length { frame_values.push(saved_values[frame.values_start + offset]); }
        for offset in frame.values_length { frame_is_s.push(saved_is_s[frame.is_s_start + offset]); }
        for offset in frame.sum_s_length { frame_sum_s.push(saved_sum_s[frame.sum_s_start + offset]); }
        for offset in frame.sum_l_length { frame_sum_l.push(saved_sum_l[frame.sum_l_start + offset]); }
        for offset in frame.lms_length { frame_lms.push(saved_lms[frame.lms_start + offset]); }
        var ordered_lms: i64[>..] = [];
        for reduced_index in order { ordered_lms.push(frame_lms[reduced_index]); }
        var suffixes: i64[>..] = [];
        for _ in frame.values_length { suffixes.push(0); }
        suffix_array_induce(frame_values, frame_is_s, frame_sum_s, frame_sum_l, ordered_lms, suffixes);
        order = copy(suffixes);
    }
    return order;
}

fn suffix_array_byte_sais(input: u8[:]) -> i64[>..] {
    var values: i64[>..] = [];
    for value in input { values.push((value as! i64) + 1); }
    values.push(0);
    let full_order = suffix_array_induced(values, 256);
    var suffixes: i64[>..] = [];
    for rank in 1..full_order.len { suffixes.push(full_order[rank]); }
    return suffixes;
}

fn suffix_array_prefix_doubling(input: u8[:]) -> i64[>..] {
    var order: i64[>..] = [];
    var ranks: i64[>..] = [];
    for position in input.len { order.push(position); ranks.push(input[position]); }
    if input.len == 0 { return order; }
    let initial_order = suffix_array_counting_sort(order, ranks, 256, input.len, 0, false);
    order = copy(initial_order);
    var classes = 0;
    for position in input.len {
        if position == 0 || input[order[position]] != input[order[position - 1]] { classes += 1; }
        ranks[order[position]] = classes - 1;
    }
    var offset = 1;
    while classes < input.len {
        let second_sorted = suffix_array_counting_sort(order, ranks, classes, input.len, offset, true);
        let pair_sorted = suffix_array_counting_sort(second_sorted, ranks, classes, input.len, offset, false);
        order = copy(pair_sorted);
        var next_ranks: i64[>..] = [];
        for _ in input.len { next_ranks.push(0); }
        classes = 1;
        next_ranks[order[0]] = 0;
        for position in input.len - 1 {
            let previous = order[position];
            let current = order[position + 1];
            if ranks[previous] != ranks[current] || suffix_array_second_rank(ranks, previous, input.len, offset) != suffix_array_second_rank(ranks, current, input.len, offset) { classes += 1; }
            next_ranks[current] = classes - 1;
        }
        ranks = copy(next_ranks);
        if offset > input.len / 2 { offset = input.len; }
        else { offset *= 2; }
    }
    return order;
}

fn suffix_array_lcp(input: u8[:], order: i64[:]) -> i64[>..] {
    var rank_by_suffix: i64[>..] = [];
    var lcp: i64[>..] = [];
    for _ in input.len { rank_by_suffix.push(0); lcp.push(0); }
    for rank in input.len { rank_by_suffix[order[rank]] = rank; }
    var matched = 0;
    for suffix in input.len {
        let rank = rank_by_suffix[suffix];
        if rank == 0 { matched = 0; continue; }
        let previous = order[rank - 1];
        while matched < input.len - suffix && matched < input.len - previous && input[suffix + matched] == input[previous + matched] { matched += 1; }
        lcp[rank] = matched;
        if matched > 0 { matched -= 1; }
    }
    return lcp;
}

// Builds a byte suffix array with SA-IS and adjacent LCP values with Kasai's
// scan. Fixed-alphabet construction takes O(n+256) time and O(n) space.
fn suffix_array_init(index: SuffixArray&, input: u8[:]) -> bool {
    let order = suffix_array_byte_sais(input);
    let lcp = suffix_array_lcp(input, order);

    index.length = input.len;
    index.text = [];
    for value in input { index.text.push(value); }
    index.suffixes = copy(order);
    index.lcp = copy(lcp);
    return true;
}

fn suffix_array_init_doubling(index: SuffixArray&, input: u8[:]) -> bool {
    let order = suffix_array_prefix_doubling(input);
    let lcp = suffix_array_lcp(input, order);
    index.length = input.len;
    index.text = [];
    for value in input { index.text.push(value); }
    index.suffixes = copy(order);
    index.lcp = copy(lcp);
    return true;
}

fn suffix_array_len(index: SuffixArray&) -> i64 { return index.length; }

fn suffix_array_suffix_at(index: SuffixArray&, rank: i64, result: i64&) -> bool {
    if rank < 0 || rank >= index.length { return false; }
    result = index.suffixes[rank];
    return true;
}

fn suffix_array_lcp_at(index: SuffixArray&, rank: i64, result: i64&) -> bool {
    if rank < 0 || rank >= index.length { return false; }
    result = index.lcp[rank];
    return true;
}

fn suffix_array_compare_pattern(index: SuffixArray&, suffix: i64, pattern: u8[:]) -> i64 {
    var offset = 0;
    while offset < pattern.len && offset < index.length - suffix {
        if index.text[suffix + offset] < pattern[offset] { return -1; }
        if index.text[suffix + offset] > pattern[offset] { return 1; }
        offset += 1;
    }
    if offset == pattern.len { return 0; }
    return -1;
}

// Returns the half-open suffix-array rank interval whose suffixes begin with
// pattern. An empty pattern matches every indexed suffix.
fn suffix_array_search(index: SuffixArray&, pattern: u8[:], first: i64&, after: i64&) {
    var low = 0;
    var high = index.length;
    while low < high {
        let middle = low + (high - low) / 2;
        if suffix_array_compare_pattern(index, index.suffixes[middle], pattern) < 0 { low = middle + 1; }
        else { high = middle; }
    }
    first = low;
    high = index.length;
    while low < high {
        let middle = low + (high - low) / 2;
        if suffix_array_compare_pattern(index, index.suffixes[middle], pattern) <= 0 { low = middle + 1; }
        else { high = middle; }
    }
    after = low;
}

// Returns false when no repeated non-empty substring exists; otherwise fills
// its start offset and byte length.
fn suffix_array_longest_repeated_substring(index: SuffixArray&, start: i64&, length: i64&) -> bool {
    start = -1;
    length = 0;
    var rank = 1;
    while rank < index.length {
        if index.lcp[rank] > length {
            start = index.suffixes[rank];
            length = index.lcp[rank];
        }
        rank += 1;
    }
    return length > 0;
}

fn suffix_array_compare_suffixes(text: u8[:], left: i64, right: i64) -> i64 {
    var offset = 0;
    while offset < text.len - left && offset < text.len - right {
        if text[left + offset] < text[right + offset] { return -1; }
        if text[left + offset] > text[right + offset] { return 1; }
        offset += 1;
    }
    if text.len - left < text.len - right { return -1; }
    if text.len - left > text.len - right { return 1; }
    return 0;
}

fn main() {
    let banana: u8[>..] = [98, 97, 110, 97, 110, 97];
    var index = SuffixArray {};
    assert(suffix_array_init(index, banana));
    assert(suffix_array_len(index) == 6);
    let expected_suffixes: i64[>..] = [5, 3, 1, 0, 4, 2];
    let expected_lcp: i64[>..] = [0, 1, 3, 0, 0, 2];
    for rank in 6 {
        var suffix = -1;
        var lcp = -1;
        assert(suffix_array_suffix_at(index, rank, suffix));
        assert(suffix_array_lcp_at(index, rank, lcp));
        assert(suffix == expected_suffixes[rank] && lcp == expected_lcp[rank]);
    }
    let ana: u8[>..] = [97, 110, 97];
    var first = -1;
    var after = -1;
    suffix_array_search(index, ana, first, after);
    assert(first == 1 && after == 3);
    let empty_pattern: u8[>..] = [];
    suffix_array_search(index, empty_pattern, first, after);
    assert(first == 0 && after == 6);
    var repeated_start = -1;
    var repeated_length = 0;
    assert(suffix_array_longest_repeated_substring(index, repeated_start, repeated_length));
    assert(repeated_start == 1 && repeated_length == 3);

    var binary_text: u8[>..] = [];
    for position in 131 { binary_text.push(((position * 37 + position / 3) % 7) as! u8); }
    var binary_index = SuffixArray {};
    assert(suffix_array_init(binary_index, binary_text));
    let binary_doubling = suffix_array_prefix_doubling(binary_text);
    let binary_doubling_lcp = suffix_array_lcp(binary_text, binary_doubling);
    for rank in binary_text.len {
        var suffix = -1;
        assert(suffix_array_suffix_at(binary_index, rank, suffix));
        assert(suffix == binary_doubling[rank] && binary_index.lcp[rank] == binary_doubling_lcp[rank]);
        if rank > 0 {
            var previous = -1;
            assert(suffix_array_suffix_at(binary_index, rank - 1, previous));
            assert(suffix_array_compare_suffixes(binary_text, previous, suffix) <= 0);
            var expected = 0;
            while expected < binary_text.len - previous && expected < binary_text.len - suffix && binary_text[previous + expected] == binary_text[suffix + expected] { expected += 1; }
            var got = -1;
            assert(suffix_array_lcp_at(binary_index, rank, got) && got == expected);
        }
    }
    let binary_pattern: u8[>..] = [0, 1, 2];
    suffix_array_search(binary_index, binary_pattern, first, after);
    for rank in binary_text.len {
        var suffix = -1;
        assert(suffix_array_suffix_at(binary_index, rank, suffix));
        var matches = true;
        for offset in binary_pattern.len {
            if suffix + offset >= binary_text.len || binary_text[suffix + offset] != binary_pattern[offset] { matches = false; }
        }
        assert(matches == (rank >= first && rank < after));
    }

    var repetitive_text: u8[>..] = [];
    for _ in 4096 { repetitive_text.push(97); }
    var repetitive_index = SuffixArray {};
    assert(suffix_array_init(repetitive_index, repetitive_text));
    let repetitive_doubling = suffix_array_prefix_doubling(repetitive_text);
    for rank in repetitive_text.len {
        assert(repetitive_index.suffixes[rank] == repetitive_doubling[rank]);
        if rank > 0 { assert(repetitive_index.lcp[rank] == 4096 - repetitive_doubling[rank - 1]); }
    }

    var empty_index = SuffixArray {};
    let no_bytes: u8[>..] = [];
    assert(suffix_array_init(empty_index, no_bytes));
    assert(suffix_array_len(empty_index) == 0);
    assert(!suffix_array_suffix_at(empty_index, 0, repeated_start));
    assert(!suffix_array_longest_repeated_substring(empty_index, repeated_start, repeated_length));

    let high_bytes: u8[>..] = [255, 0, 128, 127, 255, 128];
    var high_index = SuffixArray {};
    assert(suffix_array_init(high_index, high_bytes));
    let high_doubling = suffix_array_prefix_doubling(high_bytes);
    for rank in high_bytes.len {
        var suffix = -1;
        assert(suffix_array_suffix_at(high_index, rank, suffix));
        assert(suffix == high_doubling[rank]);
        if rank > 0 {
            var previous = -1;
            assert(suffix_array_suffix_at(high_index, rank - 1, previous));
            assert(suffix_array_compare_suffixes(high_bytes, previous, suffix) <= 0);
        }
    }
    let high_pattern: u8[>..] = [255, 128];
    suffix_array_search(high_index, high_pattern, first, after);
    assert(after - first == 1);
    assert(suffix_array_suffix_at(high_index, first, repeated_start) && repeated_start == 4);
    print("Goose suffix array and LCP: ok");
}
