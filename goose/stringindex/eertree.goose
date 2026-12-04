import std;

struct EertreeEdge { symbol: u8, target: i64, next: i64 }
struct EertreePalindrome { start: i64, length: i64, occurrences: i64 }
root struct Eertree {
    text: u8[>..] = [],
    lengths: i64[>..] = [],
    suffix_links: i64[>..] = [],
    transition_heads: i64[>..] = [],
    first_starts: i64[>..] = [],
    ending_occurrences: i64[>..] = [],
    edges: EertreeEdge[>..] = [],
    last: i64 = 0,
    longest_start: i64 = 0,
    longest_length: i64 = 0,
}

fn eertree_init(tree: Eertree&) {
    tree.text = [];
    tree.lengths = [-1, 0];
    tree.suffix_links = [0, 0];
    tree.transition_heads = [-1, -1];
    tree.first_starts = [0, 0];
    tree.ending_occurrences = [0, 0];
    tree.edges = [];
    tree.last = 1;
    tree.longest_start = 0;
    tree.longest_length = 0;
}

fn eertree_find_edge(tree: Eertree&, node: i64, symbol: u8) -> i64 {
    var edge = tree.transition_heads[node];
    while edge >= 0 && tree.edges[edge].symbol != symbol { edge = tree.edges[edge].next; }
    return edge;
}

fn eertree_add_edge(tree: Eertree&, node: i64, symbol: u8, target: i64) {
    tree.edges.push(EertreeEdge { symbol: symbol, target: target, next: tree.transition_heads[node] });
    tree.transition_heads[node] = tree.edges.len - 1;
}

fn eertree_extendable(tree: Eertree&, node: i64, position: i64, symbol: u8) -> i64 {
    var candidate = node;
    var found = false;
    while !found {
        let left = position - 1 - tree.lengths[candidate];
        if left >= 0 && tree.text[left] == symbol { found = true; }
        else { candidate = tree.suffix_links[candidate]; }
    }
    return candidate;
}

// Append one byte. Return true only when it introduces a new distinct palindrome.
fn eertree_append(tree: Eertree&, symbol: u8) -> bool {
    if tree.lengths.len == 0 { eertree_init(tree); }
    tree.text.push(symbol);
    let position = tree.text.len - 1;
    let parent = eertree_extendable(tree, tree.last, position, symbol);
    let existing = eertree_find_edge(tree, parent, symbol);
    if existing >= 0 {
        tree.last = tree.edges[existing].target;
        tree.ending_occurrences[tree.last] += 1;
        return false;
    }

    let length = tree.lengths[parent] + 2;
    var suffix_link = 1;
    if length > 1 {
        let suffix = eertree_extendable(tree, tree.suffix_links[parent], position, symbol);
        let suffix_edge = eertree_find_edge(tree, suffix, symbol);
        assert(suffix_edge >= 0);
        suffix_link = tree.edges[suffix_edge].target;
    }
    tree.lengths.push(length);
    tree.suffix_links.push(suffix_link);
    tree.transition_heads.push(-1);
    tree.first_starts.push(position - length + 1);
    tree.ending_occurrences.push(1);
    let node = tree.lengths.len - 1;
    eertree_add_edge(tree, parent, symbol, node);
    tree.last = node;
    if length > tree.longest_length || (length == tree.longest_length && tree.first_starts[node] < tree.longest_start) {
        tree.longest_start = tree.first_starts[node];
        tree.longest_length = length;
    }
    return true;
}

fn eertree_distinct_count(tree: Eertree&) -> i64 {
    if tree.lengths.len < 2 { return 0; }
    return tree.lengths.len - 2;
}

// Return the longest palindromic suffix as a half-open byte range.
fn eertree_longest_suffix(tree: Eertree&, start: i64&, length: i64&) {
    if tree.lengths.len < 2 { start = 0; length = 0; return; }
    length = tree.lengths[tree.last];
    if length == 0 { start = tree.text.len; return; }
    start = tree.text.len - length;
}

fn eertree_longest(tree: Eertree&, start: i64&, length: i64&) {
    start = tree.longest_start;
    length = tree.longest_length;
}

// Return distinct palindromes by first-discovery node ID. Occurrence counts
// are computed in linear time by propagating terminal counts through suffix links.
fn eertree_palindromes(tree: Eertree&) -> EertreePalindrome[>..] {
    var result: EertreePalindrome[>..] = [];
    if tree.lengths.len < 2 { return result; }
    var occurrences: i64[>..] = [];
    for node in tree.lengths.len { occurrences.push(tree.ending_occurrences[node]); }
    var node = tree.lengths.len - 1;
    while node >= 2 {
        occurrences[tree.suffix_links[node]] += occurrences[node];
        node -= 1;
    }
    for node in tree.lengths.len {
        if node >= 2 {
            result.push(EertreePalindrome { start: tree.first_starts[node], length: tree.lengths[node], occurrences: occurrences[node] });
        }
    }
    return result;
}

