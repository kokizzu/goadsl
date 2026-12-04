import std;
import .zip;
import .ordered_map_bench_core;

fn ordered_map_bench_less(left: i64, right: i64) -> bool { return left < right; }

fn ordered_map_bench_run_zip(keys: i64[:]) -> i64 {
    var tree = ZipTreeMap<i64, i64> {};
    zip_init(tree, 0x20261204);
    var checksum: i64 = 0;
    for index in keys.len {
        if zip_set(tree, keys[index], index * 7, ordered_map_bench_less) { checksum -= 1; } else { checksum += 1; }
    }
    for index in keys.len {
        var value: i64 = 0;
        if zip_get(tree, keys[index], value, ordered_map_bench_less) { checksum += value + 1; } else { checksum -= 11; }
        if zip_get(tree, keys[index] + ORDERED_MAP_N * 2, value, ordered_map_bench_less) { checksum -= 3; } else { checksum += 3; }
        if index % 2 == 0 {
            if zip_set(tree, keys[index], index * 7 + 1, ordered_map_bench_less) { checksum += 5; } else { checksum -= 5; }
        }
    }
    for index in keys.len {
        if index % 2 == 0 { if zip_delete(tree, keys[index], ordered_map_bench_less) { checksum += 1; } else { checksum -= 1; } }
    }
    return checksum + tree.length;
}

fn main() {
    let keys = ordered_map_bench_input();
    let expected = ordered_map_bench_run_zip(keys);
    assert(expected == ORDERED_MAP_EXPECTED);
    ordered_map_bench_emit("Zip tree", ordered_map_bench_measure(keys, expected, ordered_map_bench_run_zip), false);
}
