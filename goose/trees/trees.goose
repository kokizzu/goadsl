import std;

struct TreeNode<K, V> { key: K, value: V, left: i64, right: i64, parent: i64, free_next: i64 }
struct BST<K, V> { root: i64, length: i64, free_head: i64, nodes: TreeNode<K, V>[>..] }
struct SplayTree<K, V> { root: i64, length: i64, free_head: i64, nodes: TreeNode<K, V>[>..] }
struct AVLNode<K, V> { key: K, value: V, left: i64, right: i64, height: i64, subtree_size: i64, free_next: i64 }
struct AVLTree<K, V> { root: i64, length: i64, free_head: i64, nodes: AVLNode<K, V>[>..] }

fn bst_alloc<K, V>(tree: BST<K, V>&, key: K, value: V) -> i64 {
    if tree.free_head >= 0 {
        let index = tree.free_head;
        tree.free_head = tree.nodes[index].free_next;
        tree.nodes[index] = TreeNode<K, V> { key: key, value: value, left: -1, right: -1, parent: -1, free_next: -1 };
        return index;
    }
    tree.nodes.push(TreeNode<K, V> { key: key, value: value, left: -1, right: -1, parent: -1, free_next: -1 });
    return tree.nodes.len - 1;
}

fn bst_free<K, V>(tree: BST<K, V>&, index: i64) {
    tree.nodes[index].left = -1;
    tree.nodes[index].right = -1;
    tree.nodes[index].parent = -1;
    tree.nodes[index].free_next = tree.free_head;
    tree.free_head = index;
    tree.length -= 1;
}

fn bst_set<K, V, F: fn(K, K) -> bool>(tree: BST<K, V>&, key: K, value: V) -> bool {
    if tree.root < 0 {
        tree.root = bst_alloc(tree, key, value);
        tree.length = 1;
        return false;
    }
    var node = tree.root;
    loop {
        if F(key, tree.nodes[node].key) {
            if tree.nodes[node].left < 0 {
                let added = bst_alloc(tree, key, value);
                tree.nodes[added].parent = node;
                tree.nodes[node].left = added;
                tree.length += 1;
                return false;
            }
            node = tree.nodes[node].left;
        } else if F(tree.nodes[node].key, key) {
            if tree.nodes[node].right < 0 {
                let added = bst_alloc(tree, key, value);
                tree.nodes[added].parent = node;
                tree.nodes[node].right = added;
                tree.length += 1;
                return false;
            }
            node = tree.nodes[node].right;
        } else {
            tree.nodes[node].value = value;
            return true;
        }
    }
}

fn bst_find<K, V, F: fn(K, K) -> bool>(tree: BST<K, V>&, key: K) -> i64 {
    var node = tree.root;
    while node >= 0 {
        if F(key, tree.nodes[node].key) { node = tree.nodes[node].left; }
        else if F(tree.nodes[node].key, key) { node = tree.nodes[node].right; }
        else { return node; }
    }
    return -1;
}

fn bst_delete<K, V, F: fn(K, K) -> bool>(tree: BST<K, V>&, key: K) -> bool {
    let node = bst_find(tree, key, F);
    if node < 0 { return false; }
    if tree.nodes[node].left >= 0 && tree.nodes[node].right >= 0 {
        var successor = tree.nodes[node].right;
        while tree.nodes[successor].left >= 0 { successor = tree.nodes[successor].left; }
        tree.nodes[node].key = tree.nodes[successor].key;
        tree.nodes[node].value = tree.nodes[successor].value;
        let parent = tree.nodes[successor].parent;
        let child = tree.nodes[successor].right;
        if tree.nodes[parent].left == successor { tree.nodes[parent].left = child; }
        else { tree.nodes[parent].right = child; }
        if child >= 0 { tree.nodes[child].parent = parent; }
        bst_free(tree, successor);
        return true;
    }
    var child = tree.nodes[node].left;
    if child < 0 { child = tree.nodes[node].right; }
    let parent = tree.nodes[node].parent;
    if parent < 0 { tree.root = child; }
    else if tree.nodes[parent].left == node { tree.nodes[parent].left = child; }
    else { tree.nodes[parent].right = child; }
    if child >= 0 { tree.nodes[child].parent = parent; }
    bst_free(tree, node);
    return true;
}

