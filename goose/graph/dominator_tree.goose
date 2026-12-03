import std;

struct DominatorFrame { vertex: i64, next_edge: i64 }

fn dominator_eval(vertex: i64, ancestor: i64[>..]&, label: i64[>..]&, semi: i64[:], path: i64[>..]&) -> i64 {
    if ancestor[vertex] == 0 { return label[vertex]; }
    while path.len > 0 { path.pop(); }
    var current = vertex;
    while ancestor[ancestor[current]] != 0 {
        path.push(current);
        current = ancestor[current];
    }
    while path.len > 0 {
        let node = path.pop();
        let parent = ancestor[node];
        if semi[label[parent]] < semi[label[node]] { label[node] = label[parent]; }
        ancestor[node] = ancestor[parent];
    }
    return label[vertex];
}

// Computes immediate dominators for vertices reachable from root. The root
// dominates itself; unreachable vertices receive -1. Invalid CSR input leaves
// the output unchanged. Self-loops and duplicate edges are accepted.
fn immediate_dominators(vertex_count: i64, offsets: i64[:], edges: i64[:], root: i64, result: i64[>..]&) -> bool {
    if vertex_count <= 0 || root < 0 || root >= vertex_count || offsets.len != vertex_count + 1 { return false; }
    if offsets[0] != 0 || offsets[vertex_count] != edges.len { return false; }
    for vertex in vertex_count {
        if offsets[vertex] < 0 || offsets[vertex] > offsets[vertex + 1] || offsets[vertex + 1] > edges.len { return false; }
    }
    for neighbor in edges { if neighbor < 0 || neighbor >= vertex_count { return false; } }

    var dfs_number: i64[>..] = [];
    for _ in vertex_count { dfs_number.push(0); }
    var vertex_by_dfs: i64[>..] = [-1];
    var dfs_parent: i64[>..] = [0];
    dfs_number[root] = 1;
    vertex_by_dfs.push(root);
    dfs_parent.push(0);
    var frames: DominatorFrame[>..] = [DominatorFrame { vertex: root, next_edge: 0 }];
    while frames.len > 0 {
        let frame_index = frames.len - 1;
        let vertex = frames[frame_index].vertex;
        let edge_count = offsets[vertex + 1] - offsets[vertex];
        if frames[frame_index].next_edge >= edge_count { frames.pop(); continue; }
        let edge_index = offsets[vertex] + frames[frame_index].next_edge;
        frames[frame_index].next_edge += 1;
        let neighbor = edges[edge_index];
        if dfs_number[neighbor] != 0 { continue; }
        dfs_number[neighbor] = vertex_by_dfs.len;
        vertex_by_dfs.push(neighbor);
        dfs_parent.push(dfs_number[vertex]);
        frames.push(DominatorFrame { vertex: neighbor, next_edge: 0 });
    }

    let dfs_count = vertex_by_dfs.len - 1;
    let array_size = dfs_count + 1;
    var predecessor_count: i64[>..] = [];
    for _ in array_size { predecessor_count.push(0); }
    for vertex in vertex_count {
        let from_number = dfs_number[vertex];
        if from_number == 0 { continue; }
        for edge_index in offsets[vertex]..offsets[vertex + 1] {
            let to_number = dfs_number[edges[edge_index]];
            if to_number > 0 { predecessor_count[to_number] += 1; }
        }
    }
    var predecessor_offsets: i64[>..] = [0, 0];
    for index in dfs_count { predecessor_offsets.push(predecessor_offsets[index + 1] + predecessor_count[index + 1]); }
    var predecessor_edges: i64[>..] = [];
    for _ in predecessor_offsets[dfs_count + 1] { predecessor_edges.push(0); }
    var predecessor_cursor: i64[>..] = [];
    for value in predecessor_offsets { predecessor_cursor.push(value); }
    for vertex in vertex_count {
        let from_number = dfs_number[vertex];
        if from_number == 0 { continue; }
        for edge_index in offsets[vertex]..offsets[vertex + 1] {
            let to_number = dfs_number[edges[edge_index]];
            if to_number == 0 { continue; }
            let slot = predecessor_cursor[to_number];
            predecessor_edges[slot] = from_number;
            predecessor_cursor[to_number] += 1;
        }
    }

    var semi: i64[>..] = [];
    var label: i64[>..] = [];
    var ancestor: i64[>..] = [];
    var idom_by_dfs: i64[>..] = [];
    var bucket_head: i64[>..] = [];
    var bucket_next: i64[>..] = [];
    for _ in array_size {
        semi.push(0);
        label.push(0);
        ancestor.push(0);
        idom_by_dfs.push(0);
        bucket_head.push(-1);
        bucket_next.push(-1);
    }
    for offset in dfs_count {
        let number = offset + 1;
        semi[number] = number;
        label[number] = number;
    }

    var eval_path: i64[>..] = [];
    var vertex = dfs_count;
    while vertex > 1 {
        for edge_index in predecessor_offsets[vertex]..predecessor_offsets[vertex + 1] {
            let predecessor = predecessor_edges[edge_index];
            let best = dominator_eval(predecessor, ancestor, label, semi, eval_path);
            if semi[best] < semi[vertex] { semi[vertex] = semi[best]; }
        }
        bucket_next[vertex] = bucket_head[semi[vertex]];
        bucket_head[semi[vertex]] = vertex;
        let parent = dfs_parent[vertex];
        ancestor[vertex] = parent;
        var candidate = bucket_head[parent];
        bucket_head[parent] = -1;
        while candidate >= 0 {
            let following = bucket_next[candidate];
            let best = dominator_eval(candidate, ancestor, label, semi, eval_path);
            if semi[best] < semi[candidate] { idom_by_dfs[candidate] = best; }
            else { idom_by_dfs[candidate] = parent; }
            candidate = following;
        }
        vertex -= 1;
    }
    for offset in dfs_count - 1 {
        let number = offset + 2;
        if idom_by_dfs[number] != semi[number] {
            idom_by_dfs[number] = idom_by_dfs[idom_by_dfs[number]];
        }
    }

    var computed: i64[>..] = [];
    for _ in vertex_count { computed.push(-1); }
    computed[root] = root;
    for offset in dfs_count - 1 {
        let number = offset + 2;
        computed[vertex_by_dfs[number]] = vertex_by_dfs[idom_by_dfs[number]];
    }
    while result.len > 0 { result.pop(); }
    for parent in computed { result.push(parent); }
    return true;
}

