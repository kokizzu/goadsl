import std;
import os;

const STATIC_RMQ_SIZE: i64 = 32768;
const STATIC_RMQ_QUERIES: i64 = 2048;
const STATIC_RMQ_MAX_SPAN: i64 = 2048;
const STATIC_RMQ_SAMPLE_NS: i64 = 200000000;
const STATIC_RMQ_IDENTITY: i64 = 9223372036854775807;

struct StaticRMQQuery {
    start: i64,
    end: i64,
}

fn static_rmq_splitmix64(state: u64&) -> u64 {
    state += 0x9e3779b97f4a7c15;
    var value = state;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn static_rmq_fixture(values: i64[>..]&, queries: StaticRMQQuery[>..]&) {
    var state: u64 = 20261205;
    for index in STATIC_RMQ_SIZE {
        let high = static_rmq_splitmix64(state) & 0xffffffff;
        values.push((high as! i64) * STATIC_RMQ_SIZE + index);
    }
    for index in STATIC_RMQ_QUERIES {
        let start = (index * 7919) % (STATIC_RMQ_SIZE - STATIC_RMQ_MAX_SPAN + 1);
        let span = 1 + (index * 104729) % STATIC_RMQ_MAX_SPAN;
        queries.push(StaticRMQQuery { start: start, end: start + span });
    }
}

fn static_rmq_expected(values: i64[:], queries: StaticRMQQuery[:], expected: i64[>..]&) -> i64 {
    var sum: i64 = 0;
    for query in queries {
        var minimum = values[query.start];
        for index in query.start + 1..query.end {
            if values[index] < minimum { minimum = values[index]; }
        }
        expected.push(minimum);
        sum += minimum;
    }
    return sum;
}

fn static_rmq_median(values: i64[3]) -> i64 {
    return values[0] + values[1] + values[2] - min(values[0], min(values[1], values[2])) - max(values[0], max(values[1], values[2]));
}

fn static_rmq_append_text(out: u8[>..]&, text: u8[:]) {
    for index in text.len { out.push(text[index]); }
}

fn static_rmq_emit(name: u8[:], values: i64[3]) {
    var out: u8[>..] = [];
    static_rmq_append_text(out, "Goose"); out.push('\t');
    static_rmq_append_text(out, name); out.push('\t');
    format(out, static_rmq_median(values)); out.push('\t');
    format(out, min(values[0], min(values[1], values[2]))); out.push('\t');
    format(out, max(values[0], max(values[1], values[2]))); out.push('\n');
    write_stdout(out);
}
