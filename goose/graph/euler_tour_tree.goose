import std;

const EULER_TOUR_TREE_DEFAULT_SEED: u64 = 11400714819323198485;

struct EulerTourNode {
    left: i64,
    right: i64,
    parent: i64,
    priority: u64,
    size: i64,
    vertices: i64,
    is_vertex: bool,
}

struct EulerTourEdge {
    from: i64,
    to: i64,
    forward: i64,
    backward: i64,
    active: bool,
}

root struct EulerTourTree {
    length: i64 = 0,
    state: u64 = 0,
    markers: i64[>..] = [],
    nodes: EulerTourNode[>..] = [],
    free_nodes: i64[>..] = [],
    edges: EulerTourEdge[>..] = [],
}

fn euler_tour_tree_next_priority(tree: EulerTourTree&) -> u64 {
    var state = tree.state;
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    tree.state = state;
    return state;
}

fn euler_tour_tree_new_node(tree: EulerTourTree&, is_vertex: bool) -> i64 {
    var vertices: i64 = 0;
    if is_vertex { vertices = 1; }
    let node = EulerTourNode {
        left: -1, right: -1, parent: -1,
        priority: euler_tour_tree_next_priority(tree),
        size: 1, vertices: vertices, is_vertex: is_vertex,
    };
    if tree.free_nodes.len > 0 {
        let index = tree.free_nodes.pop();
        tree.nodes[index] = node;
        return index;
    }
    tree.nodes.push(node);
    return tree.nodes.len - 1;
}

fn euler_tour_tree_release_node(tree: EulerTourTree&, node: i64) {
    tree.nodes[node] = EulerTourNode {
        left: -1, right: -1, parent: -1, priority: 0,
        size: 0, vertices: 0, is_vertex: false,
    };
    tree.free_nodes.push(node);
}

fn euler_tour_tree_node_size(tree: EulerTourTree&, node: i64) -> i64 {
    if node < 0 { return 0; }
    return tree.nodes[node].size;
}

fn euler_tour_tree_node_vertices(tree: EulerTourTree&, node: i64) -> i64 {
    if node < 0 { return 0; }
    return tree.nodes[node].vertices;
}

fn euler_tour_tree_pull(tree: EulerTourTree&, node: i64) {
    tree.nodes[node].size = 1 + euler_tour_tree_node_size(tree, tree.nodes[node].left) + euler_tour_tree_node_size(tree, tree.nodes[node].right);
    tree.nodes[node].vertices = euler_tour_tree_node_vertices(tree, tree.nodes[node].left) + euler_tour_tree_node_vertices(tree, tree.nodes[node].right);
    if tree.nodes[node].is_vertex { tree.nodes[node].vertices += 1; }
}

recursive fn euler_tour_tree_split(tree: EulerTourTree&, root: i64, count: i64, left_result: i64&, right_result: i64&) {
    if root < 0 { left_result = -1; right_result = -1; return; }
    let left_child = tree.nodes[root].left;
    let left_size = euler_tour_tree_node_size(tree, left_child);
    if count <= left_size {
        var child_left: i64 = -1;
        var child_right: i64 = -1;
        euler_tour_tree_split(tree, left_child, count, child_left, child_right);
        tree.nodes[root].left = child_right;
        if child_right >= 0 { tree.nodes[child_right].parent = root; }
        euler_tour_tree_pull(tree, root);
        tree.nodes[root].parent = -1;
        if child_left >= 0 { tree.nodes[child_left].parent = -1; }
        left_result = child_left;
        right_result = root;
        return;
    }
    var child_left: i64 = -1;
    var child_right: i64 = -1;
    euler_tour_tree_split(tree, tree.nodes[root].right, count - left_size - 1, child_left, child_right);
    tree.nodes[root].right = child_left;
    if child_left >= 0 { tree.nodes[child_left].parent = root; }
    euler_tour_tree_pull(tree, root);
    tree.nodes[root].parent = -1;
    if child_right >= 0 { tree.nodes[child_right].parent = -1; }
    left_result = root;
    right_result = child_right;
}

recursive fn euler_tour_tree_merge(tree: EulerTourTree&, left: i64, right: i64) -> i64 {
    if left < 0 {
        if right >= 0 { tree.nodes[right].parent = -1; }
        return right;
    }
    if right < 0 { tree.nodes[left].parent = -1; return left; }
    if tree.nodes[left].priority >= tree.nodes[right].priority {
        let child = euler_tour_tree_merge(tree, tree.nodes[left].right, right);
        tree.nodes[left].right = child;
        if child >= 0 { tree.nodes[child].parent = left; }
        euler_tour_tree_pull(tree, left);
        tree.nodes[left].parent = -1;
        return left;
    }
    let child = euler_tour_tree_merge(tree, left, tree.nodes[right].left);
    tree.nodes[right].left = child;
    if child >= 0 { tree.nodes[child].parent = right; }
    euler_tour_tree_pull(tree, right);
    tree.nodes[right].parent = -1;
    return right;
}

