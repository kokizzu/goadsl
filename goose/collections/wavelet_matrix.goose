import std;

const MAX_WAVELET_MATRIX_SIZE: i64 = 9223372036854775807;

root struct WaveletMatrix<T> {
    length: i64 = 0,
    alphabet_length: i64 = 0,
    levels: i64 = 0,
    words_per_level: i64 = 0,
    values: T[>..] = [],
    alphabet: T[>..] = [],
    bit_words: u64[>..] = [],
    rank_prefix: i64[>..] = [],
    zero_counts: i64[>..] = [],
}

fn wavelet_matrix_sort<T, Less: fn(T, T) -> bool>(input: T[:]) -> T[>..] {
    var sorted: T[>..] = [];
    for value in input { sorted.push(value); }
    var scratch: T[>..] = [];
    for _ in input.len { scratch.push(default<T>()); }
    var width = 1;
    while width < input.len {
        var start = 0;
        while start < input.len {
            var middle = start + width;
            if middle > input.len { middle = input.len; }
            var end = middle + width;
            if end > input.len { end = input.len; }
            var left = start;
            var right = middle;
            var output = start;
            while left < middle || right < end {
                if right < end && (left >= middle || Less(sorted[right], sorted[left])) {
                    scratch[output] = sorted[right];
                    right += 1;
                } else {
                    scratch[output] = sorted[left];
                    left += 1;
                }
                output += 1;
            }
            start = end;
        }
        let previous = sorted;
        sorted = copy(scratch);
        scratch = copy(previous);
        if width > input.len / 2 { width = input.len; }
        else { width *= 2; }
    }
    return sorted;
}

fn wavelet_matrix_lower_bound<T, Less: fn(T, T) -> bool>(values: T[:], value: T) -> i64 {
    var low = 0;
    var high = values.len;
    while low < high {
        let middle = low + (high - low) / 2;
        if Less(values[middle], value) { low = middle + 1; }
        else { high = middle; }
    }
    return low;
}

fn wavelet_matrix_popcount(value: u64) -> i64 {
    var remaining = value;
    var count = 0;
    while remaining != 0 {
        remaining &= remaining - 1;
        count += 1;
    }
    return count;
}

// Copies input and builds packed wavelet-matrix levels with per-word rank
// directories. Less must define a strict weak ordering.
fn wavelet_matrix_init<T, Less: fn(T, T) -> bool>(matrix: WaveletMatrix<T>&, input: T[:]) -> bool {
    var sorted = wavelet_matrix_sort(input, Less);
    var alphabet: T[>..] = [];
    for value in sorted {
        if alphabet.len == 0 || Less(alphabet[alphabet.len - 1], value) { alphabet.push(value); }
    }

    var levels = 0;
    var span = 1;
    while span < alphabet.len {
        if span > MAX_WAVELET_MATRIX_SIZE / 2 { return false; }
        span *= 2;
        levels += 1;
    }
    var words_per_level = input.len / 64;
    if input.len % 64 != 0 { words_per_level += 1; }
    let prefix_stride = words_per_level + 1;
    if levels > 0 && words_per_level > MAX_WAVELET_MATRIX_SIZE / levels { return false; }
    if levels > 0 && prefix_stride > MAX_WAVELET_MATRIX_SIZE / levels { return false; }
    let bit_word_count = words_per_level * levels;
    let prefix_count = prefix_stride * levels;

    var ranks: i64[>..] = [];
    for value in input { ranks.push(wavelet_matrix_lower_bound(alphabet, value, Less)); }
    var next: i64[>..] = [];
    for _ in input.len { next.push(0); }
    var bit_words: u64[>..] = [];
    for _ in bit_word_count { bit_words.push(0); }
    var rank_prefix: i64[>..] = [];
    for _ in prefix_count { rank_prefix.push(0); }
    var zero_counts: i64[>..] = [];
    for _ in levels { zero_counts.push(0); }

    var level = 0;
    while level < levels {
        let shift = levels - 1 - level;
        var ones = 0;
        for index in input.len {
            if (ranks[index] & ((1 as i64) << shift)) != 0 {
                bit_words[level * words_per_level + index / 64] |= (1 as! u64) << (index % 64);
                ones += 1;
            }
        }
        let zeros = input.len - ones;
        zero_counts[level] = zeros;
        var zero_index = 0;
        var one_index = zeros;
        for index in input.len {
            if (ranks[index] & ((1 as i64) << shift)) == 0 {
                next[zero_index] = ranks[index];
                zero_index += 1;
            } else {
                next[one_index] = ranks[index];
                one_index += 1;
            }
        }
        let prefix_base = level * prefix_stride;
        var word_index = 0;
        while word_index < words_per_level {
            rank_prefix[prefix_base + word_index + 1] = rank_prefix[prefix_base + word_index] + wavelet_matrix_popcount(bit_words[level * words_per_level + word_index]);
            word_index += 1;
        }
        let previous = ranks;
        ranks = copy(next);
        next = copy(previous);
        level += 1;
    }

    matrix.length = input.len;
    matrix.alphabet_length = alphabet.len;
    matrix.levels = levels;
    matrix.words_per_level = words_per_level;
    matrix.values = [];
    for value in input { matrix.values.push(value); }
    matrix.alphabet = copy(alphabet);
    matrix.bit_words = copy(bit_words);
    matrix.rank_prefix = copy(rank_prefix);
    matrix.zero_counts = copy(zero_counts);
    return true;
}

