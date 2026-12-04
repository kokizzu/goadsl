import std;
import .trees;
import .ordered_map_bench_core;

fn ordered_map_bench_less(left: i64, right: i64) -> bool { return left < right; }

fn ordered_map_bench_run_avl(keys: i64[:]) -> i64 {
    var tree = AVLTree<i64, i64> { root: -1, length: 0, free_head: -1, nodes: [] };
    var checksum: i64 = 0;
    for index in keys.len {
        if avl_set(tree, keys[index], index * 7, ordered_map_bench_less) { checksum -= 1; } else { checksum += 1; }
    }
    for index in keys.len {
        let hit = avl_find(tree, keys[index], ordered_map_bench_less);
        if hit >= 0 { checksum += tree.nodes[hit].value + 1; } else { checksum -= 11; }
        let miss = avl_find(tree, keys[index] + ORDERED_MAP_N * 2, ordered_map_bench_less);
        if miss >= 0 { checksum -= 3; } else { checksum += 3; }
        if index % 2 == 0 {
            if avl_set(tree, keys[index], index * 7 + 1, ordered_map_bench_less) { checksum += 5; } else { checksum -= 5; }
        }
    }
    for index in keys.len {
        if index % 2 == 0 { if avl_delete(tree, keys[index], ordered_map_bench_less) { checksum += 1; } else { checksum -= 1; } }
    }
    return checksum + tree.length;
}

fn main() {
    let keys = ordered_map_bench_input();
    let expected = ordered_map_bench_run_avl(keys);
    assert(expected == ORDERED_MAP_EXPECTED);
    ordered_map_bench_emit("AVL", ordered_map_bench_measure(keys, expected, ordered_map_bench_run_avl), true);
}
