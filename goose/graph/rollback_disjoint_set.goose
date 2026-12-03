import std;

struct RollbackDSUChange { child: i64, parent: i64, parent_old_size: i64 }
struct OfflineConnectivityOperation { kind: i64, edge_id: i64, u: i64, v: i64 }
struct OfflineConnectivitySegmentEdge { u: i64, v: i64, next: i64 }
struct OfflineConnectivityFrame { node: i64, left: i64, right: i64, phase: i64, snapshot: i64 }

const OFFLINE_CONNECTIVITY_ADD: i64 = 0;
const OFFLINE_CONNECTIVITY_REMOVE: i64 = 1;
const OFFLINE_CONNECTIVITY_QUERY: i64 = 2;
const OFFLINE_CONNECTIVITY_MAX_TREE_BASE: i64 = 4611686018427387903;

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

fn offline_connectivity_sift_ids(ids: i64[>..]&, root_start: i64, end: i64) {
    var root = root_start;
    loop {
        let left = root * 2 + 1;
        if left >= end { return; }
        var child = left;
        if left + 1 < end && ids[left] < ids[left + 1] { child = left + 1; }
        if ids[root] >= ids[child] { return; }
        swap(ids[root], ids[child]);
        root = child;
    }
}

fn offline_connectivity_sort_ids(ids: i64[>..]&) {
    var root = ids.len / 2;
    while root > 0 {
        root -= 1;
        offline_connectivity_sift_ids(ids, root, ids.len);
    }
    var end = ids.len;
    while end > 1 {
        end -= 1;
        swap(ids[0], ids[end]);
        offline_connectivity_sift_ids(ids, 0, end);
    }
}

fn offline_connectivity_find_id(ids: i64[:], id: i64) -> i64 {
    var low = 0;
    var high = ids.len;
    while low < high {
        let middle = low + (high - low) / 2;
        if ids[middle] < id { low = middle + 1; }
        else { high = middle; }
    }
    if low < ids.len && ids[low] == id { return low; }
    return -1;
}

fn offline_connectivity_add_interval(
    heads: i64[>..]&, edges: OfflineConnectivitySegmentEdge[>..]&, base: i64,
    start: i64, end: i64, u: i64, v: i64,
) {
    var left = start + base;
    var right = end + base;
    while left < right {
        if left & 1 != 0 {
            edges.push(OfflineConnectivitySegmentEdge { u: u, v: v, next: heads[left] });
            heads[left] = edges.len - 1;
            left += 1;
        }
        if right & 1 != 0 {
            right -= 1;
            edges.push(OfflineConnectivitySegmentEdge { u: u, v: v, next: heads[right] });
            heads[right] = edges.len - 1;
        }
        left >>= 1;
        right >>= 1;
    }
}

