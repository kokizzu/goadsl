import std;

const FM_INDEX_ALPHABET_SIZE: i64 = 257;
const FM_INDEX_WAVELET_LEVELS: i64 = 9;

root struct FMIndex {
    text_length: i64 = 0,
    length: i64 = 0,
    words_per_level: i64 = 0,
    bwt: u16[>..] = [],
    cumulative: i64[257] = [0; 257],
    sampled_bits: u64[>..] = [],
    sampled_prefix: i64[>..] = [],
    sampled_offsets: i64[>..] = [],
    bit_words: u64[>..] = [],
    rank_prefix: i64[>..] = [],
    zero_counts: i64[9] = [0; 9],
}

fn fm_suffix_key(suffix: i64, ranks: i64[:], length: i64, offset: i64, second: bool) -> i64 {
    if second {
        if offset >= length - suffix { return 0; }
        return ranks[suffix + offset] + 1;
    }
    return ranks[suffix] + 1;
}

fn fm_suffix_counting_sort(order: i64[:], ranks: i64[:], classes: i64, length: i64, offset: i64, second: bool) -> i64[>..] {
    var counts: i64[>..] = [];
    for _ in classes + 1 { counts.push(0); }
    for suffix in order {
        counts[fm_suffix_key(suffix, ranks, length, offset, second)] += 1;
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
        let key = fm_suffix_key(suffix, ranks, length, offset, second);
        sorted[counts[key]] = suffix;
        counts[key] += 1;
    }
    return sorted;
}

fn fm_suffix_array(input: u8[:]) -> i64[>..] {
    var order: i64[>..] = [];
    var ranks: i64[>..] = [];
    for position in input.len {
        order.push(position);
        ranks.push(input[position]);
    }
    let initial_order = fm_suffix_counting_sort(order, ranks, 256, input.len, 0, false);
    order = copy(initial_order);
    var classes = 0;
    for position in input.len {
        if position == 0 || input[order[position]] != input[order[position - 1]] { classes += 1; }
        ranks[order[position]] = classes - 1;
    }
    var offset = 1;
    while classes < input.len {
        let second_sorted = fm_suffix_counting_sort(order, ranks, classes, input.len, offset, true);
        let pair_sorted = fm_suffix_counting_sort(second_sorted, ranks, classes, input.len, offset, false);
        order = copy(pair_sorted);
        var next_ranks: i64[>..] = [];
        for _ in input.len { next_ranks.push(0); }
        classes = 1;
        next_ranks[order[0]] = 0;
        for position in input.len - 1 {
            let previous = order[position];
            let current = order[position + 1];
            var previous_second: i64 = -1;
            var current_second: i64 = -1;
            if offset < input.len - previous { previous_second = ranks[previous + offset]; }
            if offset < input.len - current { current_second = ranks[current + offset]; }
            if ranks[previous] != ranks[current] || previous_second != current_second { classes += 1; }
            next_ranks[current] = classes - 1;
        }
        ranks = copy(next_ranks);
        if offset > input.len / 2 { offset = input.len; }
        else { offset *= 2; }
    }
    return order;
}

fn fm_index_popcount(value_start: u64) -> i64 {
    var value = value_start;
    var count = 0;
    while value != 0 { value &= value - 1; count += 1; }
    return count;
}

