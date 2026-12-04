import std;

const ELIAS_FANO_MAX_I64: i64 = 9223372036854775807;
const ELIAS_FANO_MAX_U64: u64 = 18446744073709551615;
const ELIAS_FANO_SELECT_SAMPLE_RATE: i64 = 256;

root struct EliasFano {
    length: i64 = 0,
    lower_bits: i64 = 0,
    lower_words: u64[>..] = [],
    upper_words: u64[>..] = [],
    select_index: u64[>..] = [],
    next_nonzero_words: i64[>..] = [],
}

fn elias_fano_popcount(value: u64) -> i64 {
    var word = value;
    var count = 0;
    while word != 0 { word &= word - 1; count += 1; }
    return count;
}

// Rebuilds index from a nondecreasing uint64 sequence. Equal values are valid.
fn elias_fano_init(index: EliasFano&, values: u64[:]) -> bool {
    index.length = 0;
    index.lower_bits = 0;
    index.lower_words = [];
    index.upper_words = [];
    index.select_index = [];
    index.next_nonzero_words = [];
    if values.len == 0 { return true; }

    var maximum = values[0];
    for position in values.len {
        if position > 0 && values[position] < values[position - 1] { return false; }
        maximum = values[position];
    }

    let count = values.len as! u64;
    var ratio = maximum / count;
    if maximum % count == count - 1 {
        if ratio == ELIAS_FANO_MAX_U64 { index.lower_bits = 64; }
        else { ratio += 1; }
    }
    if index.lower_bits != 64 && ratio > 0 {
        var remaining_ratio = ratio;
        while remaining_ratio > 1 { remaining_ratio >>= 1; index.lower_bits += 1; }
    }

    if index.lower_bits > 0 && values.len > ELIAS_FANO_MAX_I64 / index.lower_bits { return false; }
    let lower_bit_count = values.len * index.lower_bits;
    var lower_word_count = lower_bit_count / 64;
    if lower_bit_count % 64 != 0 { lower_word_count += 1; }

    var maximum_high: u64 = 0;
    if index.lower_bits < 64 { maximum_high = maximum >> (index.lower_bits as! u64); }
    if maximum_high > (ELIAS_FANO_MAX_I64 as! u64) - count { return false; }
    let upper_bit_count = maximum_high + count;
    var upper_word_count = (upper_bit_count / 64) as! i64;
    if upper_bit_count % 64 != 0 { upper_word_count += 1; }

    var sample_count = values.len / ELIAS_FANO_SELECT_SAMPLE_RATE;
    if values.len % ELIAS_FANO_SELECT_SAMPLE_RATE != 0 { sample_count += 1; }
    for _ in lower_word_count { index.lower_words.push(0); }
    for _ in upper_word_count { index.upper_words.push(0); }
    for _ in sample_count { index.select_index.push(0); }
    for _ in (upper_word_count + 1) { index.next_nonzero_words.push(0); }

    for position in values.len {
        let value = values[position];
        if index.lower_bits == 64 {
            index.lower_words[position] = value;
        } else if index.lower_bits > 0 {
            let mask = ((1 as! u64) << (index.lower_bits as! u64)) - 1;
            let lower = value & mask;
            let bit_position = position * index.lower_bits;
            let word_index = bit_position / 64;
            let shift = (bit_position % 64) as! u64;
            index.lower_words[word_index] |= lower << shift;
            if shift + (index.lower_bits as! u64) > 64 {
                index.lower_words[word_index + 1] |= lower >> (64 - shift);
            }
        }

        var upper_value: u64 = 0;
        if index.lower_bits < 64 { upper_value = value >> (index.lower_bits as! u64); }
        let upper_position = upper_value + (position as! u64);
        let word_index = (upper_position / 64) as! i64;
        let shift = upper_position % 64;
        index.upper_words[word_index] |= (1 as! u64) << shift;
        if position % ELIAS_FANO_SELECT_SAMPLE_RATE == 0 {
            index.select_index[position / ELIAS_FANO_SELECT_SAMPLE_RATE] = upper_position;
        }
    }
    var next_word = upper_word_count;
    var word_index = upper_word_count;
    while word_index > 0 {
        word_index -= 1;
        if index.upper_words[word_index] != 0 { next_word = word_index; }
        index.next_nonzero_words[word_index] = next_word;
    }
    index.next_nonzero_words[upper_word_count] = upper_word_count;
    index.length = values.len;
    return true;
}

fn elias_fano_len(index: EliasFano&) -> i64 { return index.length; }

// Returns the element at position and false if the position is out of range.
fn elias_fano_access(index: EliasFano&, position: i64, result: u64&) -> bool {
    if position < 0 || position >= index.length { return false; }
    let sample_number = position / ELIAS_FANO_SELECT_SAMPLE_RATE;
    var remaining = position - sample_number * ELIAS_FANO_SELECT_SAMPLE_RATE;
    let encoded_position = index.select_index[sample_number];
    var word_index = (encoded_position / 64) as! i64;
    let bit_offset = encoded_position % 64;
    var word = index.upper_words[word_index] & (ELIAS_FANO_MAX_U64 << bit_offset);
    while word_index < index.upper_words.len {
        let count = elias_fano_popcount(word);
        if remaining < count {
            while remaining > 0 { word &= word - 1; remaining -= 1; }
            var bit_offset_in_word = 0;
            while (word & 1) == 0 { word >>= 1; bit_offset_in_word += 1; }
            let upper_position = word_index * 64 + bit_offset_in_word;
            let upper = (upper_position as! u64) - (position as! u64);
            var lower: u64 = 0;
            if index.lower_bits == 64 {
                lower = index.lower_words[position];
                result = lower;
            } else {
                if index.lower_bits > 0 {
                    let bit_position = position * index.lower_bits;
                    let lower_word_index = bit_position / 64;
                    let shift = (bit_position % 64) as! u64;
                    lower = index.lower_words[lower_word_index] >> shift;
                    if shift + (index.lower_bits as! u64) > 64 {
                        lower |= index.lower_words[lower_word_index + 1] << (64 - shift);
                    }
                    lower &= ((1 as! u64) << (index.lower_bits as! u64)) - 1;
                }
                result = (upper << (index.lower_bits as! u64)) | lower;
            }
            return true;
        }
        remaining -= count;
        let next_word = index.next_nonzero_words[word_index + 1];
        if next_word >= index.upper_words.len { return false; }
        word_index = next_word;
        word = index.upper_words[word_index];
    }
    return false;
}

