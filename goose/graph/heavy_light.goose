import std;

const HLD_MAX_TREE_SIZE: i64 = 4611686018427387903;
const HLD_HASH_MODULUS: i64 = 1000000007;

struct HeavyLightEdge { from: i64, to: i64 }
struct HeavyLightIncidence { vertex: i64, edge_id: i64 }
struct HeavyLightChainStart { vertex: i64, head: i64 }

root struct HeavyLightTree<T> {
    length: i64 = 0,
    root: i64 = 0,
    identity: T = default<T>(),
    parent: i64[>..] = [],
    depth: i64[>..] = [],
    head: i64[>..] = [],
    position: i64[>..] = [],
    subtree_size: i64[>..] = [],
    vertex_at: i64[>..] = [],
    values: T[>..] = [],
    base_size: i64 = 1,
    forward: T[>..] = [],
    backward: T[>..] = [],
}

// Builds a static rooted tree and heavy-light index. It rejects invalid roots,
// endpoints, cycles, parallel edges, self-loops, and disconnected inputs.
// The tree remains unchanged when validation fails.
fn heavy_light_init<T, Combine: fn(T, T) -> T>(tree: HeavyLightTree<T>&, edges: HeavyLightEdge[:], values: T[:], root: i64, identity: T) -> bool {
    let vertex_count = values.len;
    if vertex_count <= 0 || root < 0 || root >= vertex_count || edges.len != vertex_count - 1 { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count { return false; }
    }

    var degree: i64[>..] = [];
    for _ in vertex_count { degree.push(0); }
    for edge in edges { degree[edge.from] += 1; degree[edge.to] += 1; }
    var offsets: i64[>..] = [0];
    for vertex in vertex_count { offsets.push(offsets[vertex] + degree[vertex]); }
    var cursor: i64[>..] = [];
    for vertex in vertex_count { cursor.push(offsets[vertex]); }
    var neighbors: i64[>..] = [];
    var edge_ids: i64[>..] = [];
    for _ in edges.len * 2 { neighbors.push(0); edge_ids.push(0); }
    for edge_index in edges.len {
        let edge = edges[edge_index];
        let first_slot = cursor[edge.from];
        neighbors[first_slot] = edge.to;
        edge_ids[first_slot] = edge_index;
        cursor[edge.from] += 1;
        let second_slot = cursor[edge.to];
        neighbors[second_slot] = edge.from;
        edge_ids[second_slot] = edge_index;
        cursor[edge.to] += 1;
    }

    var computed_parent: i64[>..] = [];
    var parent_edge: i64[>..] = [];
    var computed_depth: i64[>..] = [];
    for _ in vertex_count {
        computed_parent.push(-1);
        parent_edge.push(-1);
        computed_depth.push(0);
    }
    computed_parent[root] = root;
    var queue: i64[>..] = [root];
    var queue_head = 0;
    while queue_head < queue.len {
        let vertex = queue[queue_head];
        queue_head += 1;
        for incidence in offsets[vertex]..offsets[vertex + 1] {
            if edge_ids[incidence] == parent_edge[vertex] { continue; }
            let neighbor = neighbors[incidence];
            if computed_parent[neighbor] >= 0 { return false; }
            computed_parent[neighbor] = vertex;
            parent_edge[neighbor] = edge_ids[incidence];
            computed_depth[neighbor] = computed_depth[vertex] + 1;
            queue.push(neighbor);
        }
    }
    if queue.len != vertex_count { return false; }

    var computed_subtree: i64[>..] = [];
    var heavy: i64[>..] = [];
    for _ in vertex_count { computed_subtree.push(1); heavy.push(-1); }
    var order_index = queue.len;
    while order_index > 1 {
        order_index -= 1;
        let vertex = queue[order_index];
        let ancestor = computed_parent[vertex];
        computed_subtree[ancestor] += computed_subtree[vertex];
        if heavy[ancestor] < 0 || computed_subtree[vertex] > computed_subtree[heavy[ancestor]] { heavy[ancestor] = vertex; }
    }

    var computed_head: i64[>..] = [];
    var computed_position: i64[>..] = [];
    var computed_vertex_at: i64[>..] = [];
    var ordered_values: T[>..] = [];
    for _ in vertex_count {
        computed_head.push(0);
        computed_position.push(0);
        computed_vertex_at.push(0);
        ordered_values.push(identity);
    }
    var chain_starts: HeavyLightChainStart[>..] = [HeavyLightChainStart { vertex: root, head: root }];
    var timer = 0;
    while chain_starts.len > 0 {
        let start = chain_starts[chain_starts.len - 1];
        chain_starts.pop();
        var vertex = start.vertex;
        while vertex >= 0 {
            computed_head[vertex] = start.head;
            computed_position[vertex] = timer;
            computed_vertex_at[timer] = vertex;
            ordered_values[timer] = values[vertex];
            timer += 1;
            for incidence in offsets[vertex]..offsets[vertex + 1] {
                let child = neighbors[incidence];
                if computed_parent[child] == vertex && child != heavy[vertex] {
                    chain_starts.push(HeavyLightChainStart { vertex: child, head: child });
                }
            }
            vertex = heavy[vertex];
        }
    }
    if timer != vertex_count { return false; }

    var base_size = 1;
    while base_size < vertex_count {
        if base_size > HLD_MAX_TREE_SIZE / 2 { return false; }
        base_size *= 2;
    }
    if base_size > HLD_MAX_TREE_SIZE / 2 { return false; }
    var computed_forward: T[>..] = [];
    var computed_backward: T[>..] = [];
    for _ in base_size * 2 { computed_forward.push(identity); computed_backward.push(identity); }
    for index in vertex_count {
        computed_forward[base_size + index] = ordered_values[index];
        computed_backward[base_size + index] = ordered_values[index];
    }
    var node = base_size;
    while node > 1 {
        node -= 1;
        computed_forward[node] = Combine(computed_forward[node * 2], computed_forward[node * 2 + 1]);
        computed_backward[node] = Combine(computed_backward[node * 2 + 1], computed_backward[node * 2]);
    }

    tree.length = vertex_count;
    tree.root = root;
    tree.identity = identity;
    tree.parent = [];
    tree.depth = [];
    tree.head = [];
    tree.position = [];
    tree.subtree_size = [];
    tree.vertex_at = [];
    for value in computed_parent { tree.parent.push(value); }
    for value in computed_depth { tree.depth.push(value); }
    for value in computed_head { tree.head.push(value); }
    for value in computed_position { tree.position.push(value); }
    for value in computed_subtree { tree.subtree_size.push(value); }
    for value in computed_vertex_at { tree.vertex_at.push(value); }
    tree.values = [];
    for value in values { tree.values.push(value); }
    tree.base_size = base_size;
    tree.forward = [];
    tree.backward = [];
    for value in computed_forward { tree.forward.push(value); }
    for value in computed_backward { tree.backward.push(value); }
    return true;
}