fn wavelet_matrix_len<T>(matrix: WaveletMatrix<T>&) -> i64 { return matrix.length; }

fn wavelet_matrix_access<T>(matrix: WaveletMatrix<T>&, index: i64, result: T&) -> bool {
    if index < 0 || index >= matrix.length { return false; }
    result = matrix.values[index];
    return true;
}

fn wavelet_matrix_rank1<T>(matrix: WaveletMatrix<T>&, level: i64, end: i64) -> i64 {
    let prefix_stride = matrix.words_per_level + 1;
    let word_index = end / 64;
    let bit_offset = end % 64;
    let prefix_base = level * prefix_stride;
    var result = matrix.rank_prefix[prefix_base + word_index];
    if bit_offset > 0 {
        let mask = ((1 as! u64) << bit_offset) - 1;
        result += wavelet_matrix_popcount(matrix.bit_words[level * matrix.words_per_level + word_index] & mask);
    }
    return result;
}

fn wavelet_matrix_kth_smallest<T>(matrix: WaveletMatrix<T>&, start: i64, end: i64, k: i64, result: T&) -> bool {
    if start < 0 || start > end || end > matrix.length || k < 0 || k >= end - start { return false; }
    var left = start;
    var right = end;
    var remaining = k;
    var rank: i64 = 0;
    var level = 0;
    while level < matrix.levels {
        let ones_left = wavelet_matrix_rank1(matrix, level, left);
        let ones_right = wavelet_matrix_rank1(matrix, level, right);
        let zeros_left = left - ones_left;
        let zeros_right = right - ones_right;
        let zero_count = zeros_right - zeros_left;
        if remaining < zero_count {
            left = zeros_left;
            right = zeros_right;
        } else {
            remaining -= zero_count;
            rank |= (1 as i64) << (matrix.levels - 1 - level);
            left = matrix.zero_counts[level] + ones_left;
            right = matrix.zero_counts[level] + ones_right;
        }
        level += 1;
    }
    if rank < 0 || rank >= matrix.alphabet_length { return false; }
    result = matrix.alphabet[rank];
    return true;
}

fn wavelet_matrix_count_less_rank<T>(matrix: WaveletMatrix<T>&, start: i64, end: i64, rank: i64) -> i64 {
    if rank <= 0 || start == end { return 0; }
    if rank >= matrix.alphabet_length { return end - start; }
    var left = start;
    var right = end;
    var count = 0;
    var level = 0;
    while level < matrix.levels {
        let ones_left = wavelet_matrix_rank1(matrix, level, left);
        let ones_right = wavelet_matrix_rank1(matrix, level, right);
        let zeros_left = left - ones_left;
        let zeros_right = right - ones_right;
        if (rank & ((1 as i64) << (matrix.levels - 1 - level))) != 0 {
            count += zeros_right - zeros_left;
            left = matrix.zero_counts[level] + ones_left;
            right = matrix.zero_counts[level] + ones_right;
        } else {
            left = zeros_left;
            right = zeros_right;
        }
        level += 1;
    }
    return count;
}

fn wavelet_matrix_count_less<T, Less: fn(T, T) -> bool>(matrix: WaveletMatrix<T>&, start: i64, end: i64, value: T) -> i64 {
    if start < 0 || start > end || end > matrix.length { return -1; }
    let rank = wavelet_matrix_lower_bound(matrix.alphabet, value, Less);
    return wavelet_matrix_count_less_rank(matrix, start, end, rank);
}

fn wavelet_matrix_range_count<T, Less: fn(T, T) -> bool>(matrix: WaveletMatrix<T>&, start: i64, end: i64, lower: T, upper: T) -> i64 {
    if start < 0 || start > end || end > matrix.length || Less(upper, lower) { return -1; }
    let low_rank = wavelet_matrix_lower_bound(matrix.alphabet, lower, Less);
    let upper_rank = wavelet_matrix_lower_bound(matrix.alphabet, upper, Less);
    return wavelet_matrix_count_less_rank(matrix, start, end, upper_rank) - wavelet_matrix_count_less_rank(matrix, start, end, low_rank);
}

fn wavelet_less_i64(a: i64, b: i64) -> bool { return a < b; }

struct WaveletRecord { key: i64, id: i64 }
fn wavelet_less_record(a: WaveletRecord, b: WaveletRecord) -> bool {
    return a.key < b.key || (a.key == b.key && a.id < b.id);
}

