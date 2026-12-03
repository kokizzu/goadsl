import std;

const RB_RED: i64 = 0;
const RB_BLACK: i64 = 1;
const RB_FREE: i64 = 2;

struct RBNode<K, V> { key: K, value: V, left: i64, right: i64, parent: i64, color: i64, free_next: i64 }
struct RedBlackTree<K, V> { root: i64, length: i64, free_head: i64, nodes: RBNode<K, V>[>..] }

fn rb_alloc<K, V>(tree: RedBlackTree<K, V>&, key: K, value: V, parent: i64) -> i64 {
    var index = -1;
    if tree.free_head >= 0 {
        index = tree.free_head;
        tree.free_head = tree.nodes[index].free_next;
    } else {
        tree.nodes.push(default<RBNode<K, V>>());
        index = tree.nodes.len - 1;
    }
    tree.nodes[index] = RBNode<K, V> { key: key, value: value, left: -1, right: -1, parent: parent, color: RB_RED, free_next: -1 };
    return index;
}

fn rb_free<K, V>(tree: RedBlackTree<K, V>&, index: i64) {
    tree.nodes[index].key = default<K>();
    tree.nodes[index].value = default<V>();
    tree.nodes[index].left = -1;
    tree.nodes[index].right = -1;
    tree.nodes[index].parent = -1;
    tree.nodes[index].color = RB_FREE;
    tree.nodes[index].free_next = tree.free_head;
    tree.free_head = index;
}

fn rb_color<K, V>(tree: RedBlackTree<K, V>&, node: i64) -> i64 {
    if node < 0 { return RB_BLACK; }
    return tree.nodes[node].color;
}

fn rb_set_color<K, V>(tree: RedBlackTree<K, V>&, node: i64, color: i64) {
    if node >= 0 { tree.nodes[node].color = color; }
}

fn rb_find<K, V, F: fn(K, K) -> bool>(tree: RedBlackTree<K, V>&, key: K) -> i64 {
    var node = tree.root;
    while node >= 0 {
        if F(key, tree.nodes[node].key) { node = tree.nodes[node].left; }
        else if F(tree.nodes[node].key, key) { node = tree.nodes[node].right; }
        else { return node; }
    }
    return -1;
}

fn rb_rotate_left<K, V>(tree: RedBlackTree<K, V>&, root: i64) {
    let pivot = tree.nodes[root].right;
    let middle = tree.nodes[pivot].left;
    tree.nodes[root].right = middle;
    if middle >= 0 { tree.nodes[middle].parent = root; }
    let parent = tree.nodes[root].parent;
    tree.nodes[pivot].parent = parent;
    if parent < 0 { tree.root = pivot; }
    else if tree.nodes[parent].left == root { tree.nodes[parent].left = pivot; }
    else { tree.nodes[parent].right = pivot; }
    tree.nodes[pivot].left = root;
    tree.nodes[root].parent = pivot;
}

fn rb_rotate_right<K, V>(tree: RedBlackTree<K, V>&, root: i64) {
    let pivot = tree.nodes[root].left;
    let middle = tree.nodes[pivot].right;
    tree.nodes[root].left = middle;
    if middle >= 0 { tree.nodes[middle].parent = root; }
    let parent = tree.nodes[root].parent;
    tree.nodes[pivot].parent = parent;
    if parent < 0 { tree.root = pivot; }
    else if tree.nodes[parent].right == root { tree.nodes[parent].right = pivot; }
    else { tree.nodes[parent].left = pivot; }
    tree.nodes[pivot].right = root;
    tree.nodes[root].parent = pivot;
}