// Builds a byte-oriented BWT index. Each text byte is encoded above a unique
// zero sentinel, and the suffix array is sampled every sample_rate positions.
fn fm_index_init(index: FMIndex&, input: u8[:], sample_rate: i64) -> bool {
    if sample_rate <= 0 { return false; }
    var encoded: u8[>..] = [];
    for value in input { encoded.push(1); encoded.push(value); }
    encoded.push(0);
    let ordered = fm_suffix_array(encoded);
    let length = input.len + 1;
    var symbols: u16[>..] = [];
    var samples: i64[>..] = [];
    let sample_word_count = (length + 63) / 64;
    var sampled_bits: u64[>..] = [];
    for _ in length { symbols.push(0); }
    for _ in sample_word_count { sampled_bits.push(0); }
    var row = 0;
    for encoded_offset in ordered {
        if encoded_offset % 2 != 0 { continue; }
        let text_offset = encoded_offset / 2;
        if text_offset > input.len { continue; }
        if text_offset > 0 { symbols[row] = (input[text_offset - 1] as! i64 + 1) as! u16; }
        if text_offset % sample_rate == 0 {
            sampled_bits[row / 64] |= (1 as! u64) << (row % 64);
            samples.push(text_offset);
        }
        row += 1;
    }
    if row != length { return false; }

    var frequencies: i64[257] = [0; 257];
    for symbol in symbols { frequencies[symbol as! i64] += 1; }
    var cumulative: i64[257] = [0; 257];
    var total = 0;
    for symbol in FM_INDEX_ALPHABET_SIZE {
        cumulative[symbol] = total;
        total += frequencies[symbol];
    }
    var sampled_prefix: i64[>..] = [];
    for _ in (sample_word_count + 1) { sampled_prefix.push(0); }
    for word in sample_word_count {
        sampled_prefix[word + 1] = sampled_prefix[word] + fm_index_popcount(sampled_bits[word]);
    }

    let words_per_level = (length + 63) / 64;
    let prefix_stride = words_per_level + 1;
    var bit_words: u64[>..] = [];
    var rank_prefix: i64[>..] = [];
    for _ in (words_per_level * FM_INDEX_WAVELET_LEVELS) { bit_words.push(0); }
    for _ in (prefix_stride * FM_INDEX_WAVELET_LEVELS) { rank_prefix.push(0); }
    var zero_counts: i64[9] = [0; 9];
    var ranks: i64[>..] = [];
    for symbol in symbols { ranks.push(symbol); }
    var next: i64[>..] = [];
    for _ in length { next.push(0); }

    for level in FM_INDEX_WAVELET_LEVELS {
        let shift = FM_INDEX_WAVELET_LEVELS - 1 - level;
        var ones = 0;
        for position in length {
            if (ranks[position] & ((1 as i64) << shift)) != 0 {
                bit_words[level * words_per_level + position / 64] |= (1 as! u64) << (position % 64);
                ones += 1;
            }
        }
        let zeros = length - ones;
        zero_counts[level] = zeros;
        var zero_position = 0;
        var one_position = zeros;
        for position in length {
            if (ranks[position] & ((1 as i64) << shift)) == 0 {
                next[zero_position] = ranks[position];
                zero_position += 1;
            } else {
                next[one_position] = ranks[position];
                one_position += 1;
            }
        }
        let prefix_base = level * prefix_stride;
        for word in words_per_level {
            rank_prefix[prefix_base + word + 1] = rank_prefix[prefix_base + word] + fm_index_popcount(bit_words[level * words_per_level + word]);
        }
        let previous = ranks;
        ranks = copy(next);
        next = copy(previous);
    }

    index.text_length = input.len;
    index.length = length;
    index.words_per_level = words_per_level;
    index.bwt = copy(symbols);
    index.cumulative = cumulative;
    index.sampled_bits = copy(sampled_bits);
    index.sampled_prefix = copy(sampled_prefix);
    index.sampled_offsets = copy(samples);
    index.bit_words = copy(bit_words);
    index.rank_prefix = copy(rank_prefix);
    index.zero_counts = zero_counts;
    return true;
}

fn fm_index_rank1(index: FMIndex&, level: i64, end: i64) -> i64 {
    let prefix_stride = index.words_per_level + 1;
    let word = end / 64;
    let bit = end % 64;
    let prefix_base = level * prefix_stride;
    var result = index.rank_prefix[prefix_base + word];
    if bit > 0 {
        let mask = ((1 as! u64) << bit) - 1;
        result += fm_index_popcount(index.bit_words[level * index.words_per_level + word] & mask);
    }
    return result;
}

fn fm_index_occurrences(index: FMIndex&, symbol: i64, end: i64) -> i64 {
    var left = 0;
    var right = end;
    for level in FM_INDEX_WAVELET_LEVELS {
        let ones_left = fm_index_rank1(index, level, left);
        let ones_right = fm_index_rank1(index, level, right);
        let zeros_left = left - ones_left;
        let zeros_right = right - ones_right;
        let shift = FM_INDEX_WAVELET_LEVELS - 1 - level;
        if (symbol & ((1 as i64) << shift)) == 0 {
            left = zeros_left;
            right = zeros_right;
        } else {
            left = index.zero_counts[level] + ones_left;
            right = index.zero_counts[level] + ones_right;
        }
    }
    return right - left;
}

fn fm_index_interval(index: FMIndex&, pattern: u8[:], first: i64&, after: i64&) -> bool {
    if index.length <= 0 { return false; }
    var left = 0;
    var right = index.length;
    var position = pattern.len;
    while position > 0 {
        position -= 1;
        let symbol = (pattern[position] as! i64) + 1;
        left = index.cumulative[symbol] + fm_index_occurrences(index, symbol, left);
        right = index.cumulative[symbol] + fm_index_occurrences(index, symbol, right);
        if left >= right { right = left; break; }
    }
    first = left;
    after = right;
    return true;
}

fn fm_index_count(index: FMIndex&, pattern: u8[:]) -> i64 {
    var first = 0;
    var after = 0;
    if !fm_index_interval(index, pattern, first, after) { return 0; }
    return after - first;
}

fn fm_index_locate_row(index: FMIndex&, row_start: i64) -> i64 {
    var row = row_start;
    var steps = 0;
    while (index.sampled_bits[row / 64] & ((1 as! u64) << (row % 64))) == 0 {
        let symbol = index.bwt[row] as! i64;
        row = index.cumulative[symbol] + fm_index_occurrences(index, symbol, row);
        steps += 1;
        if steps > index.length { return -1; }
    }
    let bit = row % 64;
    var before_mask: u64 = 0;
    if bit > 0 { before_mask = ((1 as! u64) << bit) - 1; }
    let sample_index = index.sampled_prefix[row / 64] + fm_index_popcount(index.sampled_bits[row / 64] & before_mask);
    return (index.sampled_offsets[sample_index] + steps) % index.length;
}