fn heavy_light_len<T>(tree: HeavyLightTree<T>&) -> i64 { return tree.length; }

fn heavy_light_valid<T>(tree: HeavyLightTree<T>&, vertex: i64) -> bool {
    return vertex >= 0 && vertex < tree.length;
}

fn heavy_light_set<T, Combine: fn(T, T) -> T>(tree: HeavyLightTree<T>&, vertex: i64, value: T) -> bool {
    if !heavy_light_valid(tree, vertex) { return false; }
    tree.values[vertex] = value;
    var node = tree.base_size + tree.position[vertex];
    tree.forward[node] = value;
    tree.backward[node] = value;
    node /= 2;
    while node > 0 {
        tree.forward[node] = Combine(tree.forward[node * 2], tree.forward[node * 2 + 1]);
        tree.backward[node] = Combine(tree.backward[node * 2 + 1], tree.backward[node * 2]);
        node /= 2;
    }
    return true;
}

fn heavy_light_value<T>(tree: HeavyLightTree<T>&, vertex: i64, value: T&) -> bool {
    if !heavy_light_valid(tree, vertex) { return false; }
    value = tree.values[vertex];
    return true;
}

fn heavy_light_range_fold<T, Combine: fn(T, T) -> T>(tree: HeavyLightTree<T>&, start: i64, end: i64, reversed: bool, result: T&) {
    var left_aggregate = tree.identity;
    var right_aggregate = tree.identity;
    var left = start + tree.base_size;
    var right = end + tree.base_size;
    while left < right {
        if (left & 1) != 0 {
            if reversed { left_aggregate = Combine(tree.backward[left], left_aggregate); }
            else { left_aggregate = Combine(left_aggregate, tree.forward[left]); }
            left += 1;
        }
        if (right & 1) != 0 {
            right -= 1;
            if reversed { right_aggregate = Combine(right_aggregate, tree.backward[right]); }
            else { right_aggregate = Combine(tree.forward[right], right_aggregate); }
        }
        left /= 2;
        right /= 2;
    }
    if reversed { result = Combine(right_aggregate, left_aggregate); }
    else { result = Combine(left_aggregate, right_aggregate); }
}

