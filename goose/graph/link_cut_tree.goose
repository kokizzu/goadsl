import std;

struct LinkCutNode<T> {
    left: i64,
    right: i64,
    parent: i64,
    value: T,
    forward: T,
    backward: T,
    reversed: bool,
}

root struct LinkCutTree<T> {
    length: i64 = 0,
    identity: T = default<T>(),
    nodes: LinkCutNode<T>[>..] = [],
}

fn link_cut_tree_init<T>(tree: LinkCutTree<T>&, values: T[:], identity: T) -> bool {
    tree.length = values.len;
    tree.identity = identity;
    tree.nodes = [];
    for value in values {
        tree.nodes.push(LinkCutNode<T> {
            left: -1, right: -1, parent: -1, value: value,
            forward: value, backward: value, reversed: false,
        });
    }
    return true;
}

fn link_cut_tree_len<T>(tree: LinkCutTree<T>&) -> i64 { return tree.length; }

fn link_cut_tree_valid<T>(tree: LinkCutTree<T>&, vertex: i64) -> bool {
    return vertex >= 0 && vertex < tree.length;
}

fn link_cut_tree_auxiliary_root<T>(tree: LinkCutTree<T>&, vertex: i64) -> bool {
    let parent = tree.nodes[vertex].parent;
    return parent < 0 || (tree.nodes[parent].left != vertex && tree.nodes[parent].right != vertex);
}

fn link_cut_tree_pull<T, Combine: fn(T, T) -> T>(tree: LinkCutTree<T>&, vertex: i64) {
    var left_forward = tree.identity;
    var right_forward = tree.identity;
    var left_backward = tree.identity;
    var right_backward = tree.identity;
    if tree.nodes[vertex].left >= 0 {
        left_forward = tree.nodes[tree.nodes[vertex].left].forward;
        left_backward = tree.nodes[tree.nodes[vertex].left].backward;
    }
    if tree.nodes[vertex].right >= 0 {
        right_forward = tree.nodes[tree.nodes[vertex].right].forward;
        right_backward = tree.nodes[tree.nodes[vertex].right].backward;
    }
    tree.nodes[vertex].forward = Combine(Combine(left_forward, tree.nodes[vertex].value), right_forward);
    tree.nodes[vertex].backward = Combine(Combine(right_backward, tree.nodes[vertex].value), left_backward);
}

fn link_cut_tree_apply_reverse<T>(tree: LinkCutTree<T>&, vertex: i64) {
    let previous_left = tree.nodes[vertex].left;
    tree.nodes[vertex].left = tree.nodes[vertex].right;
    tree.nodes[vertex].right = previous_left;
    let previous_forward = tree.nodes[vertex].forward;
    tree.nodes[vertex].forward = tree.nodes[vertex].backward;
    tree.nodes[vertex].backward = previous_forward;
    tree.nodes[vertex].reversed = !tree.nodes[vertex].reversed;
}

fn link_cut_tree_push<T>(tree: LinkCutTree<T>&, vertex: i64) {
    if !tree.nodes[vertex].reversed { return; }
    if tree.nodes[vertex].left >= 0 { link_cut_tree_apply_reverse(tree, tree.nodes[vertex].left); }
    if tree.nodes[vertex].right >= 0 { link_cut_tree_apply_reverse(tree, tree.nodes[vertex].right); }
    tree.nodes[vertex].reversed = false;
}

fn link_cut_tree_rotate<T, Combine: fn(T, T) -> T>(tree: LinkCutTree<T>&, vertex: i64) {
    let parent = tree.nodes[vertex].parent;
    let grandparent = tree.nodes[parent].parent;
    var direction = 0;
    if tree.nodes[parent].right == vertex { direction = 1; }
    var middle = tree.nodes[vertex].left;
    if direction == 0 { middle = tree.nodes[vertex].right; }
    if !link_cut_tree_auxiliary_root(tree, parent) {
        if tree.nodes[grandparent].left == parent { tree.nodes[grandparent].left = vertex; }
        else { tree.nodes[grandparent].right = vertex; }
    }
    tree.nodes[vertex].parent = grandparent;
    if direction == 0 {
        tree.nodes[vertex].right = parent;
        tree.nodes[parent].left = middle;
    } else {
        tree.nodes[vertex].left = parent;
        tree.nodes[parent].right = middle;
    }
    tree.nodes[parent].parent = vertex;
    if middle >= 0 { tree.nodes[middle].parent = parent; }
    link_cut_tree_pull(tree, parent, Combine);
    link_cut_tree_pull(tree, vertex, Combine);
}