// Returns the first index with value >= target, or length if none exists.
fn elias_fano_lower_bound(index: EliasFano&, target: u64) -> i64 {
    var low = 0;
    var high = index.length;
    while low < high {
        let middle = low + (high - low) / 2;
        var value: u64 = 0;
        if !elias_fano_access(index, middle, value) { return index.length; }
        if value < target { low = middle + 1; }
        else { high = middle; }
    }
    return low;
}

// Returns the last index/value <= target, or false if no predecessor exists.
fn elias_fano_predecessor(index: EliasFano&, target: u64, position_out: i64&, value_out: u64&) -> bool {
    var low = 0;
    var high = index.length;
    while low < high {
        let middle = low + (high - low) / 2;
        var value: u64 = 0;
        if !elias_fano_access(index, middle, value) { return false; }
        if value <= target { low = middle + 1; }
        else { high = middle; }
    }
    if low == 0 { return false; }
    position_out = low - 1;
    return elias_fano_access(index, position_out, value_out);
}

// Packed values and both select directories; excludes the struct header.
fn elias_fano_encoded_bytes(index: EliasFano&) -> i64 {
    return (index.lower_words.len + index.upper_words.len + index.select_index.len + index.next_nonzero_words.len) * 8;
}

fn elias_fano_verify(values: u64[:]) {
    var index = EliasFano {};
    assert(elias_fano_init(index, values));
    assert(elias_fano_len(index) == values.len);
    for position in values.len {
        var actual: u64 = 0;
        assert(elias_fano_access(index, position, actual));
        assert(actual == values[position]);
    }
    var ignored: u64 = 0;
    assert(!elias_fano_access(index, -1, ignored));
    assert(!elias_fano_access(index, values.len, ignored));

    var queries: u64[>..] = [];
    for query in [0, 1, 127, 128, 16383] { queries.push(query as! u64); }
    queries.push(ELIAS_FANO_MAX_U64);
    for query in queries {
        var expected_lower = 0;
        while expected_lower < values.len && values[expected_lower] < query { expected_lower += 1; }
        assert(elias_fano_lower_bound(index, query) == expected_lower);
        var expected_position = -1;
        for position in values.len {
            if values[position] <= query { expected_position = position; }
            else { break; }
        }
        var actual_position = -1;
        var actual_value: u64 = 0;
        let found = elias_fano_predecessor(index, query, actual_position, actual_value);
        assert(found == (expected_position >= 0));
        if found {
            assert(actual_position == expected_position);
            assert(actual_value == values[expected_position]);
        }
    }
    for query in values {
        var expected_lower = 0;
        while expected_lower < values.len && values[expected_lower] < query { expected_lower += 1; }
        assert(elias_fano_lower_bound(index, query) == expected_lower);
        var expected_position = -1;
        for position in values.len {
            if values[position] <= query { expected_position = position; }
            else { break; }
        }
        var actual_position = -1;
        var actual_value: u64 = 0;
        assert(elias_fano_predecessor(index, query, actual_position, actual_value));
        assert(actual_position == expected_position && actual_value == values[expected_position]);
    }
}

fn main() {
    var empty: u64[>..] = [];
    elias_fano_verify(empty);
    for length in [1, 2, 7, 63, 64, 65, 127, 128, 255, 256, 257, 511, 512, 513, 1025] {
        var values: u64[>..] = [];
        for position in length { values.push((position / 3) as! u64); }
        elias_fano_verify(values);
    }

    var crossing: u64[>..] = [];
    for position in 128 { crossing.push((position * 128) as! u64); }
    crossing[127] = 16383;
    elias_fano_verify(crossing);

    var spike: u64[>..] = [];
    for _ in 1024 { spike.push(0); }
    spike.push(ELIAS_FANO_MAX_U64);
    elias_fano_verify(spike);

    var maximum_values: u64[>..] = [];
    maximum_values.push(ELIAS_FANO_MAX_U64 - 10);
    maximum_values.push(ELIAS_FANO_MAX_U64 - 10);
    maximum_values.push(ELIAS_FANO_MAX_U64 - 1);
    maximum_values.push(ELIAS_FANO_MAX_U64);
    elias_fano_verify(maximum_values);

    var one_maximum: u64[>..] = [];
    one_maximum.push(ELIAS_FANO_MAX_U64);
    elias_fano_verify(one_maximum);

    var descending: u64[>..] = [];
    descending.push(1);
    descending.push(3);
    descending.push(2);
    var invalid = EliasFano {};
    assert(!elias_fano_init(invalid, descending));

    var dense: u64[>..] = [];
    for position in 10000 { dense.push(position as! u64); }
    var dense_index = EliasFano {};
    assert(elias_fano_init(dense_index, dense));
    assert(elias_fano_encoded_bytes(dense_index) < dense.len * 8);
    print("Goose Elias-Fano monotone sequence index: ok");
}