// Processes an entire operation timeline and writes one answer per query in
// chronological order. Distinct active edge IDs permit parallel edges; an ID
// may be reused after removal. False means invalid input and leaves result
// unchanged.
fn offline_dynamic_connectivity(
    vertex_count: i64,
    operations: OfflineConnectivityOperation[:],
    result: bool[>..]&,
) -> bool {
    if vertex_count < 0 { return false; }
    var ids: i64[>..] = [];
    for operation in operations {
        if operation.kind == OFFLINE_CONNECTIVITY_ADD {
            if operation.u < 0 || operation.u >= vertex_count || operation.v < 0 || operation.v >= vertex_count { return false; }
            ids.push(operation.edge_id);
        } else if operation.kind == OFFLINE_CONNECTIVITY_REMOVE {
            ids.push(operation.edge_id);
        } else if operation.kind == OFFLINE_CONNECTIVITY_QUERY {
            if operation.u < 0 || operation.u >= vertex_count || operation.v < 0 || operation.v >= vertex_count { return false; }
        } else {
            return false;
        }
    }
    offline_connectivity_sort_ids(ids);

    var base = 1;
    while base < operations.len {
        if base > OFFLINE_CONNECTIVITY_MAX_TREE_BASE { return false; }
        base *= 2;
    }
    if base > OFFLINE_CONNECTIVITY_MAX_TREE_BASE { return false; }

    var heads: i64[>..] = [];
    for _ in base * 2 { heads.push(-1); }
    var segment_edges: OfflineConnectivitySegmentEdge[>..] = [];
    var active: bool[>..] = [];
    var starts: i64[>..] = [];
    var edge_u: i64[>..] = [];
    var edge_v: i64[>..] = [];
    for _ in ids.len {
        active.push(false);
        starts.push(0);
        edge_u.push(0);
        edge_v.push(0);
    }

    for time in operations.len {
        let operation = operations[time];
        if operation.kind == OFFLINE_CONNECTIVITY_ADD {
            let slot = offline_connectivity_find_id(ids, operation.edge_id);
            if slot < 0 || active[slot] { return false; }
            active[slot] = true;
            starts[slot] = time;
            edge_u[slot] = operation.u;
            edge_v[slot] = operation.v;
        } else if operation.kind == OFFLINE_CONNECTIVITY_REMOVE {
            let slot = offline_connectivity_find_id(ids, operation.edge_id);
            if slot < 0 || !active[slot] { return false; }
            offline_connectivity_add_interval(heads, segment_edges, base, starts[slot], time, edge_u[slot], edge_v[slot]);
            active[slot] = false;
        }
    }
    for slot in ids.len {
        if active[slot] {
            offline_connectivity_add_interval(heads, segment_edges, base, starts[slot], operations.len, edge_u[slot], edge_v[slot]);
        }
    }

    var set = RollbackDisjointSet {};
    assert(rollback_dsu_init(set, vertex_count));
    var answers: bool[>..] = [];
    var frames: OfflineConnectivityFrame[>..] = [
        OfflineConnectivityFrame { node: 1, left: 0, right: base, phase: 0, snapshot: 0 },
    ];
    while frames.len > 0 {
        let last = frames.len - 1;
        if frames[last].phase == 0 {
            let snapshot = rollback_dsu_snapshot(set);
            frames[last].snapshot = snapshot;
            var edge = heads[frames[last].node];
            while edge >= 0 {
                rollback_dsu_union(set, segment_edges[edge].u, segment_edges[edge].v);
                edge = segment_edges[edge].next;
            }
            if frames[last].right - frames[last].left == 1 {
                let time = frames[last].left;
                if time < operations.len && operations[time].kind == OFFLINE_CONNECTIVITY_QUERY {
                    answers.push(rollback_dsu_connected(set, operations[time].u, operations[time].v));
                }
                assert(rollback_dsu_rollback(set, snapshot));
                frames.pop();
                continue;
            }
            let node = frames[last].node;
            let left = frames[last].left;
            let middle = left + (frames[last].right - left) / 2;
            frames[last].phase = 1;
            frames.push(OfflineConnectivityFrame { node: node * 2, left: left, right: middle, phase: 0, snapshot: 0 });
            continue;
        }
        if frames[last].phase == 1 {
            let node = frames[last].node;
            let middle = frames[last].left + (frames[last].right - frames[last].left) / 2;
            let right = frames[last].right;
            frames[last].phase = 2;
            frames.push(OfflineConnectivityFrame { node: node * 2 + 1, left: middle, right: right, phase: 0, snapshot: 0 });
            continue;
        }
        let snapshot = frames[last].snapshot;
        assert(rollback_dsu_rollback(set, snapshot));
        frames.pop();
    }

    result = copy(answers);
    return true;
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

    let timeline: OfflineConnectivityOperation[>..] = [
        OfflineConnectivityOperation { kind: OFFLINE_CONNECTIVITY_ADD, edge_id: -7, u: 0, v: 1 },
        OfflineConnectivityOperation { kind: OFFLINE_CONNECTIVITY_ADD, edge_id: 12, u: 0, v: 1 },
        OfflineConnectivityOperation { kind: OFFLINE_CONNECTIVITY_ADD, edge_id: 99, u: 1, v: 2 },
        OfflineConnectivityOperation { kind: OFFLINE_CONNECTIVITY_QUERY, edge_id: 0, u: 0, v: 2 },
        OfflineConnectivityOperation { kind: OFFLINE_CONNECTIVITY_REMOVE, edge_id: -7, u: 0, v: 0 },
        OfflineConnectivityOperation { kind: OFFLINE_CONNECTIVITY_QUERY, edge_id: 0, u: 0, v: 2 },
        OfflineConnectivityOperation { kind: OFFLINE_CONNECTIVITY_REMOVE, edge_id: 99, u: 0, v: 0 },
        OfflineConnectivityOperation { kind: OFFLINE_CONNECTIVITY_QUERY, edge_id: 0, u: 0, v: 2 },
        OfflineConnectivityOperation { kind: OFFLINE_CONNECTIVITY_REMOVE, edge_id: 12, u: 0, v: 0 },
        OfflineConnectivityOperation { kind: OFFLINE_CONNECTIVITY_QUERY, edge_id: 0, u: 0, v: 2 },
        OfflineConnectivityOperation { kind: OFFLINE_CONNECTIVITY_ADD, edge_id: 12, u: 0, v: 2 },
        OfflineConnectivityOperation { kind: OFFLINE_CONNECTIVITY_QUERY, edge_id: 0, u: 0, v: 2 },
    ];
    var answers: bool[>..] = [];
    assert(offline_dynamic_connectivity(4, timeline, answers));
    assert(answers.len == 5);
    assert(answers[0] && answers[1] && !answers[2] && !answers[3] && answers[4]);

    let invalid: OfflineConnectivityOperation[>..] = [
        OfflineConnectivityOperation { kind: OFFLINE_CONNECTIVITY_ADD, edge_id: 5, u: 0, v: 1 },
        OfflineConnectivityOperation { kind: OFFLINE_CONNECTIVITY_ADD, edge_id: 5, u: 1, v: 0 },
    ];
    let retained: bool[>..] = [true];
    answers = copy(retained);
    assert(!offline_dynamic_connectivity(2, invalid, answers));
    assert(answers.len == 1 && answers[0]);
    assert(!offline_dynamic_connectivity(-1, timeline, answers));
    print("Goose rollback DSU and offline dynamic connectivity: ok");
}