fn link_cut_tree_splay<T, Combine: fn(T, T) -> T>(tree: LinkCutTree<T>&, vertex: i64) {
    var ancestors: i64[>..] = [vertex];
    var current = vertex;
    while !link_cut_tree_auxiliary_root(tree, current) {
        current = tree.nodes[current].parent;
        ancestors.push(current);
    }
    var index = ancestors.len;
    while index > 0 {
        index -= 1;
        link_cut_tree_push(tree, ancestors[index]);
    }
    while !link_cut_tree_auxiliary_root(tree, vertex) {
        let parent = tree.nodes[vertex].parent;
        if !link_cut_tree_auxiliary_root(tree, parent) {
            let grandparent = tree.nodes[parent].parent;
            let zig_zig = (tree.nodes[parent].left == vertex) == (tree.nodes[grandparent].left == parent);
            if zig_zig { link_cut_tree_rotate(tree, parent, Combine); }
            else { link_cut_tree_rotate(tree, vertex, Combine); }
        }
        link_cut_tree_rotate(tree, vertex, Combine);
    }
}

fn link_cut_tree_access<T, Combine: fn(T, T) -> T>(tree: LinkCutTree<T>&, vertex: i64) {
    var last = -1;
    var current = vertex;
    while current >= 0 {
        link_cut_tree_splay(tree, current, Combine);
        tree.nodes[current].right = last;
        if last >= 0 { tree.nodes[last].parent = current; }
        link_cut_tree_pull(tree, current, Combine);
        last = current;
        current = tree.nodes[current].parent;
    }
    link_cut_tree_splay(tree, vertex, Combine);
}

fn link_cut_tree_make_root<T, Combine: fn(T, T) -> T>(tree: LinkCutTree<T>&, vertex: i64) {
    link_cut_tree_access(tree, vertex, Combine);
    link_cut_tree_apply_reverse(tree, vertex);
}

fn link_cut_tree_find_root<T, Combine: fn(T, T) -> T>(tree: LinkCutTree<T>&, vertex: i64) -> i64 {
    link_cut_tree_access(tree, vertex, Combine);
    link_cut_tree_push(tree, vertex);
    var root = vertex;
    while tree.nodes[root].left >= 0 {
        root = tree.nodes[root].left;
        link_cut_tree_push(tree, root);
    }
    link_cut_tree_splay(tree, root, Combine);
    return root;
}

fn link_cut_tree_link<T, Combine: fn(T, T) -> T>(tree: LinkCutTree<T>&, first: i64, second: i64) -> bool {
    if !link_cut_tree_valid(tree, first) || !link_cut_tree_valid(tree, second) || first == second { return false; }
    link_cut_tree_make_root(tree, first, Combine);
    if link_cut_tree_find_root(tree, second, Combine) == first { return false; }
    tree.nodes[first].parent = second;
    return true;
}

fn link_cut_tree_cut<T, Combine: fn(T, T) -> T>(tree: LinkCutTree<T>&, first: i64, second: i64) -> bool {
    if !link_cut_tree_valid(tree, first) || !link_cut_tree_valid(tree, second) || first == second { return false; }
    link_cut_tree_make_root(tree, first, Combine);
    link_cut_tree_access(tree, second, Combine);
    link_cut_tree_push(tree, second);
    if tree.nodes[second].left != first { return false; }
    link_cut_tree_push(tree, first);
    if tree.nodes[first].right >= 0 { return false; }
    tree.nodes[second].left = -1;
    tree.nodes[first].parent = -1;
    link_cut_tree_pull(tree, second, Combine);
    return true;
}