fn heavy_light_path_fold<T, Combine: fn(T, T) -> T>(tree: HeavyLightTree<T>&, first: i64, second: i64, result: T&) -> bool {
    if !heavy_light_valid(tree, first) || !heavy_light_valid(tree, second) { return false; }
    var left_aggregate = tree.identity;
    var right_aggregate = tree.identity;
    var left_vertex = first;
    var right_vertex = second;
    var segment = tree.identity;
    while tree.head[left_vertex] != tree.head[right_vertex] {
        if tree.depth[tree.head[left_vertex]] >= tree.depth[tree.head[right_vertex]] {
            heavy_light_range_fold(tree, tree.position[tree.head[left_vertex]], tree.position[left_vertex] + 1, true, segment, Combine);
            left_aggregate = Combine(left_aggregate, segment);
            left_vertex = tree.parent[tree.head[left_vertex]];
        } else {
            heavy_light_range_fold(tree, tree.position[tree.head[right_vertex]], tree.position[right_vertex] + 1, false, segment, Combine);
            right_aggregate = Combine(segment, right_aggregate);
            right_vertex = tree.parent[tree.head[right_vertex]];
        }
    }
    if tree.depth[left_vertex] >= tree.depth[right_vertex] {
        heavy_light_range_fold(tree, tree.position[right_vertex], tree.position[left_vertex] + 1, true, segment, Combine);
        left_aggregate = Combine(left_aggregate, segment);
    } else {
        heavy_light_range_fold(tree, tree.position[left_vertex], tree.position[right_vertex] + 1, false, segment, Combine);
        right_aggregate = Combine(segment, right_aggregate);
    }
    result = Combine(left_aggregate, right_aggregate);
    return true;
}

fn heavy_light_subtree_fold<T, Combine: fn(T, T) -> T>(tree: HeavyLightTree<T>&, vertex: i64, result: T&) -> bool {
    if !heavy_light_valid(tree, vertex) { return false; }
    heavy_light_range_fold(tree, tree.position[vertex], tree.position[vertex] + tree.subtree_size[vertex], false, result, Combine);
    return true;
}

fn heavy_light_lca<T>(tree: HeavyLightTree<T>&, first: i64, second: i64) -> i64 {
    if !heavy_light_valid(tree, first) || !heavy_light_valid(tree, second) { return -1; }
    var left = first;
    var right = second;
    while tree.head[left] != tree.head[right] {
        if tree.depth[tree.head[left]] > tree.depth[tree.head[right]] { left = tree.parent[tree.head[left]]; }
        else { right = tree.parent[tree.head[right]]; }
    }
    if tree.depth[left] < tree.depth[right] { return left; }
    return right;
}

