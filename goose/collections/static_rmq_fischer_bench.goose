import std;
import .static_rmq_bench_common;
import .fischer_heun_rmq;

fn static_rmq_fischer_measure(index: FischerHeunRMQ<i64>&, values: i64[:], queries: StaticRMQQuery[:], expected_sum: i64) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var batches: i64 = 0;
        while elapsed < STATIC_RMQ_SAMPLE_NS {
            let start = clock_ns();
            var checksum: i64 = 0;
            for query in queries {
                var minimum_index: i64 = 0;
                assert(fhrmq_min_index(index, query.start, query.end, minimum_index, fhrmq_less_i64));
                checksum += values[minimum_index];
            }
            let duration = clock_ns() - start;
            assert(checksum == expected_sum);
            elapsed += duration;
            batches += 1;
        }
        samples[sample] = elapsed / batches / queries.len;
    }
    return samples;
}

fn main() {
    var values: i64[>..] = [];
    var queries: StaticRMQQuery[>..] = [];
    var expected: i64[>..] = [];
    static_rmq_fixture(values, queries);
    let expected_sum = static_rmq_expected(values, queries, expected);

    var index = FischerHeunRMQ<i64> {};
    assert(fhrmq_init(index, values, fhrmq_less_i64));
    for query_index in queries.len {
        var minimum_index: i64 = 0;
        assert(fhrmq_min_index(index, queries[query_index].start, queries[query_index].end, minimum_index, fhrmq_less_i64));
        assert(values[minimum_index] == expected[query_index]);
    }
    static_rmq_emit("Fischer-Heun", static_rmq_fischer_measure(index, values, queries, expected_sum));
}
