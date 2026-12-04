import std;

const SUFFIX_TREE_MAX_INT: i64 = 9223372036854775807;
const SUFFIX_TREE_TERMINATOR: i64 = 256;

struct SuffixTreeNode {
    start: i64,
    end: i64,
    link: i64,
    first_child: i64,
    leaf: bool,
    suffix_index: i64,
    leaf_count: i64,
    first_suffix: i64,
    depth: i64,
}
struct SuffixTreeEdge { symbol: i64, target: i64, next: i64 }

root struct SuffixTree {
    length: i64 = 0,
    text: u8[>..] = [],
    symbols: i64[>..] = [],
    nodes: SuffixTreeNode[>..] = [],
    edges: SuffixTreeEdge[>..] = [],
    leaf_end: i64 = 0,
    remainder: i64 = 0,
    active_node: i64 = 0,
    active_edge: i64 = 0,
    active_length: i64 = 0,
    longest_start: i64 = -1,
    longest_length: i64 = 0,
}

fn suffix_tree_find_edge(tree: SuffixTree&, node: i64, symbol: i64) -> i64 {
    var edge = tree.nodes[node].first_child;
    while edge >= 0 {
        if tree.edges[edge].symbol == symbol { return edge; }
        edge = tree.edges[edge].next;
    }
    return -1;
}

fn suffix_tree_set_child(tree: SuffixTree&, node: i64, symbol: i64, target: i64) {
    var edge = tree.nodes[node].first_child;
    while edge >= 0 {
        if tree.edges[edge].symbol == symbol {
            tree.edges[edge].target = target;
            return;
        }
        edge = tree.edges[edge].next;
    }
    tree.edges.push(SuffixTreeEdge { symbol: symbol, target: target, next: tree.nodes[node].first_child });
    tree.nodes[node].first_child = tree.edges.len - 1;
}

fn suffix_tree_add_node(tree: SuffixTree&, start: i64, end: i64, leaf: bool) -> i64 {
    let node = tree.nodes.len;
    tree.nodes.push(SuffixTreeNode {
        start: start,
        end: end,
        link: 0,
        first_child: -1,
        leaf: leaf,
        suffix_index: -1,
        leaf_count: 0,
        first_suffix: SUFFIX_TREE_MAX_INT,
        depth: 0,
    });
    return node;
}

fn suffix_tree_edge_end(tree: SuffixTree&, node: i64) -> i64 {
    if tree.nodes[node].leaf { return tree.leaf_end; }
    return tree.nodes[node].end;
}

fn suffix_tree_extend(tree: SuffixTree&, position: i64) {
    tree.leaf_end = position + 1;
    tree.remainder += 1;
    var last_new = -1;
    let symbol = tree.symbols[position];
    while tree.remainder > 0 {
        if tree.active_length == 0 { tree.active_edge = position; }
        let edge_symbol = tree.symbols[tree.active_edge];
        let child_edge = suffix_tree_find_edge(tree, tree.active_node, edge_symbol);
        if child_edge < 0 {
            let leaf = suffix_tree_add_node(tree, position, 0, true);
            suffix_tree_set_child(tree, tree.active_node, edge_symbol, leaf);
            if last_new >= 0 {
                tree.nodes[last_new].link = tree.active_node;
                last_new = -1;
            }
        } else {
            let next = tree.edges[child_edge].target;
            let edge_length = suffix_tree_edge_end(tree, next) - tree.nodes[next].start;
            if tree.active_length >= edge_length {
                tree.active_edge += edge_length;
                tree.active_length -= edge_length;
                tree.active_node = next;
                continue;
            }
            if tree.symbols[tree.nodes[next].start + tree.active_length] == symbol {
                if last_new >= 0 { tree.nodes[last_new].link = tree.active_node; }
                tree.active_length += 1;
                break;
            }

            let old_start = tree.nodes[next].start;
            let split = suffix_tree_add_node(tree, old_start, old_start + tree.active_length, false);
            suffix_tree_set_child(tree, tree.active_node, edge_symbol, split);
            let leaf = suffix_tree_add_node(tree, position, 0, true);
            suffix_tree_set_child(tree, split, symbol, leaf);
            tree.nodes[next].start += tree.active_length;
            suffix_tree_set_child(tree, split, tree.symbols[tree.nodes[next].start], next);
            if last_new >= 0 { tree.nodes[last_new].link = split; }
            last_new = split;
        }

        tree.remainder -= 1;
        if tree.active_node == 0 && tree.active_length > 0 {
            tree.active_length -= 1;
            tree.active_edge = position - tree.remainder + 1;
        } else if tree.active_node != 0 {
            tree.active_node = tree.nodes[tree.active_node].link;
        }
    }
}