// Fills locations in suffix-array order. An empty pattern includes the final
// text boundary; the return value is false only for an uninitialized index.
fn fm_index_locate(index: FMIndex&, pattern: u8[:], locations: i64[>..]&) -> bool {
    locations = [];
    var first = 0;
    var after = 0;
    if !fm_index_interval(index, pattern, first, after) { return false; }
    for start_row in first..after {
        let position = fm_index_locate_row(index, start_row);
        if position < 0 { return false; }
        if pattern.len == 0 || position < index.text_length { locations.push(position); }
    }
    return true;
}

fn fm_index_test_random(state: u64&) -> u64 {
    state += 0x9e3779b97f4a7c15;
    var value = state;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn fm_index_matches(text: u8[:], pattern: u8[:], start: i64) -> bool {
    if pattern.len == 0 { return start <= text.len; }
    if start + pattern.len > text.len { return false; }
    for offset in pattern.len {
        if text[start + offset] != pattern[offset] { return false; }
    }
    return true;
}

fn fm_index_check_against_brute(index: FMIndex&, text: u8[:], pattern: u8[:]) {
    var expected = 0;
    var seen: bool[>..] = [];
    for _ in (text.len + 1) { seen.push(false); }
    for start in (text.len + 1) {
        if fm_index_matches(text, pattern, start) { expected += 1; }
    }
    assert(fm_index_count(index, pattern) == expected);
    var locations: i64[>..] = [];
    assert(fm_index_locate(index, pattern, locations));
    assert(locations.len == expected);
    for position in locations {
        assert(position >= 0 && position <= text.len && !seen[position]);
        seen[position] = true;
    }
    for start in (text.len + 1) { assert(seen[start] == fm_index_matches(text, pattern, start)); }
}

fn main() {
    let banana: u8[>..] = [98, 97, 110, 97, 110, 97];
    let ana: u8[>..] = [97, 110, 97];
    let full: u8[>..] = [98, 97, 110, 97, 110, 97];
    let absent: u8[>..] = [120, 120];
    let empty: u8[>..] = [];
    for rate in [1, 2, 3, 5, 64] {
        var index = FMIndex {};
        assert(fm_index_init(index, banana, rate));
        assert(index.text_length == banana.len);
        assert(index.sampled_offsets.len == banana.len / rate + 1);
        assert(fm_index_count(index, ana) == 2);
        assert(fm_index_count(index, full) == 1);
        assert(fm_index_count(index, absent) == 0);
        assert(fm_index_count(index, empty) == banana.len + 1);
        fm_index_check_against_brute(index, banana, ana);
        fm_index_check_against_brute(index, banana, empty);
    }
    var invalid = FMIndex {};
    assert(!fm_index_init(invalid, banana, 0));
    assert(!fm_index_init(invalid, banana, -1));

    let special: u8[>..] = [0, 255, 0, 128, 255, 1, 0];
    var special_index = FMIndex {};
    assert(fm_index_init(special_index, special, 3));
    let special_pattern: u8[>..] = [0, 255];
    fm_index_check_against_brute(special_index, special, special_pattern);
    fm_index_check_against_brute(special_index, special, empty);

    var repeated: u8[>..] = [];
    for _ in 129 { repeated.push(0); }
    var repeated_index = FMIndex {};
    assert(fm_index_init(repeated_index, repeated, 17));
    let zero: u8[1] = [0];
    let two_zeros: u8[2] = [0, 0];
    assert(fm_index_count(repeated_index, zero) == repeated.len);
    assert(fm_index_count(repeated_index, two_zeros) == repeated.len - 1);
    fm_index_check_against_brute(repeated_index, repeated, zero);
    fm_index_check_against_brute(repeated_index, repeated, two_zeros);

    var all_bytes: u8[>..] = [];
    for value in 256 { all_bytes.push(value as! u8); }
    var all_bytes_index = FMIndex {};
    assert(fm_index_init(all_bytes_index, all_bytes, 7));
    for value in 256 {
        let pattern: u8[1] = [value as! u8];
        assert(fm_index_count(all_bytes_index, pattern) == 1);
    }

    var state: u64 = 20261204;
    for trial in 250 {
        let text_length = (fm_index_test_random(state) % 81) as! i64;
        var text: u8[>..] = [];
        for _ in text_length { text.push(fm_index_test_random(state) as! u8); }
        var index = FMIndex {};
        let rate = ((fm_index_test_random(state) % 20) + 1) as! i64;
        assert(fm_index_init(index, text, rate));
        for _ in 24 {
            let pattern_length = (fm_index_test_random(state) % 9) as! i64;
            var pattern: u8[>..] = [];
            for _ in pattern_length { pattern.push(fm_index_test_random(state) as! u8); }
            fm_index_check_against_brute(index, text, pattern);
        }
    }
    print("Goose FM-index count, sampled locate, and binary-text checks: ok");
}