fn euler_tour_tree_root(tree: EulerTourTree&, node_start: i64) -> i64 {
    var node = node_start;
    while tree.nodes[node].parent >= 0 { node = tree.nodes[node].parent; }
    return node;
}

fn euler_tour_tree_index(tree: EulerTourTree&, node_start: i64) -> i64 {
    var node = node_start;
    var index = euler_tour_tree_node_size(tree, tree.nodes[node].left);
    while tree.nodes[node].parent >= 0 {
        let parent = tree.nodes[node].parent;
        if tree.nodes[parent].right == node {
            index += euler_tour_tree_node_size(tree, tree.nodes[parent].left) + 1;
        }
        node = parent;
    }
    return index;
}

fn euler_tour_tree_reroot(tree: EulerTourTree&, node: i64) -> i64 {
    let root = euler_tour_tree_root(tree, node);
    var left: i64 = -1;
    var right: i64 = -1;
    euler_tour_tree_split(tree, root, euler_tour_tree_index(tree, node), left, right);
    return euler_tour_tree_merge(tree, right, left);
}

fn euler_tour_tree_init(tree: EulerTourTree&, vertex_count: i64) -> bool {
    if vertex_count < 0 { return false; }
    tree.length = vertex_count;
    tree.state = EULER_TOUR_TREE_DEFAULT_SEED;
    tree.markers = [];
    tree.nodes = [];
    tree.free_nodes = [];
    tree.edges = [];
    for vertex in vertex_count {
        tree.markers.push(euler_tour_tree_new_node(tree, true));
        tree.edges.push(EulerTourEdge { from: -1, to: -1, forward: -1, backward: -1, active: false });
    }
    return true;
}

fn euler_tour_tree_len(tree: EulerTourTree&) -> i64 { return tree.length; }

fn euler_tour_tree_link(tree: EulerTourTree&, first: i64, second: i64, edge_id: i64) -> bool {
    if first < 0 || first >= tree.length || second < 0 || second >= tree.length || first == second ||
        edge_id < 0 || edge_id >= tree.length || tree.edges[edge_id].active { return false; }
    if euler_tour_tree_root(tree, tree.markers[first]) == euler_tour_tree_root(tree, tree.markers[second]) { return false; }
    let first_tour = euler_tour_tree_reroot(tree, tree.markers[first]);
    let second_tour = euler_tour_tree_reroot(tree, tree.markers[second]);
    let forward = euler_tour_tree_new_node(tree, false);
    let backward = euler_tour_tree_new_node(tree, false);
    var root = euler_tour_tree_merge(tree, first_tour, forward);
    root = euler_tour_tree_merge(tree, root, second_tour);
    euler_tour_tree_merge(tree, root, backward);
    tree.edges[edge_id] = EulerTourEdge { from: first, to: second, forward: forward, backward: backward, active: true };
    return true;
}

fn euler_tour_tree_cut(tree: EulerTourTree&, edge_id: i64) -> bool {
    if edge_id < 0 || edge_id >= tree.length || !tree.edges[edge_id].active { return false; }
    let edge = tree.edges[edge_id];
    let root = euler_tour_tree_reroot(tree, edge.forward);
    let backward_index = euler_tour_tree_index(tree, edge.backward);
    if backward_index <= 0 { return false; }
    var forward_marker: i64 = -1;
    var remainder: i64 = -1;
    euler_tour_tree_split(tree, root, 1, forward_marker, remainder);
    var first_tour: i64 = -1;
    var after_backward: i64 = -1;
    euler_tour_tree_split(tree, remainder, backward_index - 1, first_tour, after_backward);
    var backward_marker: i64 = -1;
    var second_tour: i64 = -1;
    euler_tour_tree_split(tree, after_backward, 1, backward_marker, second_tour);
    euler_tour_tree_release_node(tree, edge.forward);
    euler_tour_tree_release_node(tree, edge.backward);
    tree.edges[edge_id] = EulerTourEdge { from: -1, to: -1, forward: -1, backward: -1, active: false };
    return true;
}

fn euler_tour_tree_connected(tree: EulerTourTree&, first: i64, second: i64) -> bool {
    if first < 0 || first >= tree.length || second < 0 || second >= tree.length { return false; }
    return euler_tour_tree_root(tree, tree.markers[first]) == euler_tour_tree_root(tree, tree.markers[second]);
}

fn euler_tour_tree_component_size(tree: EulerTourTree&, vertex: i64, result: i64&) -> bool {
    if vertex < 0 || vertex >= tree.length { return false; }
    let root = euler_tour_tree_root(tree, tree.markers[vertex]);
    result = tree.nodes[root].vertices;
    return true;
}

fn euler_tour_tree_naive_connected(vertex_count: i64, adjacency: bool[:], source: i64, target: i64) -> bool {
    var seen: bool[>..] = [];
    var queue: i64[>..] = [];
    for _ in vertex_count { seen.push(false); }
    seen[source] = true;
    queue.push(source);
    var head = 0;
    while head < queue.len {
        let vertex = queue[head];
        head += 1;
        for neighbor in vertex_count {
            if adjacency[vertex * vertex_count + neighbor] && !seen[neighbor] {
                seen[neighbor] = true;
                queue.push(neighbor);
            }
        }
    }
    return seen[target];
}

