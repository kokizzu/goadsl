import std;

struct AhoMatch<T> { pattern_id: i64, start: i64, end: i64, value: T }
struct AhoNode { first_edge: i64, fail: i64, output_link: i64, first_output: i64, last_output: i64 }
struct AhoEdge { byte: u8, child: i64, next: i64 }
struct AhoOutput { pattern_id: i64, next: i64 }
root struct AhoCorasick<T> {
    pattern_bytes: u8[>..] = [],
    pattern_starts: i64[>..] = [],
    pattern_lengths: i64[>..] = [],
    values: T[>..] = [],
    nodes: AhoNode[>..] = [],
    edges: AhoEdge[>..] = [],
    outputs: AhoOutput[>..] = [],
    built: bool = false,
}

fn aho_new_node<T>(automaton: AhoCorasick<T>&) -> i64 {
    automaton.nodes.push(AhoNode { first_edge: -1, fail: 0, output_link: -1, first_output: -1, last_output: -1 });
    return automaton.nodes.len - 1;
}

fn aho_find_edge<T>(automaton: AhoCorasick<T>&, node: i64, byte: u8) -> i64 {
    var edge = automaton.nodes[node].first_edge;
    while edge >= 0 && automaton.edges[edge].byte != byte { edge = automaton.edges[edge].next; }
    return edge;
}

fn aho_add_edge<T>(automaton: AhoCorasick<T>&, node: i64, byte: u8, child: i64) {
    automaton.edges.push(AhoEdge { byte: byte, child: child, next: automaton.nodes[node].first_edge });
    automaton.nodes[node].first_edge = automaton.edges.len - 1;
}

fn aho_add_output<T>(automaton: AhoCorasick<T>&, node: i64, pattern_id: i64) {
    automaton.outputs.push(AhoOutput { pattern_id: pattern_id, next: -1 });
    let output = automaton.outputs.len - 1;
    if automaton.nodes[node].first_output < 0 {
        automaton.nodes[node].first_output = output;
    } else {
        automaton.outputs[automaton.nodes[node].last_output].next = output;
    }
    automaton.nodes[node].last_output = output;
}

fn aho_add_pattern<T>(automaton: AhoCorasick<T>&, pattern: u8[:], value: T) -> bool {
    if automaton.built || pattern.len == 0 { return false; }
    automaton.pattern_starts.push(automaton.pattern_bytes.len);
    automaton.pattern_lengths.push(pattern.len);
    automaton.values.push(value);
    automaton.pattern_bytes.append(pattern);
    return true;
}

fn aho_build<T>(automaton: AhoCorasick<T>&) -> bool {
    automaton.nodes = [];
    automaton.edges = [];
    automaton.outputs = [];
    aho_new_node(automaton);

    for pattern_id in automaton.pattern_lengths.len {
        var state = 0;
        for position in automaton.pattern_lengths[pattern_id] {
            let byte = automaton.pattern_bytes[automaton.pattern_starts[pattern_id] + position];
            var edge = aho_find_edge(automaton, state, byte);
            if edge < 0 {
                let child = aho_new_node(automaton);
                aho_add_edge(automaton, state, byte, child);
                state = child;
            } else {
                state = automaton.edges[edge].child;
            }
        }
        aho_add_output(automaton, state, pattern_id);
    }

    var queue: i64[>..] = [];
    var edge = automaton.nodes[0].first_edge;
    while edge >= 0 {
        let child = automaton.edges[edge].child;
        automaton.nodes[child].fail = 0;
        automaton.nodes[child].output_link = -1;
        queue.push(child);
        edge = automaton.edges[edge].next;
    }
    var head = 0;
    while head < queue.len {
        let state = queue[head];
        head += 1;
        edge = automaton.nodes[state].first_edge;
        while edge >= 0 {
            let byte = automaton.edges[edge].byte;
            let child = automaton.edges[edge].child;
            var fallback = automaton.nodes[state].fail;
            var target = aho_find_edge(automaton, fallback, byte);
            while fallback > 0 && target < 0 {
                fallback = automaton.nodes[fallback].fail;
                target = aho_find_edge(automaton, fallback, byte);
            }
            if target >= 0 { automaton.nodes[child].fail = automaton.edges[target].child; }
            else { automaton.nodes[child].fail = 0; }

            let failure = automaton.nodes[child].fail;
            if automaton.nodes[failure].first_output >= 0 { automaton.nodes[child].output_link = failure; }
            else { automaton.nodes[child].output_link = automaton.nodes[failure].output_link; }
            queue.push(child);
            edge = automaton.edges[edge].next;
        }
    }
    automaton.built = true;
    return true;
}

