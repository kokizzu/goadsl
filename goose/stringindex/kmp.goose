import std;

root struct KMP {
    pattern: u8[>..] = [],
    prefix: i64[>..] = [],
}

// Preprocess a byte pattern in linear time and space.
fn kmp_init(matcher: KMP&, pattern: u8[:]) {
    matcher.pattern = [];
    matcher.prefix = [];
    for byte in pattern {
        matcher.pattern.push(byte);
        matcher.prefix.push(0);
    }
    var position = 1;
    var matched = 0;
    while position < pattern.len {
        while matched > 0 && pattern[position] != pattern[matched] { matched = matcher.prefix[matched - 1]; }
        if pattern[position] == pattern[matched] { matched += 1; }
        matcher.prefix[position] = matched;
        position += 1;
    }
}

// Return all byte offsets, including overlapping matches. An empty pattern
// matches every byte boundary.
fn kmp_find_all(matcher: KMP&, text: u8[:]) -> i64[>..] {
    var matches: i64[>..] = [];
    let pattern_length = matcher.pattern.len;
    if pattern_length == 0 {
        for position in text.len + 1 { matches.push(position); }
        return matches;
    }

    var matched = 0;
    for position in text.len {
        while matched > 0 && text[position] != matcher.pattern[matched] { matched = matcher.prefix[matched - 1]; }
        if text[position] == matcher.pattern[matched] { matched += 1; }
        if matched == pattern_length {
            matches.push(position - pattern_length + 1);
            matched = matcher.prefix[matched - 1];
        }
    }
    return matches;
}

fn kmp_word(code: i64, length: i64) -> u8[>..] {
    var output: u8[>..] = [];
    var value = code;
    for _ in length {
        output.push((value % 3) as! u8);
        value /= 3;
    }
    return output;
}

fn kmp_naive(text: u8[:], pattern: u8[:]) -> i64[>..] {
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

fn kmp_same(left: i64[:], right: i64[:]) -> bool {
    if left.len != right.len { return false; }
    for position in left.len {
        if left[position] != right[position] { return false; }
    }
    return true;
}

fn main() {
    let text: u8[>..] = [65, 66, 65, 66, 68, 65, 66, 65, 67, 68, 65, 66, 65, 66, 67, 65, 66, 65, 66];
    let pattern: u8[>..] = [65, 66, 65, 66, 67, 65, 66, 65, 66];
    var matcher = KMP {};
    kmp_init(matcher, pattern);
    let found = kmp_find_all(matcher, text);
    assert(found.len == 1 && found[0] == 10);

    let overlap_text: u8[>..] = [65, 66, 65, 66, 65, 66, 65];
    let overlap_pattern: u8[>..] = [65, 66, 65];
    kmp_init(matcher, overlap_pattern);
    let overlaps = kmp_find_all(matcher, overlap_text);
    assert(overlaps.len == 3 && overlaps[0] == 0 && overlaps[1] == 2 && overlaps[2] == 4);

    let binary_text: u8[>..] = [0, 255, 0, 255];
    let binary_pattern: u8[>..] = [255, 0];
    kmp_init(matcher, binary_pattern);
    let binary_matches = kmp_find_all(matcher, binary_text);
    assert(binary_matches.len == 1 && binary_matches[0] == 1);

    let empty_pattern: u8[>..] = [];
    kmp_init(matcher, empty_pattern);
    let empty_matches = kmp_find_all(matcher, overlap_text);
    assert(empty_matches.len == 8 && empty_matches[0] == 0 && empty_matches[7] == 7);

    var text_length = 0;
    while text_length <= 6 {
        var text_count = 1;
        for _ in text_length { text_count *= 3; }
        var text_code = 0;
        while text_code < text_count {
            let small_text = kmp_word(text_code, text_length);
            var pattern_length = 0;
            while pattern_length <= 4 {
                var pattern_count = 1;
                for _ in pattern_length { pattern_count *= 3; }
                var pattern_code = 0;
                while pattern_code < pattern_count {
                    let small_pattern = kmp_word(pattern_code, pattern_length);
                    kmp_init(matcher, small_pattern);
                    let got = kmp_find_all(matcher, small_text);
                    let want = kmp_naive(small_text, small_pattern);
                    assert(kmp_same(got, want));
                    pattern_code += 1;
                }
                pattern_length += 1;
            }
            text_code += 1;
        }
        text_length += 1;
    }
}
