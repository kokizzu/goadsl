import std;

const MAX_LAZY_SEGMENT_TREE_SIZE: i64 = 4611686018427387903;

root struct LazySegmentTree<S, F> {
    length: i64 = 0,
    size: i64 = 1,
    zero: S = default<S>(),
    identity: F = default<F>(),
    values: S[>..] = [],
    lazy: F[>..] = [],
    pending: bool[>..] = [],
}

fn lazy_tree_init<S, F, Combine: fn(S, S) -> S, Mapping: fn(F, S) -> S, Compose: fn(F, F) -> F>(tree: LazySegmentTree<S, F>&, input: S[:], zero: S, identity: F) -> bool {
    var size = 1;
    while size < input.len {
        if size > MAX_LAZY_SEGMENT_TREE_SIZE / 2 { return false; }
        size *= 2;
    }
    if size > MAX_LAZY_SEGMENT_TREE_SIZE / 2 { return false; }
    tree.length = input.len;
    tree.size = size;
    tree.zero = zero;
    tree.identity = identity;
    tree.values = [];
    tree.lazy = [];
    tree.pending = [];
    for _ in size * 2 { tree.values.push(zero); }
    for _ in size { tree.lazy.push(identity); tree.pending.push(false); }
    for i in input.len { tree.values[size + i] = input[i]; }
    var node = size - 1;
    while node > 0 {
        tree.values[node] = Combine(tree.values[node * 2], tree.values[node * 2 + 1]);
        node -= 1;
    }
    return true;
}

fn lazy_tree_len<S, F>(tree: LazySegmentTree<S, F>&) -> i64 { return tree.length; }

fn lazy_tree_apply_node<S, F, Mapping: fn(F, S) -> S, Compose: fn(F, F) -> F>(tree: LazySegmentTree<S, F>&, node: i64, action: F) {
    tree.values[node] = Mapping(action, tree.values[node]);
    if node < tree.size {
        if tree.pending[node] { tree.lazy[node] = Compose(action, tree.lazy[node]); }
        else { tree.lazy[node] = action; tree.pending[node] = true; }
    }
}

fn lazy_tree_push<S, F, Mapping: fn(F, S) -> S, Compose: fn(F, F) -> F>(tree: LazySegmentTree<S, F>&, node: i64) {
    if node >= tree.size || !tree.pending[node] { return; }
    let action = tree.lazy[node];
    lazy_tree_apply_node(tree, node * 2, action, Mapping, Compose);
    lazy_tree_apply_node(tree, node * 2 + 1, action, Mapping, Compose);
    tree.lazy[node] = tree.identity;
    tree.pending[node] = false;
}

recursive fn lazy_tree_apply_range<S, F, Combine: fn(S, S) -> S, Mapping: fn(F, S) -> S, Compose: fn(F, F) -> F>(tree: LazySegmentTree<S, F>&, node: i64, left: i64, right: i64, start: i64, end: i64, action: F) {
    if start <= left && right <= end {
        lazy_tree_apply_node(tree, node, action, Mapping, Compose);
        return;
    }
    lazy_tree_push(tree, node, Mapping, Compose);
    let middle = left + (right - left) / 2;
    if start < middle { lazy_tree_apply_range(tree, node * 2, left, middle, start, end, action, Combine, Mapping, Compose); }
    if end > middle { lazy_tree_apply_range(tree, node * 2 + 1, middle, right, start, end, action, Combine, Mapping, Compose); }
    tree.values[node] = Combine(tree.values[node * 2], tree.values[node * 2 + 1]);
}

fn lazy_tree_apply<S, F, Combine: fn(S, S) -> S, Mapping: fn(F, S) -> S, Compose: fn(F, F) -> F>(tree: LazySegmentTree<S, F>&, start: i64, end: i64, action: F) -> bool {
    if start < 0 || start > end || end > tree.length { return false; }
    if start == end { return true; }
    lazy_tree_apply_range(tree, 1, 0, tree.size, start, end, action, Combine, Mapping, Compose);
    return true;
}

recursive fn lazy_tree_set_at<S, F, Combine: fn(S, S) -> S, Mapping: fn(F, S) -> S, Compose: fn(F, F) -> F>(tree: LazySegmentTree<S, F>&, node: i64, left: i64, right: i64, index: i64, value: S) {
    if right - left == 1 { tree.values[node] = value; return; }
    lazy_tree_push(tree, node, Mapping, Compose);
    let middle = left + (right - left) / 2;
    if index < middle { lazy_tree_set_at(tree, node * 2, left, middle, index, value, Combine, Mapping, Compose); }
    else { lazy_tree_set_at(tree, node * 2 + 1, middle, right, index, value, Combine, Mapping, Compose); }
    tree.values[node] = Combine(tree.values[node * 2], tree.values[node * 2 + 1]);
}

fn lazy_tree_set<S, F, Combine: fn(S, S) -> S, Mapping: fn(F, S) -> S, Compose: fn(F, F) -> F>(tree: LazySegmentTree<S, F>&, index: i64, value: S) -> bool {
    if index < 0 || index >= tree.length { return false; }
    lazy_tree_set_at(tree, 1, 0, tree.size, index, value, Combine, Mapping, Compose);
    return true;
}

recursive fn lazy_tree_get_at<S, F, Mapping: fn(F, S) -> S, Compose: fn(F, F) -> F>(tree: LazySegmentTree<S, F>&, node: i64, left: i64, right: i64, index: i64) -> S {
    if right - left == 1 { return tree.values[node]; }
    lazy_tree_push(tree, node, Mapping, Compose);
    let middle = left + (right - left) / 2;
    if index < middle { return lazy_tree_get_at(tree, node * 2, left, middle, index, Mapping, Compose); }
    return lazy_tree_get_at(tree, node * 2 + 1, middle, right, index, Mapping, Compose);
}

