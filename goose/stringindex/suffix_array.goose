import std;

root struct SuffixArray {
    length: i64 = 0,
    text: u8[>..] = [],
    suffixes: i64[>..] = [],
    lcp: i64[>..] = [],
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

// Builds a byte suffix array by prefix doubling and adjacent LCP values with
// Kasai's scan.
fn suffix_array_init(index: SuffixArray&, input: u8[:]) -> bool {
    var order: i64[>..] = [];
    var ranks: i64[>..] = [];
    for position in input.len {
        order.push(position);
        ranks.push(input[position]);
    }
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
            if ranks[previous] != ranks[current] || suffix_array_second_rank(ranks, previous, input.len, offset) != suffix_array_second_rank(ranks, current, input.len, offset) {
                classes += 1;
            }
            next_ranks[current] = classes - 1;
        }
        ranks = copy(next_ranks);
        if offset > input.len / 2 { offset = input.len; }
        else { offset *= 2; }
    }

    var rank_by_suffix: i64[>..] = [];
    var lcp: i64[>..] = [];
    for _ in input.len { rank_by_suffix.push(0); lcp.push(0); }
    for rank in input.len { rank_by_suffix[order[rank]] = rank; }
    var matched = 0;
    for suffix in input.len {
        let rank = rank_by_suffix[suffix];
        if rank == 0 { matched = 0; continue; }
        let previous = order[rank - 1];
        while matched < input.len - suffix && matched < input.len - previous && input[suffix + matched] == input[previous + matched] {
            matched += 1;
        }
        lcp[rank] = matched;
        if matched > 0 { matched -= 1; }
    }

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
    for rank in binary_text.len {
        var suffix = -1;
        assert(suffix_array_suffix_at(binary_index, rank, suffix));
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

    var empty_index = SuffixArray {};
    let no_bytes: u8[>..] = [];
    assert(suffix_array_init(empty_index, no_bytes));
    assert(suffix_array_len(empty_index) == 0);
    assert(!suffix_array_suffix_at(empty_index, 0, repeated_start));
    assert(!suffix_array_longest_repeated_substring(empty_index, repeated_start, repeated_length));

    let high_bytes: u8[>..] = [255, 0, 128, 127, 255, 128];
    var high_index = SuffixArray {};
    assert(suffix_array_init(high_index, high_bytes));
    for rank in high_bytes.len {
        var suffix = -1;
        assert(suffix_array_suffix_at(high_index, rank, suffix));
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