fn rb_fix_after_insert<K, V>(tree: RedBlackTree<K, V>&, inserted: i64) {
    var node = inserted;
    while node != tree.root && rb_color(tree, tree.nodes[node].parent) == RB_RED {
        let parent = tree.nodes[node].parent;
        let grandparent = tree.nodes[parent].parent;
        if parent == tree.nodes[grandparent].left {
            let uncle = tree.nodes[grandparent].right;
            if rb_color(tree, uncle) == RB_RED {
                rb_set_color(tree, parent, RB_BLACK);
                rb_set_color(tree, uncle, RB_BLACK);
                rb_set_color(tree, grandparent, RB_RED);
                node = grandparent;
            } else {
                if node == tree.nodes[parent].right {
                    node = parent;
                    rb_rotate_left(tree, node);
                }
                let next_parent = tree.nodes[node].parent;
                let next_grandparent = tree.nodes[next_parent].parent;
                rb_set_color(tree, next_parent, RB_BLACK);
                rb_set_color(tree, next_grandparent, RB_RED);
                rb_rotate_right(tree, next_grandparent);
            }
        } else {
            let uncle = tree.nodes[grandparent].left;
            if rb_color(tree, uncle) == RB_RED {
                rb_set_color(tree, parent, RB_BLACK);
                rb_set_color(tree, uncle, RB_BLACK);
                rb_set_color(tree, grandparent, RB_RED);
                node = grandparent;
            } else {
                if node == tree.nodes[parent].left {
                    node = parent;
                    rb_rotate_right(tree, node);
                }
                let next_parent = tree.nodes[node].parent;
                let next_grandparent = tree.nodes[next_parent].parent;
                rb_set_color(tree, next_parent, RB_BLACK);
                rb_set_color(tree, next_grandparent, RB_RED);
                rb_rotate_left(tree, next_grandparent);
            }
        }
    }
    rb_set_color(tree, tree.root, RB_BLACK);
}

fn rb_set<K, V, F: fn(K, K) -> bool>(tree: RedBlackTree<K, V>&, key: K, value: V) -> bool {
    var parent = -1;
    var node = tree.root;
    while node >= 0 {
        parent = node;
        if F(key, tree.nodes[node].key) { node = tree.nodes[node].left; }
        else if F(tree.nodes[node].key, key) { node = tree.nodes[node].right; }
        else {
            tree.nodes[node].value = value;
            return true;
        }
    }
    let added = rb_alloc(tree, key, value, parent);
    if parent < 0 { tree.root = added; }
    else if F(key, tree.nodes[parent].key) { tree.nodes[parent].left = added; }
    else { tree.nodes[parent].right = added; }
    rb_fix_after_insert(tree, added);
    tree.length += 1;
    return false;
}

fn rb_get<K, V, F: fn(K, K) -> bool>(tree: RedBlackTree<K, V>&, key: K, value: V&) -> bool {
    let node = rb_find(tree, key, F);
    if node < 0 { return false; }
    value = tree.nodes[node].value;
    return true;
}

fn rb_transplant<K, V>(tree: RedBlackTree<K, V>&, old: i64, replacement: i64) {
    let parent = tree.nodes[old].parent;
    if parent < 0 { tree.root = replacement; }
    else if tree.nodes[parent].left == old { tree.nodes[parent].left = replacement; }
    else { tree.nodes[parent].right = replacement; }
    if replacement >= 0 { tree.nodes[replacement].parent = parent; }
}

fn rb_minimum<K, V>(tree: RedBlackTree<K, V>&, start: i64) -> i64 {
    var node = start;
    while tree.nodes[node].left >= 0 { node = tree.nodes[node].left; }
    return node;
}

fn rb_left<K, V>(tree: RedBlackTree<K, V>&, node: i64) -> i64 {
    if node < 0 { return -1; }
    return tree.nodes[node].left;
}

fn rb_right<K, V>(tree: RedBlackTree<K, V>&, node: i64) -> i64 {
    if node < 0 { return -1; }
    return tree.nodes[node].right;
}

