import std;
import os;
import .aho_corasick;
import .kmp;

const MULTI_SEARCH_TEXT_N: i64 = 262144;
const MULTI_SEARCH_PATTERN_COUNT: i64 = 32;
const MULTI_SEARCH_PATTERN_LENGTH: i64 = 7;
const MULTI_SEARCH_SAMPLE_NS: i64 = 1000000000;

root struct MultiSearchReference {
    by_pattern: i64[>..] = [],
    by_text: i64[>..] = [],
    counts: i64[>..] = [],
}

fn multi_search_pattern(id: i64) -> u8[>..] {
    var pattern: u8[>..] = [65, 66, 67, 68];
    pattern.push((65 + (id / 16 % 4)) as! u8);
    pattern.push((65 + (id / 4 % 4)) as! u8);
    pattern.push((65 + (id % 4)) as! u8);
    return pattern;
}

fn multi_search_text() -> u8[>..] {
    var text: u8[>..] = [];
    var state: u64 = 20261206;
    for _ in MULTI_SEARCH_TEXT_N {
        state += 0x9e3779b97f4a7c15;
        var value = state;
        value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
        value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
        text.push((65 + ((value & 3) as! i64)) as! u8);
    }
    return text;
}

fn multi_search_id_at(text: u8[:], id: i64, start: i64) -> bool {
    if text[start] != 65 || text[start + 1] != 66 || text[start + 2] != 67 || text[start + 3] != 68 { return false; }
    if text[start + 4] != (65 + (id / 16 % 4)) as! u8 { return false; }
    if text[start + 5] != (65 + (id / 4 % 4)) as! u8 { return false; }
    if text[start + 6] != (65 + (id % 4)) as! u8 { return false; }
    return true;
}

fn multi_search_reference(text: u8[:], reference: MultiSearchReference&) {
    for id in MULTI_SEARCH_PATTERN_COUNT {
        var count = 0;
        for start in MULTI_SEARCH_TEXT_N - MULTI_SEARCH_PATTERN_LENGTH + 1 {
            if multi_search_id_at(text, id, start) {
                reference.by_pattern.push(id * (MULTI_SEARCH_TEXT_N + 1) + start);
                count += 1;
            }
        }
        reference.counts.push(count);
    }
    for start in MULTI_SEARCH_TEXT_N - MULTI_SEARCH_PATTERN_LENGTH + 1 {
        for id in MULTI_SEARCH_PATTERN_COUNT {
            if multi_search_id_at(text, id, start) {
                reference.by_text.push(id * (MULTI_SEARCH_TEXT_N + 1) + start);
            }
        }
    }
}

fn multi_search_verify(automaton: AhoCorasick<i64>&, text: u8[:], reference: MultiSearchReference&) -> i64 {
    let actual_aho = aho_find_all(automaton, text);
    assert(actual_aho.len == reference.by_text.len);
    for index in actual_aho.len {
        let actual = actual_aho[index];
        assert(actual.end - actual.start == MULTI_SEARCH_PATTERN_LENGTH);
        let encoded = actual.pattern_id * (MULTI_SEARCH_TEXT_N + 1) + actual.start;
        assert(encoded == reference.by_text[index]);
    }

    var cursor = 0;
    for id in MULTI_SEARCH_PATTERN_COUNT {
        let pattern = multi_search_pattern(id);
        var matcher = KMP {};
        kmp_init(matcher, pattern);
        let actual = kmp_find_all(matcher, text);
        assert(actual.len == reference.counts[id]);
        for index in actual.len {
            let encoded = id * (MULTI_SEARCH_TEXT_N + 1) + actual[index];
            assert(encoded == reference.by_pattern[cursor]);
            cursor += 1;
        }
    }
    assert(cursor == reference.by_pattern.len);
    return reference.by_text.len;
}

fn multi_search_checksum(reference: MultiSearchReference&) -> i64 {
    var checksum: i64 = 0;
    for index in reference.by_pattern.len { checksum += reference.by_pattern[index]; }
    return checksum;
}

fn multi_search_query_aho(text: u8[:]) -> i64 {
    var automaton = AhoCorasick<i64> {};
    for id in MULTI_SEARCH_PATTERN_COUNT {
        let pattern = multi_search_pattern(id);
        assert(aho_add_pattern(automaton, pattern, id));
    }
    assert(aho_build(automaton));
    return aho_find_all(automaton, text).len;
}

fn multi_search_query_repeated_kmp(text: u8[:]) -> i64 {
    var matches = 0;
    for id in MULTI_SEARCH_PATTERN_COUNT {
        let pattern = multi_search_pattern(id);
        var matcher = KMP {};
        kmp_init(matcher, pattern);
        matches += kmp_find_all(matcher, text).len;
    }
    return matches;
}

fn multi_search_measure_aho(text: u8[:], expected_count: i64) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < MULTI_SEARCH_SAMPLE_NS {
            let start = clock_ns();
            let matches = multi_search_query_aho(text);
            elapsed += clock_ns() - start;
            assert(matches == expected_count);
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn multi_search_measure_repeated_kmp(text: u8[:], expected_count: i64) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var operations: i64 = 0;
        while elapsed < MULTI_SEARCH_SAMPLE_NS {
            let start = clock_ns();
            let matches = multi_search_query_repeated_kmp(text);
            elapsed += clock_ns() - start;
            assert(matches == expected_count);
            operations += 1;
        }
        samples[sample] = elapsed / operations;
    }
    return samples;
}

fn multi_search_median(values: i64[3]) -> i64 {
    return values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2]));
}

fn multi_search_emit(method: u8[:], match_count: i64, checksum: i64, values: i64[3]) {
    var output: u8[>..] = [];
    for character in method { output.push(character); }
    output.push('\t');
    format(output, match_count); output.push('\t');
    format(output, checksum); output.push('\t');
    format(output, multi_search_median(values)); output.push('\t');
    format(output, min(values[0], min(values[1], values[2]))); output.push('\t');
    format(output, max(values[0], max(values[1], values[2]))); output.push('\n');
    write_stdout(output);
}

fn main() {
    var text = multi_search_text();
    var automaton = AhoCorasick<i64> {};
    for id in MULTI_SEARCH_PATTERN_COUNT {
        let pattern = multi_search_pattern(id);
        assert(aho_add_pattern(automaton, pattern, id));
        let start = id * (MULTI_SEARCH_TEXT_N / MULTI_SEARCH_PATTERN_COUNT) + 100;
        for offset in MULTI_SEARCH_PATTERN_LENGTH { text[start + offset] = pattern[offset]; }
    }
    assert(aho_build(automaton));
    var reference = MultiSearchReference {};
    multi_search_reference(text, reference);
    let match_count = multi_search_verify(automaton, text, reference);
    assert(match_count == 538);
    let checksum = multi_search_checksum(reference);
    assert(checksum == 2138320314);

    print("algorithm\tmatches\tmatch_checksum\tmedian_ns_op\tmin_ns_op\tmax_ns_op");
    multi_search_emit("Aho-Corasick build+search", match_count, checksum, multi_search_measure_aho(text, match_count));
    multi_search_emit("Repeated KMP build+search", match_count, checksum, multi_search_measure_repeated_kmp(text, match_count));
}
