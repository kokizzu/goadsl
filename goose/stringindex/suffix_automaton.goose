import std;

const SUFFIX_AUTOMATON_MAX_INT: i64 = 9223372036854775807;
const SUFFIX_AUTOMATON_MAX_U64: u64 = 18446744073709551615;

struct SuffixAutomatonState { length: i64, link: i64, first_position: i64, first_transition: i64 }
struct SuffixAutomatonTransition { symbol: u8, target: i64, next: i64 }
struct SubstringSpan { start: i64, length: i64 }

root struct SuffixAutomaton {
    length: i64 = 0,
    text: u8[>..] = [],
    states: SuffixAutomatonState[>..] = [],
    transitions: SuffixAutomatonTransition[>..] = [],
}

fn suffix_automaton_transition(index: SuffixAutomaton&, state: i64, symbol: u8) -> i64 {
    var edge = index.states[state].first_transition;
    while edge >= 0 {
        if index.transitions[edge].symbol == symbol { return index.transitions[edge].target; }
        edge = index.transitions[edge].next;
    }
    return -1;
}

fn suffix_automaton_set_transition(index: SuffixAutomaton&, state: i64, symbol: u8, target: i64) {
    var edge = index.states[state].first_transition;
    while edge >= 0 {
        if index.transitions[edge].symbol == symbol {
            index.transitions[edge].target = target;
            return;
        }
        edge = index.transitions[edge].next;
    }
    index.transitions.push(SuffixAutomatonTransition {
        symbol: symbol,
        target: target,
        next: index.states[state].first_transition,
    });
    index.states[state].first_transition = index.transitions.len - 1;
}

fn suffix_automaton_extend(index: SuffixAutomaton&, last: i64, symbol: u8, position: i64) -> i64 {
    let current = index.states.len;
    index.states.push(SuffixAutomatonState {
        length: index.states[last].length + 1,
        link: 0,
        first_position: position,
        first_transition: -1,
    });
    var p = last;
    while p >= 0 && suffix_automaton_transition(index, p, symbol) < 0 {
        suffix_automaton_set_transition(index, p, symbol, current);
        p = index.states[p].link;
    }
    if p < 0 {
        index.states[current].link = 0;
        return current;
    }
    let q = suffix_automaton_transition(index, p, symbol);
    if index.states[p].length + 1 == index.states[q].length {
        index.states[current].link = q;
        return current;
    }

    let clone = index.states.len;
    let clone_length = index.states[p].length + 1;
    let q_link = index.states[q].link;
    let q_first_position = index.states[q].first_position;
    var edge = index.states[q].first_transition;
    index.states.push(SuffixAutomatonState {
        length: clone_length,
        link: q_link,
        first_position: q_first_position,
        first_transition: -1,
    });
    while edge >= 0 {
        let transition = index.transitions[edge];
        edge = transition.next;
        suffix_automaton_set_transition(index, clone, transition.symbol, transition.target);
    }
    while p >= 0 && suffix_automaton_transition(index, p, symbol) == q {
        suffix_automaton_set_transition(index, p, symbol, clone);
        p = index.states[p].link;
    }
    index.states[q].link = clone;
    index.states[current].link = clone;
    return current;
}

// Builds the byte suffix automaton. Returns false if the state-count bound
// would overflow i64; the previous index is retained in that case.
fn suffix_automaton_init(index: SuffixAutomaton&, input: u8[:]) -> bool {
    if input.len > SUFFIX_AUTOMATON_MAX_INT / 2 { return false; }
    index.length = input.len;
    index.text = [];
    index.states = [];
    index.transitions = [];
    for symbol in input { index.text.push(symbol); }
    index.states.push(SuffixAutomatonState { length: 0, link: -1, first_position: -1, first_transition: -1 });
    var last = 0;
    for position in input.len { last = suffix_automaton_extend(index, last, input[position], position); }
    return true;
}

fn suffix_automaton_len(index: SuffixAutomaton&) -> i64 { return index.length; }

fn suffix_automaton_contains(index: SuffixAutomaton&, pattern: u8[:]) -> bool {
    var state = 0;
    for symbol in pattern {
        state = suffix_automaton_transition(index, state, symbol);
        if state < 0 { return false; }
    }
    return true;
}

fn suffix_automaton_distinct_substrings(index: SuffixAutomaton&, result: u64&) -> bool {
    var total: u64 = 0;
    for state in index.states.len - 1 {
        let contribution = (index.states[state + 1].length - index.states[index.states[state + 1].link].length) as! u64;
        if contribution > SUFFIX_AUTOMATON_MAX_U64 - total { return false; }
        total += contribution;
    }
    result = total;
    return true;
}