fn rb_fix_after_delete<K, V>(tree: RedBlackTree<K, V>&, deleted: i64, deleted_parent: i64) {
    var node = deleted;
    var parent = deleted_parent;
    while node != tree.root && rb_color(tree, node) == RB_BLACK {
        if parent < 0 { break; }
        if node == tree.nodes[parent].left {
            var sibling = tree.nodes[parent].right;
            if rb_color(tree, sibling) == RB_RED {
                rb_set_color(tree, sibling, RB_BLACK);
                rb_set_color(tree, parent, RB_RED);
                rb_rotate_left(tree, parent);
                sibling = tree.nodes[parent].right;
            }
            if rb_color(tree, rb_left(tree, sibling)) == RB_BLACK && rb_color(tree, rb_right(tree, sibling)) == RB_BLACK {
                rb_set_color(tree, sibling, RB_RED);
                node = parent;
                parent = tree.nodes[node].parent;
            } else {
                if rb_color(tree, rb_right(tree, sibling)) == RB_BLACK {
                    rb_set_color(tree, rb_left(tree, sibling), RB_BLACK);
                    rb_set_color(tree, sibling, RB_RED);
                    rb_rotate_right(tree, sibling);
                    sibling = tree.nodes[parent].right;
                }
                rb_set_color(tree, sibling, rb_color(tree, parent));
                rb_set_color(tree, parent, RB_BLACK);
                rb_set_color(tree, rb_right(tree, sibling), RB_BLACK);
                rb_rotate_left(tree, parent);
                node = tree.root;
                parent = -1;
            }
        } else {
            var sibling = tree.nodes[parent].left;
            if rb_color(tree, sibling) == RB_RED {
                rb_set_color(tree, sibling, RB_BLACK);
                rb_set_color(tree, parent, RB_RED);
                rb_rotate_right(tree, parent);
                sibling = tree.nodes[parent].left;
            }
            if rb_color(tree, rb_right(tree, sibling)) == RB_BLACK && rb_color(tree, rb_left(tree, sibling)) == RB_BLACK {
                rb_set_color(tree, sibling, RB_RED);
                node = parent;
                parent = tree.nodes[node].parent;
            } else {
                if rb_color(tree, rb_left(tree, sibling)) == RB_BLACK {
                    rb_set_color(tree, rb_right(tree, sibling), RB_BLACK);
                    rb_set_color(tree, sibling, RB_RED);
                    rb_rotate_left(tree, sibling);
                    sibling = tree.nodes[parent].left;
                }
                rb_set_color(tree, sibling, rb_color(tree, parent));
                rb_set_color(tree, parent, RB_BLACK);
                rb_set_color(tree, rb_left(tree, sibling), RB_BLACK);
                rb_rotate_right(tree, parent);
                node = tree.root;
                parent = -1;
            }
        }
    }
    rb_set_color(tree, node, RB_BLACK);
}

fn rb_delete<K, V, F: fn(K, K) -> bool>(tree: RedBlackTree<K, V>&, key: K) -> bool {
    let node = rb_find(tree, key, F);
    if node < 0 { return false; }
    var removed = node;
    var removed_color = tree.nodes[removed].color;
    var fix_node = -1;
    var fix_parent = -1;
    if tree.nodes[node].left < 0 {
        fix_node = tree.nodes[node].right;
        fix_parent = tree.nodes[node].parent;
        rb_transplant(tree, node, tree.nodes[node].right);
        if fix_node >= 0 { fix_parent = tree.nodes[fix_node].parent; }
    } else if tree.nodes[node].right < 0 {
        fix_node = tree.nodes[node].left;
        fix_parent = tree.nodes[node].parent;
        rb_transplant(tree, node, tree.nodes[node].left);
        if fix_node >= 0 { fix_parent = tree.nodes[fix_node].parent; }
    } else {
        removed = rb_minimum(tree, tree.nodes[node].right);
        removed_color = tree.nodes[removed].color;
        fix_node = tree.nodes[removed].right;
        if tree.nodes[removed].parent == node {
            fix_parent = removed;
            if fix_node >= 0 { tree.nodes[fix_node].parent = removed; }
        } else {
            fix_parent = tree.nodes[removed].parent;
            rb_transplant(tree, removed, tree.nodes[removed].right);
            tree.nodes[removed].right = tree.nodes[node].right;
            tree.nodes[tree.nodes[removed].right].parent = removed;
        }
        rb_transplant(tree, node, removed);
        tree.nodes[removed].left = tree.nodes[node].left;
        tree.nodes[tree.nodes[removed].left].parent = removed;
        tree.nodes[removed].color = tree.nodes[node].color;
    }
    if removed_color == RB_BLACK { rb_fix_after_delete(tree, fix_node, fix_parent); }
    rb_free(tree, node);
    tree.length -= 1;
    return true;
}

