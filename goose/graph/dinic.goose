import std;

const MAX_FLOW = 9223372036854775807;

struct FlowEdge { from: i64, to: i64, capacity: i64 }

recursive fn dinic_send(vertex: i64, sink: i64, limit: i64, level: i64[:], current_edge: i64[>..]&, to: i64[:], next_edge: i64[:], reverse: i64[:], residual: i64[>..]&) -> i64 {
    if vertex == sink { return limit; }
    while current_edge[vertex] >= 0 {
        let edge = current_edge[vertex];
        if residual[edge] > 0 && level[to[edge]] == level[vertex] + 1 {
            var available = limit;
            if residual[edge] < available { available = residual[edge]; }
            let pushed = dinic_send(to[edge], sink, available, level, current_edge, to, next_edge, reverse, residual);
            if pushed > 0 {
                residual[edge] -= pushed;
                residual[reverse[edge]] += pushed;
                return pushed;
            }
        }
        current_edge[vertex] = next_edge[edge];
    }
    return 0;
}

// Returns false for invalid vertices or capacities, or if maximum flow exceeds
// int64. The output is changed only on success.
fn dinic(vertex_count: i64, edges: FlowEdge[:], source: i64, sink: i64, max_flow: i64&) -> bool {
    if vertex_count < 0 || source < 0 || source >= vertex_count { return false; }
    if sink < 0 || sink >= vertex_count { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count || edge.capacity < 0 { return false; }
    }
    if source == sink { max_flow = 0; return true; }

    var head: i64[>..] = [];
    for _ in vertex_count { head.push(-1); }
    var to: i64[>..] = [];
    var next_edge: i64[>..] = [];
    var reverse: i64[>..] = [];
    var residual: i64[>..] = [];
    for edge in edges {
        let forward = to.len;
        to.push(edge.to);
        next_edge.push(head[edge.from]);
        reverse.push(forward + 1);
        residual.push(edge.capacity);
        head[edge.from] = forward;
        let backward = to.len;
        to.push(edge.from);
        next_edge.push(head[edge.to]);
        reverse.push(forward);
        residual.push(0);
        head[edge.to] = backward;
    }

    var level: i64[>..] = [];
    var queue: i64[>..] = [];
    var flow = 0;
    loop {
        while level.len > 0 { level.pop(); }
        for _ in vertex_count { level.push(-1); }
        level[source] = 0;
        while queue.len > 0 { queue.pop(); }
        queue.push(source);
        var queue_head = 0;
        while queue_head < queue.len {
            let vertex = queue[queue_head];
            queue_head += 1;
            var edge = head[vertex];
            while edge >= 0 {
                if residual[edge] > 0 && level[to[edge]] < 0 {
                    level[to[edge]] = level[vertex] + 1;
                    queue.push(to[edge]);
                }
                edge = next_edge[edge];
            }
        }
        if level[sink] < 0 { break; }

        var current_edge: i64[>..] = [];
        for vertex in vertex_count { current_edge.push(head[vertex]); }
        loop {
            let pushed = dinic_send(source, sink, MAX_FLOW, level, current_edge, to, next_edge, reverse, residual);
            if pushed == 0 { break; }
            if pushed > MAX_FLOW - flow { return false; }
            flow += pushed;
        }
    }
    max_flow = flow;
    return true;
}

fn main() {
    let network: FlowEdge[>..] = [
        FlowEdge { from: 0, to: 1, capacity: 16 }, FlowEdge { from: 0, to: 2, capacity: 13 },
        FlowEdge { from: 1, to: 2, capacity: 10 }, FlowEdge { from: 2, to: 1, capacity: 4 },
        FlowEdge { from: 1, to: 3, capacity: 12 }, FlowEdge { from: 3, to: 2, capacity: 9 },
        FlowEdge { from: 2, to: 4, capacity: 14 }, FlowEdge { from: 4, to: 3, capacity: 7 },
        FlowEdge { from: 3, to: 5, capacity: 20 }, FlowEdge { from: 4, to: 5, capacity: 4 },
    ];
    var flow = -1;
    assert(dinic(6, network, 0, 5, flow) && flow == 23);

    let parallel: FlowEdge[>..] = [
        FlowEdge { from: 0, to: 1, capacity: 4 }, FlowEdge { from: 0, to: 1, capacity: 3 },
        FlowEdge { from: 1, to: 0, capacity: 5 }, FlowEdge { from: 1, to: 2, capacity: 10 },
        FlowEdge { from: 1, to: 1, capacity: 99 }, FlowEdge { from: 0, to: 2, capacity: 0 },
    ];
    assert(dinic(3, parallel, 0, 2, flow) && flow == 7);
    assert(dinic(3, parallel, 1, 1, flow) && flow == 0);

    let overflow: FlowEdge[>..] = [
        FlowEdge { from: 0, to: 1, capacity: MAX_FLOW }, FlowEdge { from: 0, to: 1, capacity: 1 },
    ];
    flow = 73;
    assert(!dinic(2, overflow, 0, 1, flow) && flow == 73);
    let invalid: FlowEdge[>..] = [FlowEdge { from: 0, to: 1, capacity: -1 }];
    assert(!dinic(2, invalid, 0, 1, flow) && flow == 73);
    print("Goose Dinic maximum flow: ok");
}