// Returns false when there is no non-empty common substring; otherwise fills
// the length and byte offsets in the indexed text and query.
fn suffix_automaton_longest_common_substring(
    index: SuffixAutomaton&, query: u8[:], length: i64&, text_start: i64&, query_start: i64&,
) -> bool {
    length = 0;
    text_start = -1;
    query_start = -1;
    var state = 0;
    var matched = 0;
    for position in query.len {
        let symbol = query[position];
        var next = suffix_automaton_transition(index, state, symbol);
        while state != 0 && next < 0 {
            state = index.states[state].link;
            matched = index.states[state].length;
            next = suffix_automaton_transition(index, state, symbol);
        }
        if next < 0 {
            state = 0;
            matched = 0;
            continue;
        }
        state = next;
        matched += 1;
        if matched > length {
            length = matched;
            text_start = index.states[state].first_position - matched + 1;
            query_start = position - matched + 1;
        }
    }
    return length > 0;
}

fn suffix_automaton_same_span(text: u8[:], first: SubstringSpan, second_start: i64) -> bool {
    for offset in first.length {
        if text[first.start + offset] != text[second_start + offset] { return false; }
    }
    return true;
}

fn suffix_automaton_brute_distinct(text: u8[:]) -> i64 {
    var spans: SubstringSpan[>..] = [];
    for start in text.len {
        var end = start + 1;
        while end <= text.len {
            let span = SubstringSpan { start: start, length: end - start };
            var seen = false;
            for old in spans {
                if old.length == span.length && suffix_automaton_same_span(text, old, span.start) {
                    seen = true;
                    break;
                }
            }
            if !seen { spans.push(span); }
            end += 1;
        }
    }
    return spans.len;
}

fn suffix_automaton_brute_lcs(first: u8[:], second: u8[:], length: i64&, first_start: i64&, second_start: i64&) {
    length = 0;
    first_start = -1;
    second_start = -1;
    for i in first.len {
        for j in second.len {
            var matched = 0;
            while i + matched < first.len && j + matched < second.len && first[i + matched] == second[j + matched] { matched += 1; }
            if matched > length {
                length = matched;
                first_start = i;
                second_start = j;
            }
        }
    }
}

fn main() {
    let banana: u8[>..] = [98, 97, 110, 97, 110, 97];
    var index = SuffixAutomaton {};
    assert(suffix_automaton_init(index, banana) && suffix_automaton_len(index) == 6);
    let ana: u8[>..] = [97, 110, 97];
    let absent: u8[>..] = [98, 97, 110, 97, 110, 97, 115];
    let empty: u8[>..] = [];
    assert(suffix_automaton_contains(index, empty));
    assert(suffix_automaton_contains(index, ana));
    assert(!suffix_automaton_contains(index, absent));
    var distinct: u64 = 0;
    assert(suffix_automaton_distinct_substrings(index, distinct) && distinct == 15);
    let query: u8[>..] = [99, 97, 98, 97, 110, 97, 120];
    var length = 0;
    var text_start = -1;
    var query_start = -1;
    assert(suffix_automaton_longest_common_substring(index, query, length, text_start, query_start));
    assert(length == 4 && text_start >= 0 && query_start >= 0);
    for offset in length { assert(banana[text_start + offset] == query[query_start + offset]); }
    let no_match: u8[>..] = [120, 121, 122];
    assert(!suffix_automaton_longest_common_substring(index, no_match, length, text_start, query_start));
    assert(length == 0 && text_start == -1 && query_start == -1);

    for trial in 24 {
        var text: u8[>..] = [];
        let text_length = (trial * 13 + 7) % 23;
        for position in text_length { text.push(((trial * 5 + position * 7 + position / 3) % 6) as! u8); }
        var automaton = SuffixAutomaton {};
        assert(suffix_automaton_init(automaton, text));
        assert(suffix_automaton_len(automaton) == text.len);
        var got_distinct: u64 = 0;
        assert(suffix_automaton_distinct_substrings(automaton, got_distinct));
        assert(got_distinct == suffix_automaton_brute_distinct(text) as! u64);
        for start in text.len {
            for end in start + 1..text.len + 1 {
                let pattern = text[start..end];
                assert(suffix_automaton_contains(automaton, pattern));
            }
        }
        let absent_pattern: u8[>..] = [255, 254];
        assert(!suffix_automaton_contains(automaton, absent_pattern));

        var other: u8[>..] = [];
        let other_length = (trial * 11 + 9) % 21;
        for position in other_length { other.push(((trial * 3 + position * 11 + position / 2 + 1) % 6) as! u8); }
        var expected_length = 0;
        var expected_text_start = -1;
        var expected_query_start = -1;
        suffix_automaton_brute_lcs(text, other, expected_length, expected_text_start, expected_query_start);
        let found = suffix_automaton_longest_common_substring(automaton, other, length, text_start, query_start);
        assert(length == expected_length && found == (length > 0));
        if length > 0 {
            for offset in length { assert(text[text_start + offset] == other[query_start + offset]); }
        } else { assert(text_start == -1 && query_start == -1); }
    }

    let high_bytes: u8[>..] = [255, 0, 128, 127, 255, 128];
    var high = SuffixAutomaton {};
    assert(suffix_automaton_init(high, high_bytes));
    let high_pattern: u8[>..] = [255, 0, 128];
    assert(suffix_automaton_contains(high, high_pattern));
    print("Goose suffix automaton: ok");
}