fn euler_tour_tree_naive_component_size(vertex_count: i64, adjacency: bool[:], source: i64) -> i64 {
    var seen: bool[>..] = [];
    var queue: i64[>..] = [];
    for _ in vertex_count { seen.push(false); }
    seen[source] = true;
    queue.push(source);
    var head = 0;
    while head < queue.len {
        let vertex = queue[head];
        head += 1;
        for neighbor in vertex_count {
            if adjacency[vertex * vertex_count + neighbor] && !seen[neighbor] {
                seen[neighbor] = true;
                queue.push(neighbor);
            }
        }
    }
    return queue.len;
}

fn euler_tour_tree_random(state: u64&) -> u64 {
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return state;
}

fn main() {
    var tree = EulerTourTree {};
    assert(euler_tour_tree_init(tree, 5) && euler_tour_tree_len(tree) == 5);
    assert(euler_tour_tree_link(tree, 0, 1, 0));
    assert(euler_tour_tree_link(tree, 1, 2, 1));
    assert(euler_tour_tree_link(tree, 3, 4, 2));
    assert(euler_tour_tree_connected(tree, 0, 2) && !euler_tour_tree_connected(tree, 0, 3));
    var size = 0;
    assert(euler_tour_tree_component_size(tree, 1, size) && size == 3);
    assert(!euler_tour_tree_link(tree, 0, 2, 3) && !euler_tour_tree_link(tree, 0, 1, 3));
    assert(!euler_tour_tree_link(tree, 4, 4, 3) && !euler_tour_tree_link(tree, 2, 3, 2));
    assert(euler_tour_tree_cut(tree, 0) && !euler_tour_tree_cut(tree, 0));
    assert(!euler_tour_tree_connected(tree, 0, 2));
    assert(euler_tour_tree_component_size(tree, 2, size) && size == 2);
    assert(euler_tour_tree_link(tree, 0, 3, 0) && euler_tour_tree_connected(tree, 0, 4));
    assert(euler_tour_tree_component_size(tree, 3, size) && size == 3);

    var invalid_tree = EulerTourTree {};
    assert(!euler_tour_tree_init(invalid_tree, -1));
    assert(euler_tour_tree_init(invalid_tree, 2));
    assert(!euler_tour_tree_link(invalid_tree, -1, 1, 0));
    assert(!euler_tour_tree_link(invalid_tree, 0, 2, 0));
    assert(!euler_tour_tree_link(invalid_tree, 0, 1, -1));
    assert(!euler_tour_tree_link(invalid_tree, 0, 1, 2));
    assert(!euler_tour_tree_cut(invalid_tree, -1));
    assert(!euler_tour_tree_connected(invalid_tree, -1, 0));
    assert(!euler_tour_tree_component_size(invalid_tree, -1, size));

    let vertex_count: i64 = 24;
    var randomized = EulerTourTree {};
    assert(euler_tour_tree_init(randomized, vertex_count));
    var adjacency: bool[>..] = [];
    for _ in vertex_count * vertex_count { adjacency.push(false); }
    var state: u64 = 0x123456789abcdef;
    for step in 1500 {
        let first = (euler_tour_tree_random(state) % (vertex_count as u64)) as i64;
        let second = (euler_tour_tree_random(state) % (vertex_count as u64)) as i64;
        let edge_id = (euler_tour_tree_random(state) % (vertex_count as u64)) as i64;
        let operation = euler_tour_tree_random(state) % 4;
        if operation == 0 {
            let occupied = randomized.edges[edge_id].active;
            let connected = euler_tour_tree_naive_connected(vertex_count, adjacency, first, second);
            let expected = first != second && !occupied && !connected;
            let actual = euler_tour_tree_link(randomized, first, second, edge_id);
            assert(actual == expected);
            if expected {
                adjacency[first * vertex_count + second] = true;
                adjacency[second * vertex_count + first] = true;
            }
        } else if operation == 1 {
            let expected = randomized.edges[edge_id].active;
            let edge = randomized.edges[edge_id];
            let actual = euler_tour_tree_cut(randomized, edge_id);
            assert(actual == expected);
            if expected {
                adjacency[edge.from * vertex_count + edge.to] = false;
                adjacency[edge.to * vertex_count + edge.from] = false;
            }
        } else {
            assert(euler_tour_tree_connected(randomized, first, second) ==
                euler_tour_tree_naive_connected(vertex_count, adjacency, first, second));
        }
        for _ in 4 {
            let vertex = (euler_tour_tree_random(state) % (vertex_count as u64)) as i64;
            assert(euler_tour_tree_component_size(randomized, vertex, size));
            assert(size == euler_tour_tree_naive_component_size(vertex_count, adjacency, vertex));
        }
    }
    print("Goose Euler-tour tree links, cuts, connectivity, and component sizes: ok");
}