fn rb_keys<K, V>(tree: RedBlackTree<K, V>&) -> K[>..] {
    var keys: K[>..] = [];
    var stack: i64[>..] = [];
    var node = tree.root;
    while node >= 0 || stack.len > 0 {
        while node >= 0 { stack.push(node); node = tree.nodes[node].left; }
        node = stack.pop();
        keys.push(tree.nodes[node].key);
        node = tree.nodes[node].right;
    }
    return keys;
}

recursive fn rb_check_node<K, V, F: fn(K, K) -> bool>(tree: RedBlackTree<K, V>&, node: i64, parent: i64, min_key: K, has_min: bool, max_key: K, has_max: bool) -> i64 {
    if node < 0 { return 1; }
    assert(tree.nodes[node].parent == parent);
    if has_min { assert(F(min_key, tree.nodes[node].key)); }
    if has_max { assert(F(tree.nodes[node].key, max_key)); }
    if tree.nodes[node].color == RB_RED {
        assert(rb_color(tree, tree.nodes[node].left) == RB_BLACK);
        assert(rb_color(tree, tree.nodes[node].right) == RB_BLACK);
    }
    let left_height = rb_check_node(tree, tree.nodes[node].left, node, min_key, has_min, tree.nodes[node].key, true, F);
    let right_height = rb_check_node(tree, tree.nodes[node].right, node, tree.nodes[node].key, true, max_key, has_max, F);
    assert(left_height == right_height);
    if tree.nodes[node].color == RB_BLACK { return left_height + 1; }
    return left_height;
}

fn rb_verify<K, V, F: fn(K, K) -> bool>(tree: RedBlackTree<K, V>&) {
    if tree.root < 0 { assert(tree.length == 0); }
    else {
        assert(tree.nodes[tree.root].parent == -1 && tree.nodes[tree.root].color == RB_BLACK);
        rb_check_node(tree, tree.root, -1, default<K>(), false, default<K>(), false, F);
    }
    var active = 0;
    var free = 0;
    for index in tree.nodes.len {
        let color = tree.nodes[index].color;
        if color == RB_RED || color == RB_BLACK { active += 1; }
        else { assert(color == RB_FREE); free += 1; }
    }
    var free_node = tree.free_head;
    var listed_free = 0;
    while free_node >= 0 {
        assert(tree.nodes[free_node].color == RB_FREE);
        listed_free += 1;
        assert(listed_free <= tree.nodes.len);
        free_node = tree.nodes[free_node].free_next;
    }
    assert(active == tree.length && free == listed_free && active + free == tree.nodes.len);
}

fn less_i64(a: i64, b: i64) -> bool { return a < b; }

fn main() {
    var tree = RedBlackTree<i64, i64> { root: -1, length: 0, free_head: -1, nodes: [] };
    for step in 512 {
        let key = (step * 173) % 512;
        assert(!rb_set(tree, key, key * 3, less_i64));
    }
    rb_verify(tree, less_i64);
    let keys = rb_keys(tree);
    assert(keys.len == 512);
    for index in 1..512 { assert(keys[index - 1] < keys[index]); }
    assert(rb_set(tree, 111, 999, less_i64));
    var value = 0;
    assert(rb_get(tree, 111, value, less_i64) && value == 999);
    assert(!rb_delete(tree, 900, less_i64));
    for step in 512 {
        let key = (step * 131) % 512;
        assert(rb_delete(tree, key, less_i64));
        if step % 16 == 0 { rb_verify(tree, less_i64); }
    }
    assert(tree.root == -1 && tree.length == 0);
    rb_verify(tree, less_i64);
    for key in 256 { assert(!rb_set(tree, key, key + 1, less_i64)); }
    assert(tree.nodes.len == 512 && tree.length == 256);
    for key in 256 { assert(rb_delete(tree, key, less_i64)); }
    assert(tree.root == -1 && tree.length == 0);
    rb_verify(tree, less_i64);
    print("Goose generic red-black tree: ok");
}
