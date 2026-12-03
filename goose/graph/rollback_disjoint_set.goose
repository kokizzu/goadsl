import std;

struct RollbackDSUChange { child: i64, parent: i64, parent_old_size: i64 }
root struct RollbackDisjointSet {
    components: i64 = 0,
    parent: i64[>..] = [],
    size: i64[>..] = [],
    history: RollbackDSUChange[>..] = [],
}

fn rollback_dsu_init(set: RollbackDisjointSet&, count: i64) -> bool {
    if count < 0 { return false; }
    set.components = count;
    set.parent = [];
    set.size = [];
    set.history = [];
    for element in count {
        set.parent.push(element);
        set.size.push(1);
    }
    return true;
}

fn rollback_dsu_len(set: RollbackDisjointSet&) -> i64 { return set.parent.len; }
fn rollback_dsu_components(set: RollbackDisjointSet&) -> i64 { return set.components; }
fn rollback_dsu_snapshot(set: RollbackDisjointSet&) -> i64 { return set.history.len; }

// Find does not compress paths, so every successful union remains reversible.
fn rollback_dsu_find(set: RollbackDisjointSet&, element: i64) -> i64 {
    if element < 0 || element >= set.parent.len { return -1; }
    var root = element;
    while set.parent[root] != root { root = set.parent[root]; }
    return root;
}

fn rollback_dsu_union(set: RollbackDisjointSet&, a: i64, b: i64) -> bool {
    var root_a = rollback_dsu_find(set, a);
    var root_b = rollback_dsu_find(set, b);
    if root_a < 0 || root_b < 0 || root_a == root_b { return false; }
    if set.size[root_a] < set.size[root_b] { swap(root_a, root_b); }
    set.history.push(RollbackDSUChange {
        child: root_b,
        parent: root_a,
        parent_old_size: set.size[root_a],
    });
    set.parent[root_b] = root_a;
    set.size[root_a] += set.size[root_b];
    set.components -= 1;
    return true;
}

// Returns false for a token outside the current history depth. Snapshots from
// an abandoned branch should be discarded after rollback.
fn rollback_dsu_rollback(set: RollbackDisjointSet&, snapshot: i64) -> bool {
    if snapshot < 0 || snapshot > set.history.len { return false; }
    while set.history.len > snapshot {
        let change = set.history.pop();
        set.parent[change.child] = change.child;
        set.size[change.parent] = change.parent_old_size;
        set.components += 1;
    }
    return true;
}

fn rollback_dsu_connected(set: RollbackDisjointSet&, a: i64, b: i64) -> bool {
    let root_a = rollback_dsu_find(set, a);
    let root_b = rollback_dsu_find(set, b);
    return root_a >= 0 && root_b >= 0 && root_a == root_b;
}

fn rollback_dsu_component_size(set: RollbackDisjointSet&, element: i64) -> i64 {
    let root = rollback_dsu_find(set, element);
    if root < 0 { return 0; }
    return set.size[root];
}

fn main() {
    var set = RollbackDisjointSet {};
    assert(rollback_dsu_init(set, 7));
    assert(rollback_dsu_len(set) == 7 && rollback_dsu_components(set) == 7);
    let initial = rollback_dsu_snapshot(set);
    assert(rollback_dsu_union(set, 0, 1));
    assert(rollback_dsu_union(set, 1, 2));
    assert(rollback_dsu_union(set, 4, 5));
    let branch = rollback_dsu_snapshot(set);
    assert(rollback_dsu_union(set, 2, 5));
    assert(!rollback_dsu_union(set, 0, 4));
    assert(rollback_dsu_connected(set, 0, 5));
    assert(rollback_dsu_components(set) == 3 && rollback_dsu_component_size(set, 4) == 5);
    assert(rollback_dsu_rollback(set, branch));
    assert(!rollback_dsu_connected(set, 0, 5) && rollback_dsu_components(set) == 4);
    assert(rollback_dsu_rollback(set, initial));
    assert(rollback_dsu_components(set) == 7 && !rollback_dsu_connected(set, 0, 1));
    assert(!rollback_dsu_rollback(set, -1) && !rollback_dsu_rollback(set, 1));
    assert(rollback_dsu_find(set, -1) == -1 && rollback_dsu_find(set, 7) == -1);
    assert(!rollback_dsu_union(set, -1, 0) && !rollback_dsu_connected(set, 0, 7));
    assert(rollback_dsu_component_size(set, 7) == 0);
    var empty = RollbackDisjointSet {};
    assert(rollback_dsu_init(empty, 0));
    assert(rollback_dsu_len(empty) == 0 && rollback_dsu_components(empty) == 0);
    assert(rollback_dsu_rollback(empty, 0));
    print("Goose rollback disjoint set: ok");
}