fn dominator_reference(vertex_count: i64, offsets: i64[:], edges: i64[:], root: i64, result: i64[>..]&) -> bool {
    var reachable: bool[>..] = [];
    for _ in vertex_count { reachable.push(false); }
    reachable[root] = true;
    var queue: i64[>..] = [root];
    var head = 0;
    while head < queue.len {
        let vertex = queue[head];
        head += 1;
        for edge_index in offsets[vertex]..offsets[vertex + 1] {
            let next = edges[edge_index];
            if !reachable[next] { reachable[next] = true; queue.push(next); }
        }
    }

    var dominates: bool[>..] = [];
    for _ in vertex_count * vertex_count { dominates.push(false); }
    for vertex in vertex_count {
        if reachable[vertex] {
            for candidate in vertex_count { dominates[vertex * vertex_count + candidate] = reachable[candidate]; }
        }
    }
    for candidate in vertex_count { dominates[root * vertex_count + candidate] = candidate == root; }

    var changed = true;
    while changed {
        changed = false;
        for vertex in vertex_count {
            if !reachable[vertex] || vertex == root { continue; }
            var next: bool[>..] = [];
            for _ in vertex_count { next.push(false); }
            var first = true;
            for predecessor in vertex_count {
                if !reachable[predecessor] { continue; }
                for edge_index in offsets[predecessor]..offsets[predecessor + 1] {
                    if edges[edge_index] != vertex { continue; }
                    if first {
                        for candidate in vertex_count { next[candidate] = dominates[predecessor * vertex_count + candidate]; }
                        first = false;
                    } else {
                        for candidate in vertex_count {
                            next[candidate] = next[candidate] && dominates[predecessor * vertex_count + candidate];
                        }
                    }
                }
            }
            if first { return false; }
            next[vertex] = true;
            for candidate in vertex_count {
                let index = vertex * vertex_count + candidate;
                if next[candidate] != dominates[index] { changed = true; }
                dominates[index] = next[candidate];
            }
        }
    }

    while result.len > 0 { result.pop(); }
    for _ in vertex_count { result.push(-1); }
    result[root] = root;
    for vertex in vertex_count {
        if !reachable[vertex] || vertex == root { continue; }
        var best = -1;
        var best_size = -1;
        for candidate in vertex_count {
            if candidate == vertex || !dominates[vertex * vertex_count + candidate] { continue; }
            var size = 0;
            for other in vertex_count { if dominates[candidate * vertex_count + other] { size += 1; } }
            if size > best_size { best = candidate; best_size = size; }
        }
        if best < 0 { return false; }
        result[vertex] = best;
    }
    return true;
}

