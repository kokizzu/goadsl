import std;

struct DSUNode { parent: i64, size: i64 }
struct DisjointSet { components: i64, nodes: DSUNode[>..] }

fn new_disjoint_set(count: i64) -> DisjointSet {
    assert(count >= 0);
    var set = DisjointSet { components: count, nodes: [] };
    for element in count {
        set.nodes.push(DSUNode { parent: element, size: 1 });
    }
    return set;
}

fn dsu_len(set: DisjointSet&) -> i64 { return set.nodes.len; }
fn dsu_components(set: DisjointSet&) -> i64 { return set.components; }

fn dsu_find(set: DisjointSet&, element: i64) -> i64 {
    if element < 0 || element >= set.nodes.len { return -1; }
    var root = element;
    while set.nodes[root].parent != root {
        set.nodes[root].parent = set.nodes[set.nodes[root].parent].parent;
        root = set.nodes[root].parent;
    }
    return root;
}

fn dsu_union(set: DisjointSet&, a: i64, b: i64) -> bool {
    var root_a = dsu_find(set, a);
    var root_b = dsu_find(set, b);
    if root_a < 0 || root_b < 0 || root_a == root_b { return false; }
    if set.nodes[root_a].size < set.nodes[root_b].size { swap(root_a, root_b); }
    set.nodes[root_b].parent = root_a;
    set.nodes[root_a].size += set.nodes[root_b].size;
    set.components -= 1;
    return true;
}

fn dsu_connected(set: DisjointSet&, a: i64, b: i64) -> bool {
    let root_a = dsu_find(set, a);
    let root_b = dsu_find(set, b);
    return root_a >= 0 && root_b >= 0 && root_a == root_b;
}

fn dsu_component_size(set: DisjointSet&, element: i64) -> i64 {
    let root = dsu_find(set, element);
    if root < 0 { return 0; }
    return set.nodes[root].size;
}

fn main() {
    var set = new_disjoint_set(7);
    assert(dsu_len(set) == 7 && dsu_components(set) == 7);
    assert(dsu_union(set, 0, 1));
    assert(dsu_union(set, 1, 2));
    assert(dsu_union(set, 4, 5));
    assert(dsu_union(set, 2, 5));
    assert(!dsu_union(set, 0, 4));
    assert(dsu_components(set) == 3);
    assert(dsu_connected(set, 0, 5));
    assert(!dsu_connected(set, 0, 3));
    assert(dsu_component_size(set, 4) == 5);
    assert(dsu_find(set, -1) == -1 && dsu_find(set, 7) == -1);
    assert(!dsu_union(set, 0, 7) && !dsu_connected(set, 0, 7));
    assert(dsu_component_size(set, 7) == 0);
    let empty = new_disjoint_set(0);
    assert(dsu_len(empty) == 0 && dsu_components(empty) == 0);
    print("Goose disjoint set: ok");
}