fn suffix_tree_finalize(tree: SuffixTree&) {
    var order: i64[>..] = [];
    var stack_nodes: i64[>..] = [0];
    var stack_depths: i64[>..] = [0];
    var cursor = 0;
    while cursor < stack_nodes.len {
        let node = stack_nodes[cursor];
        let depth = stack_depths[cursor];
        cursor += 1;
        tree.nodes[node].depth = depth;
        order.push(node);
        if tree.nodes[node].leaf {
            tree.nodes[node].suffix_index = tree.symbols.len - depth;
            continue;
        }
        var edge = tree.nodes[node].first_child;
        while edge >= 0 {
            let child = tree.edges[edge].target;
            let child_depth = depth + suffix_tree_edge_end(tree, child) - tree.nodes[child].start;
            stack_nodes.push(child);
            stack_depths.push(child_depth);
            edge = tree.edges[edge].next;
        }
    }

    var index = order.len;
    while index > 0 {
        index -= 1;
        let node = order[index];
        if tree.nodes[node].leaf {
            if tree.nodes[node].suffix_index < tree.length {
                tree.nodes[node].leaf_count = 1;
                tree.nodes[node].first_suffix = tree.nodes[node].suffix_index;
            }
            continue;
        }
        var edge = tree.nodes[node].first_child;
        while edge >= 0 {
            let child = tree.edges[edge].target;
            tree.nodes[node].leaf_count += tree.nodes[child].leaf_count;
            if tree.nodes[child].first_suffix < tree.nodes[node].first_suffix {
                tree.nodes[node].first_suffix = tree.nodes[child].first_suffix;
            }
            edge = tree.edges[edge].next;
        }
        if node > 0 && tree.nodes[node].leaf_count >= 2 {
            let depth = tree.nodes[node].depth;
            if depth > tree.longest_length || (depth == tree.longest_length && tree.nodes[node].first_suffix < tree.longest_start) {
                tree.longest_start = tree.nodes[node].first_suffix;
                tree.longest_length = depth;
            }
        }
    }
}

// Builds an immutable byte suffix tree with Ukkonen's online construction.
// Returns false when the input length cannot be represented with a sentinel.
fn suffix_tree_init(tree: SuffixTree&, input: u8[:]) -> bool {
    if input.len >= SUFFIX_TREE_MAX_INT { return false; }
    tree.length = input.len;
    tree.text = [];
    tree.symbols = [];
    tree.nodes = [];
    tree.edges = [];
    tree.leaf_end = 0;
    tree.remainder = 0;
    tree.active_node = 0;
    tree.active_edge = 0;
    tree.active_length = 0;
    tree.longest_start = -1;
    tree.longest_length = 0;
    for symbol in input {
        tree.text.push(symbol);
        tree.symbols.push(symbol);
    }
    tree.symbols.push(SUFFIX_TREE_TERMINATOR);
    tree.nodes.push(SuffixTreeNode {
        start: -1,
        end: -1,
        link: 0,
        first_child: -1,
        leaf: false,
        suffix_index: -1,
        leaf_count: 0,
        first_suffix: SUFFIX_TREE_MAX_INT,
        depth: 0,
    });
    for position in tree.symbols.len { suffix_tree_extend(tree, position); }
    suffix_tree_finalize(tree);
    return true;
}