fn heavy_light_kth_ancestor<T>(tree: HeavyLightTree<T>&, vertex: i64, distance: i64) -> i64 {
    if !heavy_light_valid(tree, vertex) || distance < 0 || distance > tree.depth[vertex] { return -1; }
    var current = vertex;
    var remaining = distance;
    while remaining > 0 {
        let chain_distance = tree.depth[current] - tree.depth[tree.head[current]];
        if remaining <= chain_distance { return tree.vertex_at[tree.position[current] - remaining]; }
        remaining -= chain_distance + 1;
        current = tree.parent[tree.head[current]];
    }
    return current;
}

fn hld_hash_power(exponent: i64) -> i64 {
    var result = 1;
    for _ in exponent { result = (result * 37) % HLD_HASH_MODULUS; }
    return result;
}

struct HLDTestValue { code: i64, length: i64, sum: i64 }

fn hld_combine(left: HLDTestValue, right: HLDTestValue) -> HLDTestValue {
    return HLDTestValue {
        code: (left.code * hld_hash_power(right.length) + right.code) % HLD_HASH_MODULUS,
        length: left.length + right.length,
        sum: left.sum + right.sum,
    };
}

fn hld_expected_path(parent: i64[:], depth: i64[:], values: HLDTestValue[:], first: i64, second: i64) -> HLDTestValue {
    var left = HLDTestValue { code: 0, length: 0, sum: 0 };
    var right_nodes: i64[>..] = [];
    var a = first;
    var b = second;
    while depth[a] > depth[b] { left = hld_combine(left, values[a]); a = parent[a]; }
    while depth[b] > depth[a] { right_nodes.push(b); b = parent[b]; }
    while a != b {
        left = hld_combine(left, values[a]);
        right_nodes.push(b);
        a = parent[a];
        b = parent[b];
    }
    left = hld_combine(left, values[a]);
    var index = right_nodes.len;
    while index > 0 { index -= 1; left = hld_combine(left, values[right_nodes[index]]); }
    return left;
}

fn hld_expected_subtree_sum(parent: i64[:], values: HLDTestValue[:], root: i64, vertex: i64) -> i64 {
    var total = 0;
    for candidate in values.len {
        var current = candidate;
        while current != vertex && current != root { current = parent[current]; }
        if current == vertex { total += values[candidate].sum; }
    }
    return total;
}

