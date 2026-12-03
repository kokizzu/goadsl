import std;

struct TrieNode { first_edge: i64, value_slot: i64 }
struct TrieEdge { byte: u8, child: i64, next: i64 }
root struct Trie<V> {
    length: i64 = 0,
    nodes: TrieNode[>..] = [],
    edges: TrieEdge[>..] = [],
    values: V[>..] = [],
    free_nodes: i64[>..<] = [],
    free_edges: i64[>..<] = [],
    free_values: i64[>..<] = [],
}

fn trie_init<V>(tree: Trie<V>&) {
    if tree.nodes.len == 0 { tree.nodes.push(TrieNode { first_edge: -1, value_slot: -1 }); }
}

fn trie_alloc_node<V>(tree: Trie<V>&) -> i64 {
    if tree.free_nodes.len > 0 {
        let index = tree.free_nodes.pop();
        tree.nodes[index] = TrieNode { first_edge: -1, value_slot: -1 };
        return index;
    }
    tree.nodes.push(TrieNode { first_edge: -1, value_slot: -1 });
    return tree.nodes.len - 1;
}

fn trie_alloc_edge<V>(tree: Trie<V>&, byte: u8, child: i64, next: i64) -> i64 {
    if tree.free_edges.len > 0 {
        let index = tree.free_edges.pop();
        tree.edges[index] = TrieEdge { byte: byte, child: child, next: next };
        return index;
    }
    tree.edges.push(TrieEdge { byte: byte, child: child, next: next });
    return tree.edges.len - 1;
}

fn trie_alloc_value<V>(tree: Trie<V>&, value: V) -> i64 {
    if tree.free_values.len > 0 {
        let index = tree.free_values.pop();
        tree.values[index] .= value;
        return index;
    }
    tree.values.push(value);
    return tree.values.len - 1;
}

fn trie_find<V>(tree: Trie<V>&, key: u8[:]) -> i64 {
    if tree.nodes.len == 0 { return -1; }
    var node = 0;
    for i in key.len {
        var edge = tree.nodes[node].first_edge;
        while edge >= 0 && tree.edges[edge].byte != key[i] { edge = tree.edges[edge].next; }
        if edge < 0 { return -1; }
        node = tree.edges[edge].child;
    }
    if tree.nodes[node].value_slot < 0 { return -1; }
    return node;
}

fn trie_get<V>(tree: Trie<V>&, key: u8[:]) -> V? {
    let node = trie_find(tree, key);
    if node < 0 { return null; }
    return tree.values[tree.nodes[node].value_slot];
}

fn trie_set<V>(tree: Trie<V>&, key: u8[:], value: V) -> bool {
    trie_init(tree);
    var node = 0;
    for i in key.len {
        var edge = tree.nodes[node].first_edge;
        while edge >= 0 && tree.edges[edge].byte != key[i] { edge = tree.edges[edge].next; }
        if edge < 0 {
            let child = trie_alloc_node(tree);
            let added = trie_alloc_edge(tree, key[i], child, tree.nodes[node].first_edge);
            tree.nodes[node].first_edge = added;
            node = child;
        } else { node = tree.edges[edge].child; }
    }
    if tree.nodes[node].value_slot >= 0 {
        tree.values[tree.nodes[node].value_slot] .= value;
        return true;
    }
    tree.nodes[node].value_slot = trie_alloc_value(tree, value);
    tree.length += 1;
    return false;
}

fn trie_prefix_count<V>(tree: Trie<V>&, prefix: u8[:]) -> i64 {
    if tree.nodes.len == 0 { return 0; }
    var node = 0;
    for i in prefix.len {
        var edge = tree.nodes[node].first_edge;
        while edge >= 0 && tree.edges[edge].byte != prefix[i] { edge = tree.edges[edge].next; }
        if edge < 0 { return 0; }
        node = tree.edges[edge].child;
    }
    var count = 0;
    var stack: i64[>..] = [node];
    while stack.len > 0 {
        let current = stack.pop();
        if tree.nodes[current].value_slot >= 0 { count += 1; }
        var edge = tree.nodes[current].first_edge;
        while edge >= 0 { stack.push(tree.edges[edge].child); edge = tree.edges[edge].next; }
    }
    return count;
}

fn trie_delete<V>(tree: Trie<V>&, key: u8[:]) -> bool {
    if tree.nodes.len == 0 { return false; }
    var path_nodes: i64[>..] = [0];
    var path_edges: i64[>..] = [];
    var node = 0;
    for i in key.len {
        var edge = tree.nodes[node].first_edge;
        while edge >= 0 && tree.edges[edge].byte != key[i] { edge = tree.edges[edge].next; }
        if edge < 0 { return false; }
        path_edges.push(edge);
        node = tree.edges[edge].child;
        path_nodes.push(node);
    }
    let slot = tree.nodes[node].value_slot;
    if slot < 0 { return false; }
    tree.free_values.push(slot);
    tree.nodes[node].value_slot = -1;
    tree.length -= 1;
    var i = key.len - 1;
    while i >= 0 {
        let child = path_nodes[i + 1];
        if tree.nodes[child].value_slot >= 0 || tree.nodes[child].first_edge >= 0 { break; }
        let parent = path_nodes[i];
        let edge = path_edges[i];
        var previous = -1;
        var current = tree.nodes[parent].first_edge;
        while current != edge { previous = current; current = tree.edges[current].next; }
        if previous < 0 { tree.nodes[parent].first_edge = tree.edges[edge].next; }
        else { tree.edges[previous].next = tree.edges[edge].next; }
        tree.free_edges.push(edge);
        tree.free_nodes.push(child);
        i -= 1;
    }
    return true;
}

fn main() {
    var tree = Trie<i64> {};
    assert(!trie_set(tree, "", 1));
    assert(!trie_set(tree, "car", 2));
    assert(!trie_set(tree, "cart", 3));
    assert(!trie_set(tree, "cat", 4));
    assert(!trie_set(tree, "dog", 5));
    assert(trie_set(tree, "car", 20));
    let car = trie_get(tree, "car");
    assert(car);
    assert(car == 20);
    assert(trie_prefix_count(tree, "ca") == 3);
    assert(trie_prefix_count(tree, "") == 5);
    assert(trie_delete(tree, "car"));
    assert(!trie_delete(tree, "car"));
    assert(trie_prefix_count(tree, "car") == 1);
    assert(!trie_get(tree, "car"));
    assert(trie_delete(tree, "cart"));
    assert(!trie_set(tree, "cab", 8));
    let cab = trie_get(tree, "cab");
    assert(cab && cab == 8);
    assert(trie_prefix_count(tree, "ca") == 2);
    print("Goose generic byte trie: ok");
}