fn eertree_is_palindrome(text: u8[:], start: i64, end: i64) -> bool {
    if start < 0 || end < start || end > text.len { return false; }
    var left = start;
    var right = end - 1;
    while left < right {
        if text[left] != text[right] { return false; }
        left += 1;
        right -= 1;
    }
    return true;
}

fn eertree_equal_range(text: u8[:], left_start: i64, left_length: i64, right_start: i64, right_length: i64) -> bool {
    if left_length != right_length { return false; }
    for offset in left_length {
        if text[left_start + offset] != text[right_start + offset] { return false; }
    }
    return true;
}

fn eertree_naive_distinct_count(text: u8[:]) -> i64 {
    var starts: i64[>..] = [];
    var lengths: i64[>..] = [];
    for start in text.len {
        var end = start + 1;
        while end <= text.len {
            if eertree_is_palindrome(text, start, end) {
                var found = false;
                for id in starts.len {
                    if eertree_equal_range(text, start, end - start, starts[id], lengths[id]) { found = true; }
                }
                if !found { starts.push(start); lengths.push(end - start); }
            }
            end += 1;
        }
    }
    return starts.len;
}

fn eertree_naive_occurrences(text: u8[:], start: i64, length: i64) -> i64 {
    var count = 0;
    var candidate = 0;
    while candidate + length <= text.len {
        if eertree_equal_range(text, start, length, candidate, length) { count += 1; }
        candidate += 1;
    }
    return count;
}

fn eertree_naive_extents(text: u8[:], suffix_start: i64&, suffix_length: i64&, longest_start: i64&, longest_length: i64&) {
    suffix_start = text.len;
    suffix_length = 0;
    longest_start = 0;
    longest_length = 0;
    for start in text.len {
        var end = start + 1;
        while end <= text.len {
            if eertree_is_palindrome(text, start, end) {
                let length = end - start;
                if end == text.len && length > suffix_length { suffix_start = start; suffix_length = length; }
                if length > longest_length || (length == longest_length && start < longest_start) {
                    longest_start = start;
                    longest_length = length;
                }
            }
            end += 1;
        }
    }
}

fn eertree_word(code: i64, length: i64) -> u8[>..] {
    var output: u8[>..] = [];
    var value = code;
    for _ in length {
        output.push((value % 3) as! u8);
        value /= 3;
    }
    return output;
}

fn main() {
    var example = Eertree {};
    let example_text: u8[>..] = [97, 98, 97, 98, 97];
    for byte in example_text { eertree_append(example, byte); }
    assert(eertree_distinct_count(example) == 5);
    var suffix_start = -1;
    var suffix_length = -1;
    eertree_longest_suffix(example, suffix_start, suffix_length);
    assert(suffix_start == 0 && suffix_length == 5);
    let example_palindromes = eertree_palindromes(example);
    assert(example_palindromes.len == 5);
    assert(example_palindromes[0].length == 1 && example_palindromes[0].occurrences == 3);
    assert(example_palindromes[1].length == 1 && example_palindromes[1].occurrences == 2);
    assert(example_palindromes[2].length == 3 && example_palindromes[2].occurrences == 2);

    var text_length = 0;
    while text_length <= 7 {
        var text_count = 1;
        for _ in text_length { text_count *= 3; }
        var text_code = 0;
        while text_code < text_count {
            let text = eertree_word(text_code, text_length);
            var tree = Eertree {};
            var prefix: u8[>..] = [];
            var previous_count = 0;
            for position in text.len {
                prefix.push(text[position]);
                let added = eertree_append(tree, text[position]);
                let expected_count = eertree_naive_distinct_count(prefix);
                assert(eertree_distinct_count(tree) == expected_count);
                assert(added == (expected_count > previous_count));
                previous_count = expected_count;

                let palindromes = eertree_palindromes(tree);
                assert(palindromes.len == expected_count);
                for id in palindromes.len {
                    assert(palindromes[id].occurrences == eertree_naive_occurrences(prefix, palindromes[id].start, palindromes[id].length));
                    for prior in id {
                        assert(!eertree_equal_range(prefix, palindromes[id].start, palindromes[id].length, palindromes[prior].start, palindromes[prior].length));
                    }
                }

                var want_suffix_start = -1;
                var want_suffix_length = -1;
                var want_longest_start = -1;
                var want_longest_length = -1;
                eertree_naive_extents(prefix, want_suffix_start, want_suffix_length, want_longest_start, want_longest_length);
                eertree_longest_suffix(tree, suffix_start, suffix_length);
                assert(suffix_start == want_suffix_start && suffix_length == want_suffix_length);
                var longest_start = -1;
                var longest_length = -1;
                eertree_longest(tree, longest_start, longest_length);
                assert(longest_start == want_longest_start && longest_length == want_longest_length);
            }
            text_code += 1;
        }
        text_length += 1;
    }
}