fn main() {
    let edges: HeavyLightEdge[>..] = [
        HeavyLightEdge { from: 0, to: 1 }, HeavyLightEdge { from: 0, to: 2 },
        HeavyLightEdge { from: 1, to: 3 }, HeavyLightEdge { from: 1, to: 4 },
        HeavyLightEdge { from: 2, to: 5 }, HeavyLightEdge { from: 5, to: 6 },
    ];
    var values: HLDTestValue[>..] = [];
    for vertex in 7 { values.push(HLDTestValue { code: vertex + 1, length: 1, sum: vertex + 1 }); }
    var tree = HeavyLightTree<HLDTestValue> {};
    assert(heavy_light_init(tree, edges, values, 0, HLDTestValue { code: 0, length: 0, sum: 0 }, hld_combine));
    var path = HLDTestValue { code: 0, length: 0, sum: 0 };
    assert(heavy_light_path_fold(tree, 3, 6, path, hld_combine));
    let expected = HLDTestValue { code: 4 * hld_hash_power(5) + 2 * hld_hash_power(4) + 1 * hld_hash_power(3) + 3 * hld_hash_power(2) + 6 * 37 + 7, length: 6, sum: 23 };
    assert(path == expected);
    assert(heavy_light_path_fold(tree, 6, 3, path, hld_combine));
    assert(path.length == 6 && path.sum == 23 && path.code != expected.code);
    var subtree = HLDTestValue { code: 0, length: 0, sum: 0 };
    assert(heavy_light_subtree_fold(tree, 2, subtree, hld_combine) && subtree.sum == 16 && subtree.length == 3 && subtree.code == 4336);
    assert(heavy_light_lca(tree, 3, 6) == 0);
    assert(heavy_light_lca(tree, 6, 4) == 0);
    assert(heavy_light_kth_ancestor(tree, 6, 3) == 0);
    assert(heavy_light_kth_ancestor(tree, 6, 4) == -1);
    assert(heavy_light_set(tree, 5, HLDTestValue { code: 99, length: 1, sum: 50 }, hld_combine));
    assert(heavy_light_path_fold(tree, 3, 6, path, hld_combine) && path.sum == 67);
    assert(heavy_light_subtree_fold(tree, 2, subtree, hld_combine) && subtree.sum == 60 && subtree.length == 3 && subtree.code == 7777);
    assert(heavy_light_len(tree) == 7 && !heavy_light_set(tree, 7, values[0], hld_combine));

    var state = 19831204;
    for _ in 120 {
        state = (state * 1103515245 + 12345) & 2147483647;
        let vertex_count = state % 32 + 1;
        var random_edges: HeavyLightEdge[>..] = [];
        var parent: i64[>..] = [0];
        var depth: i64[>..] = [0];
        var random_values: HLDTestValue[>..] = [HLDTestValue { code: 1, length: 1, sum: 1 }];
        for vertex in vertex_count {
            if vertex == 0 { continue; }
            state = (state * 1103515245 + 12345) & 2147483647;
            let ancestor = state % vertex;
            parent.push(ancestor);
            depth.push(depth[ancestor] + 1);
            random_edges.push(HeavyLightEdge { from: vertex, to: ancestor });
            random_values.push(HLDTestValue { code: vertex + 1, length: 1, sum: vertex + 1 });
        }
        assert(heavy_light_init(tree, random_edges, random_values, 0, HLDTestValue { code: 0, length: 0, sum: 0 }, hld_combine));
        for step in 100 {
            if step % 17 == 0 {
                state = (state * 1103515245 + 12345) & 2147483647;
                let vertex = state % vertex_count;
                state = (state * 1103515245 + 12345) & 2147483647;
                random_values[vertex] = HLDTestValue { code: state % 997 + 1, length: 1, sum: state % 997 + 1 };
                assert(heavy_light_set(tree, vertex, random_values[vertex], hld_combine));
            }
            state = (state * 1103515245 + 12345) & 2147483647;
            let first = state % vertex_count;
            state = (state * 1103515245 + 12345) & 2147483647;
            let second = state % vertex_count;
            let want_path = hld_expected_path(parent, depth, random_values, first, second);
            assert(heavy_light_path_fold(tree, first, second, path, hld_combine) && path == want_path);
            var expected_lca = first;
            var left = first;
            var right = second;
            while depth[left] > depth[right] { left = parent[left]; }
            while depth[right] > depth[left] { right = parent[right]; }
            while left != right { left = parent[left]; right = parent[right]; }
            expected_lca = left;
            assert(heavy_light_lca(tree, first, second) == expected_lca);
            let want_subtree = hld_expected_subtree_sum(parent, random_values, 0, first);
            assert(heavy_light_subtree_fold(tree, first, subtree, hld_combine) && subtree.sum == want_subtree);
            let distance = state % (depth[first] + 1);
            var expected_kth = first;
            for _ in distance { expected_kth = parent[expected_kth]; }
            assert(heavy_light_kth_ancestor(tree, first, distance) == expected_kth);
        }
    }

    let bad_edges: HeavyLightEdge[>..] = [HeavyLightEdge { from: 0, to: 1 }, HeavyLightEdge { from: 0, to: 1 }];
    let before_length = heavy_light_len(tree);
    assert(!heavy_light_init(tree, bad_edges, values, 0, HLDTestValue { code: 0, length: 0, sum: 0 }, hld_combine));
    assert(heavy_light_len(tree) == before_length);
    print("Goose heavy-light tree: ok");
}