fn aho_find_all<T>(automaton: AhoCorasick<T>&, text: u8[:]) -> AhoMatch<T>[>..] {
    var matches: AhoMatch<T>[>..] = [];
    if !automaton.built || automaton.nodes.len == 0 { return matches; }
    var state = 0;
    for position in text.len {
        let byte = text[position];
        var edge = aho_find_edge(automaton, state, byte);
        while state > 0 && edge < 0 {
            state = automaton.nodes[state].fail;
            edge = aho_find_edge(automaton, state, byte);
        }
        if edge >= 0 { state = automaton.edges[edge].child; }

        var output_state = state;
        loop {
            var output = automaton.nodes[output_state].first_output;
            while output >= 0 {
                let pattern_id = automaton.outputs[output].pattern_id;
                let pattern_length = automaton.pattern_lengths[pattern_id];
                let end = position + 1;
                matches.push(AhoMatch<T> {
                    pattern_id: pattern_id,
                    start: end - pattern_length,
                    end: end,
                    value: automaton.values[pattern_id],
                });
                output = automaton.outputs[output].next;
            }
            output_state = automaton.nodes[output_state].output_link;
            if output_state < 0 { break; }
        }
    }
    return matches;
}

fn main() {
    var automaton = AhoCorasick<i64> {};
    assert(aho_add_pattern(automaton, [104, 101], 10));
    assert(aho_add_pattern(automaton, [115, 104, 101], 20));
    assert(aho_add_pattern(automaton, [104, 105, 115], 30));
    assert(aho_add_pattern(automaton, [104, 101, 114, 115], 40));
    assert(aho_add_pattern(automaton, [104, 101], 50));
    assert(aho_add_pattern(automaton, [97], 60));
    assert(aho_add_pattern(automaton, [98, 97], 70));
    assert(aho_add_pattern(automaton, [99, 98, 97], 80));
    assert(!aho_add_pattern(automaton, [], 90));
    assert(aho_build(automaton));
    let text: u8[>..] = [117, 115, 104, 101, 114, 115, 32, 99, 98, 97];
    let matches = aho_find_all(automaton, text);
    assert(matches.len == 7);
    assert(matches[0].pattern_id == 1 && matches[0].start == 1 && matches[0].end == 4 && matches[0].value == 20);
    assert(matches[1].pattern_id == 0 && matches[1].start == 2 && matches[1].end == 4 && matches[1].value == 10);
    assert(matches[2].pattern_id == 4 && matches[2].start == 2 && matches[2].end == 4 && matches[2].value == 50);
    assert(matches[3].pattern_id == 3 && matches[3].start == 2 && matches[3].end == 6 && matches[3].value == 40);
    assert(matches[4].pattern_id == 7 && matches[4].start == 7 && matches[4].end == 10 && matches[4].value == 80);
    assert(matches[5].pattern_id == 6 && matches[5].start == 8 && matches[5].end == 10 && matches[5].value == 70);
    assert(matches[6].pattern_id == 5 && matches[6].start == 9 && matches[6].end == 10 && matches[6].value == 60);

    var empty = AhoCorasick<i64> {};
    assert(aho_build(empty));
    assert(aho_find_all(empty, text).len == 0);
    assert(!aho_add_pattern(empty, [], 0));
    print("Goose generic Aho-Corasick: ok");
}