fn suffix_tree_len(tree: SuffixTree&) -> i64 { return tree.length; }

fn suffix_tree_match_node(tree: SuffixTree&, pattern: u8[:]) -> i64 {
    if tree.nodes.len == 0 { return -1; }
    if pattern.len == 0 { return 0; }
    var node = 0;
    var offset = 0;
    while offset < pattern.len {
        let edge = suffix_tree_find_edge(tree, node, pattern[offset]);
        if edge < 0 { return -1; }
        let child = tree.edges[edge].target;
        let end = suffix_tree_edge_end(tree, child);
        var position = tree.nodes[child].start;
        while position < end && offset < pattern.len {
            if tree.symbols[position] != pattern[offset] { return -1; }
            position += 1;
            offset += 1;
        }
        if offset == pattern.len { return child; }
        node = child;
    }
    return node;
}

fn suffix_tree_contains(tree: SuffixTree&, pattern: u8[:]) -> bool {
    return suffix_tree_match_node(tree, pattern) >= 0;
}

fn suffix_tree_count(tree: SuffixTree&, pattern: u8[:]) -> i64 {
    if tree.nodes.len == 0 { return 0; }
    if pattern.len == 0 { return tree.length + 1; }
    let node = suffix_tree_match_node(tree, pattern);
    if node < 0 { return 0; }
    return tree.nodes[node].leaf_count;
}

// Occurrence order is unspecified; the empty pattern matches every byte boundary.
fn suffix_tree_occurrences(tree: SuffixTree&, pattern: u8[:]) -> i64[>..] {
    var result: i64[>..] = [];
    if tree.nodes.len == 0 { return result; }
    if pattern.len == 0 {
        for position in tree.length + 1 { result.push(position); }
        return result;
    }
    let matched = suffix_tree_match_node(tree, pattern);
    if matched < 0 { return result; }
    var queue: i64[>..] = [matched];
    var cursor = 0;
    while cursor < queue.len {
        let node = queue[cursor];
        cursor += 1;
        if tree.nodes[node].leaf {
            if tree.nodes[node].suffix_index < tree.length { result.push(tree.nodes[node].suffix_index); }
            continue;
        }
        var edge = tree.nodes[node].first_child;
        while edge >= 0 {
            queue.push(tree.edges[edge].target);
            edge = tree.edges[edge].next;
        }
    }
    return result;
}

fn suffix_tree_longest_repeated_substring(tree: SuffixTree&, start: i64&, length: i64&) -> bool {
    start = tree.longest_start;
    length = tree.longest_length;
    return length > 0;
}

fn suffix_tree_equal_at(text: u8[:], left: i64, right: i64, length: i64) -> bool {
    for offset in length {
        if text[left + offset] != text[right + offset] { return false; }
    }
    return true;
}

fn suffix_tree_naive_count(text: u8[:], pattern: u8[:]) -> i64 {
    if pattern.len == 0 { return text.len + 1; }
    var count = 0;
    var start = 0;
    while start + pattern.len <= text.len {
        var matches = true;
        for offset in pattern.len {
            if text[start + offset] != pattern[offset] { matches = false; }
        }
        if matches { count += 1; }
        start += 1;
    }
    return count;
}

fn suffix_tree_naive_longest_repeated(text: u8[:], start: i64&, length: i64&) {
    start = -1;
    length = 0;
    for candidate_start in text.len {
        var candidate_length = 1;
        while candidate_start + candidate_length <= text.len {
            var other_start = candidate_start + 1;
            while other_start + candidate_length <= text.len && !suffix_tree_equal_at(text, candidate_start, other_start, candidate_length) {
                other_start += 1;
            }
            if other_start + candidate_length <= text.len && (candidate_length > length || (candidate_length == length && candidate_start < start)) {
                start = candidate_start;
                length = candidate_length;
            }
            candidate_length += 1;
        }
    }
}

