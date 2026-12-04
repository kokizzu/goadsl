import std;

root struct BoyerMoore {
    pattern: u8[>..] = [],
    last: i64[>..] = [],
    good_suffix: i64[>..] = [],
}

fn boyer_moore_good_suffix(pattern: u8[:]) -> i64[>..] {
    let length = pattern.len;
    var shift: i64[>..] = [];
    var border: i64[>..] = [];
    for _ in length + 1 {
        shift.push(0);
        border.push(0);
    }

    var i = length;
    var j = length + 1;
    border[i] = j;
    while i > 0 {
        while j <= length && pattern[i - 1] != pattern[j - 1] {
            if shift[j] == 0 { shift[j] = j - i; }
            j = border[j];
        }
        i -= 1;
        j -= 1;
        border[i] = j;
    }

    j = border[0];
    for i in length + 1 {
        if shift[i] == 0 { shift[i] = j; }
        if i == j { j = border[j]; }
    }
    return shift;
}

// Preprocess a byte pattern once, then reuse the matcher across texts.
fn boyer_moore_init(matcher: BoyerMoore&, pattern: u8[:]) {
    matcher.pattern = [];
    for byte in pattern { matcher.pattern.push(byte); }
    matcher.last = [];
    for _ in 256 { matcher.last.push(-1); }
    for position in pattern.len {
        matcher.last[pattern[position] as! i64] = position;
    }
    matcher.good_suffix = boyer_moore_good_suffix(pattern);
}

// Return all byte offsets, including overlapping matches. An empty pattern
// matches every byte boundary.
fn boyer_moore_find_all(matcher: BoyerMoore&, text: u8[:]) -> i64[>..] {
    var matches: i64[>..] = [];
    let pattern_length = matcher.pattern.len;
    if pattern_length == 0 {
        for position in text.len + 1 { matches.push(position); }
        return matches;
    }
    if pattern_length > text.len { return matches; }

    var start = 0;
    while start <= text.len - pattern_length {
        var position = pattern_length - 1;
        while position >= 0 && matcher.pattern[position] == text[start + position] { position -= 1; }
        if position < 0 {
            matches.push(start);
            start += matcher.good_suffix[0];
        } else {
            var bad_character_shift = position - matcher.last[text[start + position] as! i64];
            if bad_character_shift < 1 { bad_character_shift = 1; }
            var shift = matcher.good_suffix[position + 1];
            if bad_character_shift > shift { shift = bad_character_shift; }
            if shift < 1 { shift = 1; }
            start += shift;
        }
    }
    return matches;
}

fn boyer_moore_word(code: i64, length: i64) -> u8[>..] {
    var output: u8[>..] = [];
    var value = code;
    for _ in length {
        output.push((value % 3) as! u8);
        value /= 3;
    }
    return output;
}

fn boyer_moore_naive(text: u8[:], pattern: u8[:]) -> i64[>..] {
    var matches: i64[>..] = [];
    if pattern.len == 0 {
        for position in text.len + 1 { matches.push(position); }
        return matches;
    }
    if pattern.len > text.len { return matches; }
    var start = 0;
    while start <= text.len - pattern.len {
        var equal = true;
        var offset = 0;
        while offset < pattern.len && equal {
            if text[start + offset] != pattern[offset] { equal = false; }
            offset += 1;
        }
        if equal { matches.push(start); }
        start += 1;
    }
    return matches;
}

fn boyer_moore_same(left: i64[:], right: i64[:]) -> bool {
    if left.len != right.len { return false; }
    for position in left.len {
        if left[position] != right[position] { return false; }
    }
    return true;
}

fn main() {
    let text: u8[>..] = [72, 69, 82, 69, 32, 73, 83, 32, 65, 32, 83, 73, 77, 80, 76, 69, 32, 69, 88, 65, 77, 80, 76, 69];
    let pattern: u8[>..] = [69, 88, 65, 77, 80, 76, 69];
    var matcher = BoyerMoore {};
    boyer_moore_init(matcher, pattern);
    let found = boyer_moore_find_all(matcher, text);
    assert(found.len == 1 && found[0] == 17);

    let overlap_text: u8[>..] = [65, 66, 65, 66, 65, 66, 65];
    let overlap_pattern: u8[>..] = [65, 66, 65];
    boyer_moore_init(matcher, overlap_pattern);
    let overlaps = boyer_moore_find_all(matcher, overlap_text);
    assert(overlaps.len == 3 && overlaps[0] == 0 && overlaps[1] == 2 && overlaps[2] == 4);

    let binary_text: u8[>..] = [0, 255, 0, 255];
    let binary_pattern: u8[>..] = [255, 0];
    boyer_moore_init(matcher, binary_pattern);
    let binary_matches = boyer_moore_find_all(matcher, binary_text);
    assert(binary_matches.len == 1 && binary_matches[0] == 1);

    let empty_pattern: u8[>..] = [];
    boyer_moore_init(matcher, empty_pattern);
    let empty_matches = boyer_moore_find_all(matcher, overlap_text);
    assert(empty_matches.len == 8 && empty_matches[0] == 0 && empty_matches[7] == 7);

    var text_length = 0;
    while text_length <= 6 {
        var text_count = 1;
        for _ in text_length { text_count *= 3; }
        var text_code = 0;
        while text_code < text_count {
            let small_text = boyer_moore_word(text_code, text_length);
            var pattern_length = 0;
            while pattern_length <= 4 {
                var pattern_count = 1;
                for _ in pattern_length { pattern_count *= 3; }
                var pattern_code = 0;
                while pattern_code < pattern_count {
                    let small_pattern = boyer_moore_word(pattern_code, pattern_length);
                    boyer_moore_init(matcher, small_pattern);
                    let got = boyer_moore_find_all(matcher, small_text);
                    let want = boyer_moore_naive(small_text, small_pattern);
                    assert(boyer_moore_same(got, want));
                    pattern_code += 1;
                }
                pattern_length += 1;
            }
            text_code += 1;
        }
        text_length += 1;
    }
}