fn bst_keys<K, V>(tree: BST<K, V>&) -> K[>..] {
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

fn splay_alloc<K, V>(tree: SplayTree<K, V>&, key: K, value: V, parent: i64) -> i64 {
    if tree.free_head >= 0 {
        let index = tree.free_head;
        tree.free_head = tree.nodes[index].free_next;
        tree.nodes[index] = TreeNode<K, V> { key: key, value: value, left: -1, right: -1, parent: parent, free_next: -1 };
        return index;
    }
    tree.nodes.push(TreeNode<K, V> { key: key, value: value, left: -1, right: -1, parent: parent, free_next: -1 });
    return tree.nodes.len - 1;
}

fn splay_free<K, V>(tree: SplayTree<K, V>&, index: i64) {
    tree.nodes[index].left = -1;
    tree.nodes[index].right = -1;
    tree.nodes[index].parent = -1;
    tree.nodes[index].free_next = tree.free_head;
    tree.free_head = index;
    tree.length -= 1;
}

fn splay_rotate<K, V>(tree: SplayTree<K, V>&, node: i64) {
    let parent = tree.nodes[node].parent;
    let grand = tree.nodes[parent].parent;
    if tree.nodes[parent].left == node {
        let middle = tree.nodes[node].right;
        tree.nodes[parent].left = middle;
        if middle >= 0 { tree.nodes[middle].parent = parent; }
        tree.nodes[node].right = parent;
    } else {
        let middle = tree.nodes[node].left;
        tree.nodes[parent].right = middle;
        if middle >= 0 { tree.nodes[middle].parent = parent; }
        tree.nodes[node].left = parent;
    }
    tree.nodes[parent].parent = node;
    tree.nodes[node].parent = grand;
    if grand < 0 { tree.root = node; }
    else if tree.nodes[grand].left == parent { tree.nodes[grand].left = node; }
    else { tree.nodes[grand].right = node; }
}

fn splay_to_root<K, V>(tree: SplayTree<K, V>&, node: i64) {
    while tree.nodes[node].parent >= 0 {
        let parent = tree.nodes[node].parent;
        let grand = tree.nodes[parent].parent;
        if grand < 0 { splay_rotate(tree, node); }
        else if (tree.nodes[grand].left == parent) == (tree.nodes[parent].left == node) {
            splay_rotate(tree, parent);
            splay_rotate(tree, node);
        } else {
            splay_rotate(tree, node);
            splay_rotate(tree, node);
        }
    }
}

fn splay_set<K, V, F: fn(K, K) -> bool>(tree: SplayTree<K, V>&, key: K, value: V) -> bool {
    if tree.root < 0 {
        tree.root = splay_alloc(tree, key, value, -1);
        tree.length = 1;
        return false;
    }
    var node = tree.root;
    loop {
        if F(key, tree.nodes[node].key) {
            if tree.nodes[node].left < 0 {
                let added = splay_alloc(tree, key, value, node);
                tree.nodes[node].left = added;
                tree.length += 1;
                splay_to_root(tree, added);
                return false;
            }
            node = tree.nodes[node].left;
        } else if F(tree.nodes[node].key, key) {
            if tree.nodes[node].right < 0 {
                let added = splay_alloc(tree, key, value, node);
                tree.nodes[node].right = added;
                tree.length += 1;
                splay_to_root(tree, added);
                return false;
            }
            node = tree.nodes[node].right;
        } else {
            tree.nodes[node].value = value;
            splay_to_root(tree, node);
            return true;
        }
    }
}

fn splay_find<K, V, F: fn(K, K) -> bool>(tree: SplayTree<K, V>&, key: K) -> i64 {
    var node = tree.root;
    var last = -1;
    while node >= 0 {
        last = node;
        if F(key, tree.nodes[node].key) { node = tree.nodes[node].left; }
        else if F(tree.nodes[node].key, key) { node = tree.nodes[node].right; }
        else { splay_to_root(tree, node); return node; }
    }
    if last >= 0 { splay_to_root(tree, last); }
    return -1;
}

fn splay_delete<K, V, F: fn(K, K) -> bool>(tree: SplayTree<K, V>&, key: K) -> bool {
    let removed = splay_find(tree, key, F);
    if removed < 0 { return false; }
    let left = tree.nodes[removed].left;
    let right = tree.nodes[removed].right;
    if right >= 0 { tree.nodes[right].parent = -1; }
    if left < 0 { tree.root = right; }
    else {
        tree.root = left;
        tree.nodes[left].parent = -1;
        var max = left;
        while tree.nodes[max].right >= 0 { max = tree.nodes[max].right; }
        splay_to_root(tree, max);
        tree.nodes[tree.root].right = right;
        if right >= 0 { tree.nodes[right].parent = tree.root; }
    }
    splay_free(tree, removed);
    return true;
}

fn splay_keys<K, V>(tree: SplayTree<K, V>&) -> K[>..] {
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

fn avl_alloc<K, V>(tree: AVLTree<K, V>&, key: K, value: V) -> i64 {
    if tree.free_head >= 0 {
        let index = tree.free_head;
        tree.free_head = tree.nodes[index].free_next;
        tree.nodes[index] = AVLNode<K, V> { key: key, value: value, left: -1, right: -1, height: 1, subtree_size: 1, free_next: -1 };
        return index;
    }
    tree.nodes.push(AVLNode<K, V> { key: key, value: value, left: -1, right: -1, height: 1, subtree_size: 1, free_next: -1 });
    return tree.nodes.len - 1;
}

fn avl_free<K, V>(tree: AVLTree<K, V>&, node: i64) {
    tree.nodes[node].left = -1;
    tree.nodes[node].right = -1;
    tree.nodes[node].height = 0;
    tree.nodes[node].subtree_size = 0;
    tree.nodes[node].free_next = tree.free_head;
    tree.free_head = node;
    tree.length -= 1;
}

fn avl_height<K, V>(tree: AVLTree<K, V>&, node: i64) -> i64 {
    if node < 0 { return 0; }
    return tree.nodes[node].height;
}

fn avl_subtree_size<K, V>(tree: AVLTree<K, V>&, node: i64) -> i64 {
    if node < 0 { return 0; }
    return tree.nodes[node].subtree_size;
}

fn avl_update<K, V>(tree: AVLTree<K, V>&, node: i64) {
    var maximum = avl_height(tree, tree.nodes[node].left);
    let right_height = avl_height(tree, tree.nodes[node].right);
    if right_height > maximum { maximum = right_height; }
    tree.nodes[node].height = maximum + 1;
    tree.nodes[node].subtree_size = avl_subtree_size(tree, tree.nodes[node].left) + avl_subtree_size(tree, tree.nodes[node].right) + 1;
}

fn avl_rotate_right<K, V>(tree: AVLTree<K, V>&, root: i64) -> i64 {
    let pivot = tree.nodes[root].left;
    let middle = tree.nodes[pivot].right;
    tree.nodes[root].left = middle;
    tree.nodes[pivot].right = root;
    avl_update(tree, root);
    avl_update(tree, pivot);
    return pivot;
}

fn avl_rotate_left<K, V>(tree: AVLTree<K, V>&, root: i64) -> i64 {
    let pivot = tree.nodes[root].right;
    let middle = tree.nodes[pivot].left;
    tree.nodes[root].right = middle;
    tree.nodes[pivot].left = root;
    avl_update(tree, root);
    avl_update(tree, pivot);
    return pivot;
}

fn avl_rebalance<K, V>(tree: AVLTree<K, V>&, node: i64) -> i64 {
    if node < 0 { return -1; }
    avl_update(tree, node);
    let balance = avl_height(tree, tree.nodes[node].left) - avl_height(tree, tree.nodes[node].right);
    if balance > 1 {
        let left = tree.nodes[node].left;
        if avl_height(tree, tree.nodes[left].right) > avl_height(tree, tree.nodes[left].left) {
            tree.nodes[node].left = avl_rotate_left(tree, left);
        }
        return avl_rotate_right(tree, node);
    }
    if balance < -1 {
        let right = tree.nodes[node].right;
        if avl_height(tree, tree.nodes[right].left) > avl_height(tree, tree.nodes[right].right) {
            tree.nodes[node].right = avl_rotate_right(tree, right);
        }
        return avl_rotate_left(tree, node);
    }
    return node;
}

fn avl_find<K, V, F: fn(K, K) -> bool>(tree: AVLTree<K, V>&, key: K) -> i64 {
    var node = tree.root;
    while node >= 0 {
        if F(key, tree.nodes[node].key) { node = tree.nodes[node].left; }
        else if F(tree.nodes[node].key, key) { node = tree.nodes[node].right; }
        else { return node; }
    }
    return -1;
}

fn avl_rank<K, V, F: fn(K, K) -> bool>(tree: AVLTree<K, V>&, key: K) -> i64 {
    var rank = 0;
    var node = tree.root;
    while node >= 0 {
        if F(key, tree.nodes[node].key) { node = tree.nodes[node].left; }
        else if F(tree.nodes[node].key, key) {
            rank += avl_subtree_size(tree, tree.nodes[node].left) + 1;
            node = tree.nodes[node].right;
        } else { return rank + avl_subtree_size(tree, tree.nodes[node].left); }
    }
    return rank;
}

fn avl_select<K, V>(tree: AVLTree<K, V>&, rank: i64) -> i64 {
    if rank < 0 || rank >= tree.length { return -1; }
    var index = rank;
    var node = tree.root;
    while node >= 0 {
        let left_size = avl_subtree_size(tree, tree.nodes[node].left);
        if index < left_size { node = tree.nodes[node].left; }
        else if index == left_size { return node; }
        else {
            index -= left_size + 1;
            node = tree.nodes[node].right;
        }
    }
    return -1;
}

recursive fn avl_insert<K, V, F: fn(K, K) -> bool>(tree: AVLTree<K, V>&, node: i64, key: K, value: V) -> i64 {
    if node < 0 { return avl_alloc(tree, key, value); }
    if F(key, tree.nodes[node].key) {
        tree.nodes[node].left = avl_insert(tree, tree.nodes[node].left, key, value, F);
    } else if F(tree.nodes[node].key, key) {
        tree.nodes[node].right = avl_insert(tree, tree.nodes[node].right, key, value, F);
    } else {
        tree.nodes[node].value = value;
        return node;
    }
    return avl_rebalance(tree, node);
}

fn avl_set<K, V, F: fn(K, K) -> bool>(tree: AVLTree<K, V>&, key: K, value: V) -> bool {
    let existed = avl_find(tree, key, F) >= 0;
    tree.root = avl_insert(tree, tree.root, key, value, F);
    if !existed { tree.length += 1; }
    return existed;
}

recursive fn avl_delete_min<K, V>(tree: AVLTree<K, V>&, node: i64) -> i64 {
    if tree.nodes[node].left < 0 {
        let right = tree.nodes[node].right;
        avl_free(tree, node);
        return right;
    }
    tree.nodes[node].left = avl_delete_min(tree, tree.nodes[node].left);
    return avl_rebalance(tree, node);
}

recursive fn avl_delete_node<K, V, F: fn(K, K) -> bool>(tree: AVLTree<K, V>&, node: i64, key: K) -> i64 {
    if node < 0 { return -1; }
    if F(key, tree.nodes[node].key) {
        tree.nodes[node].left = avl_delete_node(tree, tree.nodes[node].left, key, F);
    } else if F(tree.nodes[node].key, key) {
        tree.nodes[node].right = avl_delete_node(tree, tree.nodes[node].right, key, F);
    } else {
        if tree.nodes[node].left < 0 {
            let right = tree.nodes[node].right;
            avl_free(tree, node);
            return right;
        }
        if tree.nodes[node].right < 0 {
            let left = tree.nodes[node].left;
            avl_free(tree, node);
            return left;
        }
        var successor = tree.nodes[node].right;
        while tree.nodes[successor].left >= 0 { successor = tree.nodes[successor].left; }
        tree.nodes[node].key = tree.nodes[successor].key;
        tree.nodes[node].value = tree.nodes[successor].value;
        tree.nodes[node].right = avl_delete_min(tree, tree.nodes[node].right);
    }
    return avl_rebalance(tree, node);
}

fn avl_delete<K, V, F: fn(K, K) -> bool>(tree: AVLTree<K, V>&, key: K) -> bool {
    if avl_find(tree, key, F) < 0 { return false; }
    tree.root = avl_delete_node(tree, tree.root, key, F);
    return true;
}

fn avl_keys<K, V>(tree: AVLTree<K, V>&) -> K[>..] {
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

recursive fn avl_validate<K, V>(tree: AVLTree<K, V>&, node: i64) -> i64 {
    if node < 0 { return 0; }
    let left_height = avl_validate(tree, tree.nodes[node].left);
    let right_height = avl_validate(tree, tree.nodes[node].right);
    assert(left_height - right_height <= 1 && right_height - left_height <= 1);
    var expected = left_height + 1;
    if right_height > left_height { expected = right_height + 1; }
    assert(tree.nodes[node].height == expected);
    return expected;
}

recursive fn avl_validate_sizes<K, V>(tree: AVLTree<K, V>&, node: i64) -> i64 {
    if node < 0 { return 0; }
    let left_size = avl_validate_sizes(tree, tree.nodes[node].left);
    let right_size = avl_validate_sizes(tree, tree.nodes[node].right);
    let expected = left_size + right_size + 1;
    assert(tree.nodes[node].subtree_size == expected);
    return expected;
}

fn less_i64(a: i64, b: i64) -> bool { a < b }

fn main() {
    var bst = BST<i64, i64> { root: -1, length: 0, free_head: -1, nodes: [] };
    for key in [8, 3, 10, 1, 6, 14, 4, 7, 13] { assert(!bst_set(bst, key, key * 10, less_i64)); }
    assert(bst.length == 9);
    assert(bst_set(bst, 6, 999, less_i64));
    let found = bst_find(bst, 6, less_i64);
    assert(found >= 0 && bst.nodes[found].value == 999);
    assert(bst_delete(bst, 8, less_i64));
    assert(bst_delete(bst, 3, less_i64));
    assert(!bst_delete(bst, 99, less_i64));
    let keys = bst_keys(bst);
    assert(keys.len == 7);
    assert(keys[0] == 1 && keys[1] == 4 && keys[2] == 6 && keys[3] == 7);
    assert(keys[4] == 10 && keys[5] == 13 && keys[6] == 14);
    assert(!bst_set(bst, 9, 90, less_i64));
    assert(bst_find(bst, 9, less_i64) >= 0 && bst.length == 8);

    var splay = SplayTree<i64, i64> { root: -1, length: 0, free_head: -1, nodes: [] };
    for key in [5, 3, 7, 2, 4, 6, 8] { assert(!splay_set(splay, key, key * 10, less_i64)); }
    assert(splay.length == 7 && splay.nodes[splay.root].key == 8);
    assert(splay_set(splay, 4, 444, less_i64));
    assert(splay.nodes[splay.root].key == 4);
    let hit = splay_find(splay, 6, less_i64);
    assert(hit >= 0 && splay.nodes[hit].value == 60 && splay.nodes[splay.root].key == 6);
    assert(splay_delete(splay, 5, less_i64));
    assert(!splay_delete(splay, 99, less_i64));
    let sorted = splay_keys(splay);
    assert(sorted.len == 6);
    assert(sorted[0] == 2 && sorted[1] == 3 && sorted[2] == 4);
    assert(sorted[3] == 6 && sorted[4] == 7 && sorted[5] == 8);
    assert(!splay_set(splay, 5, 50, less_i64));
    assert(splay_find(splay, 5, less_i64) >= 0 && splay.length == 7);

    var avl = AVLTree<i64, i64> { root: -1, length: 0, free_head: -1, nodes: [] };
    for key in [8, 3, 10, 1, 6, 14, 4, 7, 13] { assert(!avl_set(avl, key, key * 10, less_i64)); }
    assert(avl_validate(avl, avl.root) > 0 && avl.length == 9);
    assert(avl_set(avl, 6, 999, less_i64));
    let avl_hit = avl_find(avl, 6, less_i64);
    assert(avl_hit >= 0 && avl.nodes[avl_hit].value == 999);
    assert(avl_rank(avl, 5, less_i64) == 3 && avl_rank(avl, 6, less_i64) == 3);
    let avl_selected = avl_select(avl, 3);
    assert(avl_selected >= 0 && avl.nodes[avl_selected].key == 6 && avl.nodes[avl_selected].value == 999);
    assert(avl_select(avl, -1) < 0 && avl_select(avl, avl.length) < 0);
    assert(avl_delete(avl, 8, less_i64));
    assert(avl_delete(avl, 3, less_i64));
    assert(!avl_delete(avl, 99, less_i64));
    assert(avl_validate(avl, avl.root) > 0 && avl_validate_sizes(avl, avl.root) == avl.length);
    let avl_sorted = avl_keys(avl);
    assert(avl_sorted.len == 7);
    assert(avl_sorted[0] == 1 && avl_sorted[1] == 4 && avl_sorted[2] == 6 && avl_sorted[3] == 7);
    assert(avl_sorted[4] == 10 && avl_sorted[5] == 13 && avl_sorted[6] == 14);
    assert(avl_rank(avl, 5, less_i64) == 2 && avl_rank(avl, 7, less_i64) == 3);
    let after_delete = avl_select(avl, 3);
    assert(after_delete >= 0 && avl.nodes[after_delete].key == 7);
    var avl_stress = AVLTree<i64, i64> { root: -1, length: 0, free_head: -1, nodes: [] };
    for key in 512 { avl_set(avl_stress, key, key, less_i64); }
    assert(avl_validate(avl_stress, avl_stress.root) <= 20 && avl_validate_sizes(avl_stress, avl_stress.root) == 512);
    for rank in 512 {
        let selected = avl_select(avl_stress, rank);
        assert(selected >= 0 && avl_stress.nodes[selected].key == rank);
        assert(avl_rank(avl_stress, rank, less_i64) == rank);
    }
    assert(avl_select(avl_stress, 512) < 0);
    for key in 0..512 { if key % 2 == 1 { assert(avl_delete(avl_stress, key, less_i64)); } }
    assert(avl_validate(avl_stress, avl_stress.root) <= 20 && avl_validate_sizes(avl_stress, avl_stress.root) == 256 && avl_stress.length == 256);
    for rank in 256 {
        let selected = avl_select(avl_stress, rank);
        assert(selected >= 0 && avl_stress.nodes[selected].key == rank * 2);
        assert(avl_rank(avl_stress, rank * 2, less_i64) == rank);
    }
    print("Goose generic BST, splay tree, and AVL tree: ok");
}