fn main() {
    let offsets: i64[>..] = [0, 2, 3, 4, 6, 7, 8, 10, 10, 11];
    let edges: i64[>..] = [1, 2, 3, 3, 4, 5, 6, 6, 3, 7, 8];
    let expected: i64[>..] = [0, 0, 0, 0, 3, 3, 3, 6, -1];
    var got: i64[>..] = [];
    var want: i64[>..] = [];
    assert(immediate_dominators(9, offsets, edges, 0, got));
    assert(dominator_reference(9, offsets, edges, 0, want));
    assert(got.len == expected.len && want.len == expected.len);
    for vertex in 9 { assert(got[vertex] == expected[vertex] && want[vertex] == expected[vertex]); }

    let old_length = got.len;
    let invalid_offsets: i64[>..] = [0, 1];
    let invalid_edges: i64[>..] = [1];
    assert(!immediate_dominators(1, invalid_offsets, invalid_edges, 0, got));
    assert(got.len == old_length);
    assert(!immediate_dominators(9, offsets, edges, 9, got));
    assert(got.len == old_length);

    var state: i64 = 77341;
    for trial in 200 {
        let vertex_count = 7;
        var degree: i64[>..] = [];
        var random_edges: i64[>..] = [];
        for from in vertex_count {
            var count = 0;
            for to in vertex_count {
                state = (state * 1664525 + 1013904223) % 4294967296;
                if state % 7 == 0 {
                    random_edges.push(to);
                    count += 1;
                    if state % 31 == 0 { random_edges.push(to); count += 1; }
                }
            }
            degree.push(count);
        }
        var random_offsets: i64[>..] = [0];
        for vertex in vertex_count { random_offsets.push(random_offsets[vertex] + degree[vertex]); }
        let root = trial % vertex_count;
        assert(immediate_dominators(vertex_count, random_offsets, random_edges, root, got));
        assert(dominator_reference(vertex_count, random_offsets, random_edges, root, want));
        for vertex in vertex_count { assert(got[vertex] == want[vertex]); }
    }

    let deep_count = 10000;
    var deep_offsets: i64[>..] = [0];
    var deep_edges: i64[>..] = [];
    for vertex in deep_count {
        if vertex + 1 < deep_count { deep_edges.push(vertex + 1); }
        deep_offsets.push(deep_edges.len);
    }
    assert(immediate_dominators(deep_count, deep_offsets, deep_edges, 0, got));
    assert(got.len == deep_count && got[0] == 0);
    for vertex in 1..deep_count { assert(got[vertex] == vertex - 1); }
    print("Goose Lengauer-Tarjan immediate dominators: ok");
}
