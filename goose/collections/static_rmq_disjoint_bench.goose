import std;
import .static_rmq_bench_common;
import .disjoint_sparse_table;

fn static_rmq_disjoint_min(left: i64, right: i64) -> i64 { return min(left, right); }

fn static_rmq_disjoint_measure(index: DisjointSparseTable<i64>&, queries: StaticRMQQuery[:], expected_sum: i64) -> i64[3] {
    var samples: i64[3] = [0, 0, 0];
    for sample in 3 {
        var elapsed: i64 = 0;
        var batches: i64 = 0;
        while elapsed < STATIC_RMQ_SAMPLE_NS {
            let start = clock_ns();
            var checksum: i64 = 0;
            for query in queries {
                var value: i64 = 0;
                assert(disjoint_sparse_table_query(index, query.start, query.end, value, static_rmq_disjoint_min));
                checksum += value;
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

    var index = DisjointSparseTable<i64> {};
    assert(disjoint_sparse_table_init(index, values, STATIC_RMQ_IDENTITY, static_rmq_disjoint_min));
    for query_index in queries.len {
        var value: i64 = 0;
        assert(disjoint_sparse_table_query(index, queries[query_index].start, queries[query_index].end, value, static_rmq_disjoint_min));
        assert(value == expected[query_index]);
    }
    static_rmq_emit("Disjoint sparse table", static_rmq_disjoint_measure(index, queries, expected_sum));
}