fn link_cut_tree_connected<T, Combine: fn(T, T) -> T>(tree: LinkCutTree<T>&, first: i64, second: i64) -> bool {
    if !link_cut_tree_valid(tree, first) || !link_cut_tree_valid(tree, second) { return false; }
    if first == second { return true; }
    link_cut_tree_make_root(tree, first, Combine);
    return link_cut_tree_find_root(tree, second, Combine) == first;
}

fn link_cut_tree_set_value<T, Combine: fn(T, T) -> T>(tree: LinkCutTree<T>&, vertex: i64, value: T) -> bool {
    if !link_cut_tree_valid(tree, vertex) { return false; }
    link_cut_tree_access(tree, vertex, Combine);
    tree.nodes[vertex].value = value;
    link_cut_tree_pull(tree, vertex, Combine);
    return true;
}

fn link_cut_tree_value<T, Combine: fn(T, T) -> T>(tree: LinkCutTree<T>&, vertex: i64, value: T&) -> bool {
    if !link_cut_tree_valid(tree, vertex) { return false; }
    link_cut_tree_access(tree, vertex, Combine);
    value = tree.nodes[vertex].value;
    return true;
}

fn link_cut_tree_path_fold<T, Combine: fn(T, T) -> T>(tree: LinkCutTree<T>&, first: i64, second: i64, result: T&) -> bool {
    if !link_cut_tree_valid(tree, first) || !link_cut_tree_valid(tree, second) { return false; }
    link_cut_tree_make_root(tree, first, Combine);
    if link_cut_tree_find_root(tree, second, Combine) != first { return false; }
    link_cut_tree_access(tree, second, Combine);
    result = tree.nodes[second].forward;
    return true;
}

struct PathToken { code: i64, length: i64 }
fn link_cut_concat(left: PathToken, right: PathToken) -> PathToken {
    var scale = 1;
    for _ in right.length { scale *= 10; }
    return PathToken { code: left.code * scale + right.code, length: left.length + right.length };
}

fn main() {
    let values: PathToken[>..] = [
        PathToken { code: 1, length: 1 }, PathToken { code: 2, length: 1 },
        PathToken { code: 3, length: 1 }, PathToken { code: 4, length: 1 },
    ];
    var tree = LinkCutTree<PathToken> {};
    assert(link_cut_tree_init(tree, values, PathToken { code: 0, length: 0 }));
    assert(link_cut_tree_link(tree, 0, 1, link_cut_concat));
    assert(link_cut_tree_link(tree, 1, 2, link_cut_concat));
    assert(link_cut_tree_link(tree, 2, 3, link_cut_concat));
    assert(!link_cut_tree_link(tree, 0, 3, link_cut_concat));
    var path = PathToken { code: 0, length: 0 };
    assert(link_cut_tree_path_fold(tree, 0, 3, path, link_cut_concat) && path.code == 1234 && path.length == 4);
    assert(link_cut_tree_path_fold(tree, 3, 0, path, link_cut_concat) && path.code == 4321 && path.length == 4);
    assert(link_cut_tree_set_value(tree, 1, PathToken { code: 9, length: 1 }, link_cut_concat));
    assert(link_cut_tree_path_fold(tree, 0, 2, path, link_cut_concat) && path.code == 193 && path.length == 3);
    assert(!link_cut_tree_cut(tree, 0, 2, link_cut_concat));
    assert(link_cut_tree_cut(tree, 1, 2, link_cut_concat));
    assert(!link_cut_tree_connected(tree, 0, 3, link_cut_concat));
    assert(!link_cut_tree_path_fold(tree, 0, 3, path, link_cut_concat));
    assert(link_cut_tree_link(tree, 0, 3, link_cut_concat));
    assert(link_cut_tree_path_fold(tree, 1, 3, path, link_cut_concat) && path.code == 914 && path.length == 3);
    assert(link_cut_tree_len(tree) == 4);
    print("Goose generic link-cut tree: ok");
}
