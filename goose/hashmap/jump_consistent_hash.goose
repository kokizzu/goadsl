import std;

const JUMP_CONSISTENT_HASH_MAX_BUCKETS: i64 = 2147483647;

fn jump_consistent_hash(key_start: u64, bucket_count: i64) -> i64 {
    if bucket_count <= 0 || bucket_count > JUMP_CONSISTENT_HASH_MAX_BUCKETS { return -1; }

    var key = key_start;
    var bucket: i64 = -1;
    var jump: u64 = 0;
    while jump < bucket_count as! u64 {
        bucket = jump as! i64;
        key = key * 2862933555777941757 + 1;
        let denominator = ((key >> 33) + 1) as! f64;
        jump = ((bucket + 1) * (2147483648.0 / denominator)) as! u64;
    }
    return bucket;
}

fn jump_consistent_hash_test_splitmix64(value: u64) -> u64 {
    var result = value + 0x9e3779b97f4a7c15;
    result = (result ^ (result >> 30)) * 0xbf58476d1ce4e5b9;
    result = (result ^ (result >> 27)) * 0x94d049bb133111eb;
    return result ^ (result >> 31);
}

struct JumpConsistentHashFixture { key: u64, buckets: i64, want: i64 }

fn main() {
    let fixtures: JumpConsistentHashFixture[12] = [
        JumpConsistentHashFixture{key: 0, buckets: 1, want: 0},
        JumpConsistentHashFixture{key: 1, buckets: 10, want: 6},
        JumpConsistentHashFixture{key: 1, buckets: 1000, want: 549},
        JumpConsistentHashFixture{key: 1, buckets: JUMP_CONSISTENT_HASH_MAX_BUCKETS, want: 262355607},
        JumpConsistentHashFixture{key: 42, buckets: 2, want: 1},
        JumpConsistentHashFixture{key: 42, buckets: 3, want: 2},
        JumpConsistentHashFixture{key: 42, buckets: 100, want: 43},
        JumpConsistentHashFixture{key: 18446744073709551615, buckets: 100, want: 92},
        JumpConsistentHashFixture{key: 18446744073709551615, buckets: 1000, want: 313},
        JumpConsistentHashFixture{key: 0x123456789abcdef0, buckets: 10, want: 4},
        JumpConsistentHashFixture{key: 0x9e3779b97f4a7c15, buckets: 1000, want: 838},
        JumpConsistentHashFixture{key: 0x9e3779b97f4a7c15, buckets: JUMP_CONSISTENT_HASH_MAX_BUCKETS, want: 1680513372},
    ];
    for fixture in fixtures {
        assert(jump_consistent_hash(fixture.key, fixture.buckets) == fixture.want);
    }
    assert(jump_consistent_hash(42, -1) == -1);
    assert(jump_consistent_hash(42, 0) == -1);
    assert(jump_consistent_hash(42, 2147483648) == -1);

    for buckets in 1..128 {
        for sample in 4096 {
            let key = jump_consistent_hash_test_splitmix64(sample as! u64);
            let previous = jump_consistent_hash(key, buckets);
            let grown = jump_consistent_hash(key, buckets + 1);
            assert(grown == previous || grown == buckets);
        }
    }

    var counts: i64[97] = [0; 97];
    for sample in 100000 {
        let key = jump_consistent_hash_test_splitmix64(sample as! u64);
        let bucket = jump_consistent_hash(key, 97);
        assert(bucket >= 0 && bucket < 97);
        counts[bucket] += 1;
    }
    for bucket in counts.len { assert(counts[bucket] >= 900 && counts[bucket] <= 1160); }
    print("Goose Jump Consistent Hash fixtures, remapping, and distribution: ok");
}