fn suffix_tree_word(code: i64, length: i64) -> u8[>..] {
    var output: u8[>..] = [];
    var value = code;
    for _ in length {
        output.push((value % 3) as! u8);
        value /= 3;
    }
    return output;
}

fn main() {
    let banana: u8[>..] = [98, 97, 110, 97, 110, 97];
    var index = SuffixTree {};
    assert(suffix_tree_init(index, banana) && suffix_tree_len(index) == 6);
    let ana: u8[>..] = [97, 110, 97];
    let absent: u8[>..] = [98, 97, 110, 97, 110, 97, 115];
    let empty: u8[>..] = [];
    assert(suffix_tree_contains(index, empty) && suffix_tree_contains(index, ana));
    assert(!suffix_tree_contains(index, absent) && suffix_tree_count(index, ana) == 2);
    let ana_positions = suffix_tree_occurrences(index, ana);
    assert(ana_positions.len == 2);
    assert((ana_positions[0] == 1 && ana_positions[1] == 3) || (ana_positions[0] == 3 && ana_positions[1] == 1));
    var repeated_start = -1;
    var repeated_length = 0;
    assert(suffix_tree_longest_repeated_substring(index, repeated_start, repeated_length));
    assert(repeated_start == 1 && repeated_length == 3);

    var empty_index = SuffixTree {};
    assert(suffix_tree_init(empty_index, empty));
    assert(suffix_tree_len(empty_index) == 0 && suffix_tree_contains(empty_index, empty));
    assert(suffix_tree_count(empty_index, empty) == 1);
    assert(!suffix_tree_longest_repeated_substring(empty_index, repeated_start, repeated_length));
    assert(repeated_start == -1 && repeated_length == 0);

    let high_bytes: u8[>..] = [255, 0, 128, 255, 0, 128];
    var high = SuffixTree {};
    assert(suffix_tree_init(high, high_bytes));
    let high_pattern: u8[>..] = [255, 0];
    let high_positions = suffix_tree_occurrences(high, high_pattern);
    assert(high_positions.len == 2);
    assert((high_positions[0] == 0 && high_positions[1] == 3) || (high_positions[0] == 3 && high_positions[1] == 0));

    var text_length = 0;
    while text_length <= 6 {
        var text_count = 1;
        for _ in text_length { text_count *= 3; }
        var text_code = 0;
        while text_code < text_count {
            let text = suffix_tree_word(text_code, text_length);
            var tree = SuffixTree {};
            assert(suffix_tree_init(tree, text));
            suffix_tree_naive_longest_repeated(text, repeated_start, repeated_length);
            var got_start = -1;
            var got_length = 0;
            let has_repeat = suffix_tree_longest_repeated_substring(tree, got_start, got_length);
            assert(got_start == repeated_start && got_length == repeated_length && has_repeat == (repeated_length > 0));

            var pattern_length = 0;
            while pattern_length <= 4 {
                var pattern_count = 1;
                for _ in pattern_length { pattern_count *= 3; }
                var pattern_code = 0;
                while pattern_code < pattern_count {
                    let pattern = suffix_tree_word(pattern_code, pattern_length);
                    let expected = suffix_tree_naive_count(text, pattern);
                    let actual = suffix_tree_occurrences(tree, pattern);
                    assert(suffix_tree_count(tree, pattern) == expected && actual.len == expected);
                    assert(suffix_tree_contains(tree, pattern) == (expected > 0));
                    for occurrence_index in actual.len {
                        let occurrence = actual[occurrence_index];
                        assert(occurrence >= 0 && occurrence + pattern.len <= text.len);
                        for offset in pattern.len { assert(text[occurrence + offset] == pattern[offset]); }
                        for prior in occurrence_index { assert(actual[prior] != occurrence); }
                    }
                    pattern_code += 1;
                }
                pattern_length += 1;
            }
            text_code += 1;
        }
        text_length += 1;
    }
    print("Goose Ukkonen suffix tree: ok");
}