fn main() {
    let input: i64[>..] = [5, 1, 2, 1, 7, 5, 0, -3, 2];
    var matrix = WaveletMatrix<i64> {};
    assert(wavelet_matrix_init(matrix, input, wavelet_less_i64));
    assert(wavelet_matrix_len(matrix) == input.len);
    for index in input.len {
        var result = 999;
        assert(wavelet_matrix_access(matrix, index, result));
        assert(result == input[index]);
    }
    for start in input.len + 1 {
        for end in start..input.len + 1 {
            var expected: i64[>..] = [];
            for index in start..end { expected.push(input[index]); }
            for i in expected.len {
                var j = i;
                while j > 0 && expected[j] < expected[j - 1] {
                    let previous = expected[j - 1];
                    expected[j - 1] = expected[j];
                    expected[j] = previous;
                    j -= 1;
                }
            }
            for k in expected.len {
                var result = 999;
                assert(wavelet_matrix_kth_smallest(matrix, start, end, k, result));
                assert(result == expected[k]);
            }
            for value in -5..10 {
                var want_less = 0;
                var want_range = 0;
                for index in start..end {
                    if input[index] < value { want_less += 1; }
                    if input[index] >= value && input[index] < value + 3 { want_range += 1; }
                }
                assert(wavelet_matrix_count_less(matrix, start, end, value, wavelet_less_i64) == want_less);
                assert(wavelet_matrix_range_count(matrix, start, end, value, value + 3, wavelet_less_i64) == want_range);
            }
        }
    }
    assert(wavelet_matrix_count_less(matrix, 0, input.len, 99, wavelet_less_i64) == input.len);
    assert(wavelet_matrix_count_less(matrix, 0, input.len, -99, wavelet_less_i64) == 0);
    assert(wavelet_matrix_count_less(matrix, -1, 2, 1, wavelet_less_i64) == -1);
    assert(wavelet_matrix_range_count(matrix, 0, input.len, 4, 3, wavelet_less_i64) == -1);
    var invalid = 123;
    assert(!wavelet_matrix_kth_smallest(matrix, 0, input.len, input.len, invalid));
    assert(!wavelet_matrix_access(matrix, input.len, invalid));

    var boundary_values: i64[>..] = [];
    for index in 130 { boundary_values.push((index * 37) % 71 - 35); }
    var boundary_matrix = WaveletMatrix<i64> {};
    assert(wavelet_matrix_init(boundary_matrix, boundary_values, wavelet_less_i64));
    let boundaries: i64[>..] = [0, 1, 63, 64, 65, 127, 128, 129, 130];
    let thresholds: i64[>..] = [-40, -13, 0, 16, 40];
    for start in boundaries {
        for end in boundaries {
            if start > end { continue; }
            var expected: i64[>..] = [];
            for index in start..end { expected.push(boundary_values[index]); }
            for i in expected.len {
                var j = i;
                while j > 0 && expected[j] < expected[j - 1] {
                    let previous = expected[j - 1];
                    expected[j - 1] = expected[j];
                    expected[j] = previous;
                    j -= 1;
                }
            }
            for k in expected.len {
                var result = 999;
                assert(wavelet_matrix_kth_smallest(boundary_matrix, start, end, k, result));
                assert(result == expected[k]);
            }
            for value in thresholds {
                var want_less = 0;
                var want_range = 0;
                for index in start..end {
                    if boundary_values[index] < value { want_less += 1; }
                    if boundary_values[index] >= value && boundary_values[index] < value + 17 { want_range += 1; }
                }
                assert(wavelet_matrix_count_less(boundary_matrix, start, end, value, wavelet_less_i64) == want_less);
                assert(wavelet_matrix_range_count(boundary_matrix, start, end, value, value + 17, wavelet_less_i64) == want_range);
            }
        }
    }

    var singleton = WaveletMatrix<i64> {};
    let only: i64[>..] = [42];
    assert(wavelet_matrix_init(singleton, only, wavelet_less_i64));
    assert(wavelet_matrix_count_less(singleton, 0, 1, 43, wavelet_less_i64) == 1);
    assert(wavelet_matrix_kth_smallest(singleton, 0, 1, 0, invalid) && invalid == 42);
    var empty = WaveletMatrix<i64> {};
    let none: i64[>..] = [];
    assert(wavelet_matrix_init(empty, none, wavelet_less_i64));
    assert(wavelet_matrix_len(empty) == 0);
    assert(wavelet_matrix_count_less(empty, 0, 0, 42, wavelet_less_i64) == 0);
    assert(!wavelet_matrix_kth_smallest(empty, 0, 0, 0, invalid));

    let records: WaveletRecord[>..] = [
        WaveletRecord { key: 3, id: 1 },
        WaveletRecord { key: 1, id: 7 },
        WaveletRecord { key: 3, id: 0 },
    ];
    var record_matrix = WaveletMatrix<WaveletRecord> {};
    assert(wavelet_matrix_init(record_matrix, records, wavelet_less_record));
    var record = WaveletRecord { key: 0, id: 0 };
    assert(wavelet_matrix_kth_smallest(record_matrix, 0, records.len, 1, record));
    assert(record.key == 3 && record.id == 0);
    print("Goose generic wavelet matrix: ok");
}
