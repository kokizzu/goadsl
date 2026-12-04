import std;
import os;
import .robin_hood;
import .cuckoo;
import .swiss;

const MAP_N: i64 = 65536;
const MAP_QUERY_COUNT: i64 = 4096;
const MAP_SAMPLE_NS: i64 = 200000000;
const MAP_HASH_SEED: u64 = 0x9e3779b97f4a7c15;
const MAP_HASH2_SALT: u64 = 0xd1b54a32d192ed03;

fn append_text(out: u8[>..]&, text: u8[:]) {
    for index in text.len { out.push(text[index]); }
}

fn append_i64(out: u8[>..]&, value: i64) { format(out, value); }

fn median3(a: i64, b: i64, c: i64) -> i64 {
    return a + b + c - min(a, min(b, c)) - max(a, max(b, c));
}

fn comparison_hash(key: i64) -> u64 {
    var value = (key as! u64) + MAP_HASH_SEED;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn comparison_hash2(key: i64) -> u64 {
    return comparison_hash(((key as! u64) ^ MAP_HASH2_SALT) as! i64);
}

fn comparison_equal(left: i64, right: i64) -> bool { return left == right; }

fn map_value(key: i64) -> i64 { return ((key as! u64) ^ MAP_HASH_SEED) as! i64; }

fn make_keys(keys: i64[>..]&) {
    for index in MAP_N { keys.push(index * 3 + 1); }
}

fn make_queries(keys: i64[:], hits: i64[>..]&, misses: i64[>..]&) {
    var state: u64 = 0x484153484d4150;
    for _ in MAP_QUERY_COUNT {
        state += 0x9e3779b97f4a7c15;
        var mixed = state;
        mixed = (mixed ^ (mixed >> 30)) * 0xbf58476d1ce4e5b9;
        mixed = (mixed ^ (mixed >> 27)) * 0x94d049bb133111eb;
        mixed = mixed ^ (mixed >> 31);
        let key = keys[(mixed % (MAP_N as! u64)) as! i64];
        hits.push(key);
        misses.push(key + MAP_N * 3 + 1);
    }
}

fn fill_robin(map: RobinHoodMap<i64, i64>&, keys: i64[:]) {
    for key in keys { robin_hood_set(map, key, map_value(key), comparison_hash, comparison_equal); }
}

fn fill_cuckoo(map: CuckooMap<i64, i64>&, keys: i64[:]) {
    for key in keys { cuckoo_set(map, key, map_value(key), comparison_hash, comparison_hash2, comparison_equal); }
}

fn fill_swiss(map: SwissMap<i64, i64>&, keys: i64[:]) {
    for key in keys { swiss_set(map, key, map_value(key), comparison_hash, comparison_equal); }
}

fn build_map(algorithm: i64, keys: i64[:]) -> i64 {
    if algorithm == 0 {
        var map = new_robin_hood_map<i64, i64>();
        fill_robin(map, keys);
        return robin_hood_len(map);
    }
    if algorithm == 1 {
        var map = CuckooMap<i64, i64> {};
        cuckoo_init(map);
        fill_cuckoo(map, keys);
        return cuckoo_len(map);
    }
    var map = SwissMap<i64, i64> {};
    new_swiss_map(map);
    fill_swiss(map, keys);
    return swiss_len(map);
}

fn map_get(algorithm: i64, robin: RobinHoodMap<i64, i64>&, cuckoo: CuckooMap<i64, i64>&, swiss: SwissMap<i64, i64>&, key: i64, value: i64&) -> bool {
    if algorithm == 0 { return robin_hood_get(robin, key, value, comparison_hash, comparison_equal); }
    if algorithm == 1 { return cuckoo_get(cuckoo, key, value, comparison_hash, comparison_hash2, comparison_equal); }
    return swiss_get(swiss, key, value, comparison_hash, comparison_equal);
}

fn validate_map(algorithm: i64, robin: RobinHoodMap<i64, i64>&, cuckoo: CuckooMap<i64, i64>&, swiss: SwissMap<i64, i64>&, keys: i64[:], hits: i64[:], misses: i64[:]) {
    for key in keys {
        var value: i64 = 0;
        assert(map_get(algorithm, robin, cuckoo, swiss, key, value));
        assert((value as! u64) == ((key as! u64) ^ MAP_HASH_SEED));
    }
    for key in hits {
        var value: i64 = 0;
        assert(map_get(algorithm, robin, cuckoo, swiss, key, value));
        assert((value as! u64) == ((key as! u64) ^ MAP_HASH_SEED));
    }
    for key in misses {
        var value: i64 = 0;
        assert(!map_get(algorithm, robin, cuckoo, swiss, key, value));
    }
}

fn measure_build(algorithm: i64, keys: i64[:]) -> i64 {
    let start = clock_ns();
    var operations: i64 = 0;
    var checksum: i64 = 0;
    while clock_ns() - start < MAP_SAMPLE_NS {
        checksum += build_map(algorithm, keys);
        operations += 1;
    }
    let elapsed = clock_ns() - start;
    assert(checksum == operations * MAP_N);
    return elapsed / operations;
}

fn measure_get(algorithm: i64, robin: RobinHoodMap<i64, i64>&, cuckoo: CuckooMap<i64, i64>&, swiss: SwissMap<i64, i64>&, queries: i64[:], hit: bool) -> i64 {
    let start = clock_ns();
    var operations: i64 = 0;
    var checksum: u64 = 0;
    while clock_ns() - start < MAP_SAMPLE_NS {
        for key in queries {
            var value: i64 = 0;
            map_get(algorithm, robin, cuckoo, swiss, key, value);
            checksum += value as! u64;
            operations += 1;
        }
    }
    let elapsed = clock_ns() - start;
    if hit { assert(checksum != 0); }
    else { assert(checksum == 0); }
    return elapsed / operations;
}

fn emit_row(algorithm: u8[:], metric: u8[:], a: i64, b: i64, c: i64) {
    var out: u8[>..] = [];
    append_text(out, algorithm);
    out.push('\t');
    append_text(out, metric);
    out.push('\t');
    append_i64(out, median3(a, b, c));
    out.push('\t');
    append_i64(out, min(a, min(b, c)));
    out.push('\t');
    append_i64(out, max(a, max(b, c)));
    out.push('\n');
    write_stdout(out);
}

fn main() {
    print("algorithm\tmetric\tmedian_ns_op\tmin_ns_op\tmax_ns_op");
    let algorithms = ["RobinHood", "Cuckoo", "Swiss"];
    var keys: i64[>..] = [];
    make_keys(keys);
    var hits: i64[>..] = [];
    var misses: i64[>..] = [];
    make_queries(keys, hits, misses);

    var robin = new_robin_hood_map<i64, i64>();
    fill_robin(robin, keys);
    var cuckoo = CuckooMap<i64, i64> {};
    cuckoo_init(cuckoo);
    fill_cuckoo(cuckoo, keys);
    var swiss = SwissMap<i64, i64> {};
    new_swiss_map(swiss);
    fill_swiss(swiss, keys);

    for algorithm in algorithms.len {
        assert(build_map(algorithm, keys) == MAP_N);
        validate_map(algorithm, robin, cuckoo, swiss, keys, hits, misses);
        var builds: i64[3] = [0, 0, 0];
        for sample in 3 { builds[sample] = measure_build(algorithm, keys); }
        emit_row(algorithms[algorithm], "Build ns/map", builds[0], builds[1], builds[2]);
        var get_hits: i64[3] = [0, 0, 0];
        var get_misses: i64[3] = [0, 0, 0];
        for sample in 3 {
            get_hits[sample] = measure_get(algorithm, robin, cuckoo, swiss, hits, true);
            get_misses[sample] = measure_get(algorithm, robin, cuckoo, swiss, misses, false);
        }
        emit_row(algorithms[algorithm], "Get hit ns/op", get_hits[0], get_hits[1], get_hits[2]);
        emit_row(algorithms[algorithm], "Get miss ns/op", get_misses[0], get_misses[1], get_misses[2]);
    }
}