fn lazy_tree_get<S, F, Mapping: fn(F, S) -> S, Compose: fn(F, F) -> F>(tree: LazySegmentTree<S, F>&, index: i64, value: S&) -> bool {
    if index < 0 || index >= tree.length { return false; }
    value = lazy_tree_get_at(tree, 1, 0, tree.size, index, Mapping, Compose);
    return true;
}

recursive fn lazy_tree_prod_range<S, F, Combine: fn(S, S) -> S, Mapping: fn(F, S) -> S, Compose: fn(F, F) -> F>(tree: LazySegmentTree<S, F>&, node: i64, left: i64, right: i64, start: i64, end: i64) -> S {
    if start <= left && right <= end { return tree.values[node]; }
    lazy_tree_push(tree, node, Mapping, Compose);
    let middle = left + (right - left) / 2;
    if end <= middle { return lazy_tree_prod_range(tree, node * 2, left, middle, start, end, Combine, Mapping, Compose); }
    if start >= middle { return lazy_tree_prod_range(tree, node * 2 + 1, middle, right, start, end, Combine, Mapping, Compose); }
    let first = lazy_tree_prod_range(tree, node * 2, left, middle, start, end, Combine, Mapping, Compose);
    let second = lazy_tree_prod_range(tree, node * 2 + 1, middle, right, start, end, Combine, Mapping, Compose);
    return Combine(first, second);
}

fn lazy_tree_prod<S, F, Combine: fn(S, S) -> S, Mapping: fn(F, S) -> S, Compose: fn(F, F) -> F>(tree: LazySegmentTree<S, F>&, start: i64, end: i64, result: S&) -> bool {
    if start < 0 || start > end || end > tree.length { return false; }
    if start == end { result = tree.zero; return true; }
    result = lazy_tree_prod_range(tree, 1, 0, tree.size, start, end, Combine, Mapping, Compose);
    return true;
}

fn lazy_tree_all<S, F>(tree: LazySegmentTree<S, F>&) -> S { return tree.values[1]; }

struct RangeSummary { sum: i64, count: i64 }
struct RangeAction { multiplier: i64, shift: i64 }

fn combine_summary(a: RangeSummary, b: RangeSummary) -> RangeSummary {
    return RangeSummary { sum: a.sum + b.sum, count: a.count + b.count };
}
fn map_summary(action: RangeAction, summary: RangeSummary) -> RangeSummary {
    return RangeSummary { sum: action.multiplier * summary.sum + action.shift * summary.count, count: summary.count };
}
fn compose_actions(new_action: RangeAction, old_action: RangeAction) -> RangeAction {
    return RangeAction {
        multiplier: new_action.multiplier * old_action.multiplier,
        shift: new_action.multiplier * old_action.shift + new_action.shift,
    };
}

fn main() {
    var tree = LazySegmentTree<RangeSummary, RangeAction> {};
    let input: RangeSummary[>..] = [
        RangeSummary { sum: 1, count: 1 }, RangeSummary { sum: 2, count: 1 },
        RangeSummary { sum: 3, count: 1 }, RangeSummary { sum: 4, count: 1 },
        RangeSummary { sum: 5, count: 1 },
    ];
    let identity = RangeAction { multiplier: 1, shift: 0 };
    assert(lazy_tree_init(tree, input, RangeSummary { sum: 0, count: 0 }, identity, combine_summary, map_summary, compose_actions));
    assert(lazy_tree_apply(tree, 0, 4, RangeAction { multiplier: 2, shift: 1 }, combine_summary, map_summary, compose_actions));
    assert(lazy_tree_apply(tree, 0, 4, RangeAction { multiplier: 3, shift: 4 }, combine_summary, map_summary, compose_actions));
    var result = RangeSummary { sum: 0, count: 0 };
    assert(lazy_tree_prod(tree, 0, 4, result, combine_summary, map_summary, compose_actions));
    assert(result.sum == 88 && result.count == 4);
    assert(lazy_tree_all(tree).sum == 93 && lazy_tree_all(tree).count == 5);
    assert(lazy_tree_apply(tree, 1, 3, RangeAction { multiplier: 0, shift: 5 }, combine_summary, map_summary, compose_actions));
    var point = RangeSummary { sum: 0, count: 0 };
    assert(lazy_tree_get(tree, 2, point, map_summary, compose_actions));
    assert(point.sum == 5 && point.count == 1);
    assert(lazy_tree_set(tree, 2, RangeSummary { sum: 9, count: 1 }, combine_summary, map_summary, compose_actions));
    assert(lazy_tree_prod(tree, 1, 4, result, combine_summary, map_summary, compose_actions));
    assert(result.sum == 45 && result.count == 3);
    assert(!lazy_tree_apply(tree, -1, 1, identity, combine_summary, map_summary, compose_actions));

    var empty = LazySegmentTree<RangeSummary, RangeAction> {};
    let none: RangeSummary[>..] = [];
    assert(lazy_tree_init(empty, none, RangeSummary { sum: 0, count: 0 }, identity, combine_summary, map_summary, compose_actions));
    assert(lazy_tree_all(empty).sum == 0 && lazy_tree_all(empty).count == 0);
    assert(lazy_tree_prod(empty, 0, 0, result, combine_summary, map_summary, compose_actions) && result.count == 0);
    assert(!lazy_tree_set(empty, 0, RangeSummary { sum: 1, count: 1 }, combine_summary, map_summary, compose_actions));
    print("Goose generic lazy segment tree: ok");
}
