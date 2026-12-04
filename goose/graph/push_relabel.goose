import std;

const PUSH_RELABEL_MAX_FLOW: i64 = 9223372036854775807;
const PUSH_RELABEL_MAX_EXCESS: u64 = 18446744073709551615;

struct FlowEdge { from: i64, to: i64, capacity: i64 }
struct PushRelabelResidualEdge { to: i64, next: i64, capacity: i64 }

fn push_relabel_min_cut(vertex_count: i64, edges: FlowEdge[:]) -> i64 {
    var minimum = PUSH_RELABEL_MAX_FLOW;
    var subset = 0;
    let subset_count = 1 << vertex_count;
    while subset < subset_count {
        if subset & 1 != 0 && subset & (1 << (vertex_count - 1)) == 0 {
            var capacity = 0;
            for edge in edges {
                if subset & (1 << edge.from) != 0 && subset & (1 << edge.to) == 0 { capacity += edge.capacity; }
            }
            if capacity < minimum { minimum = capacity; }
        }
        subset += 1;
    }
    return minimum;
}

// Computes a maximum flow using highest-label push-relabel and the gap
// heuristic. It runs in O(V^2*sqrt(E) + V*E) time and O(V+E) auxiliary space;
// for simple directed graphs the time bound simplifies to O(V^2*sqrt(E)).
// Invalid input, excess overflow, or a flow outside int64 returns false
// without changing max_flow.
fn push_relabel(vertex_count: i64, edges: FlowEdge[:], source: i64, sink: i64, max_flow: i64&) -> bool {
    if vertex_count < 0 || source < 0 || source >= vertex_count { return false; }
    if sink < 0 || sink >= vertex_count { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count || edge.capacity < 0 { return false; }
    }
    if source == sink { max_flow = 0; return true; }

    var head: i64[>..] = [];
    for _ in vertex_count { head.push(-1); }
    var residual: PushRelabelResidualEdge[>..] = [];
    for edge in edges {
        let forward = residual.len;
        residual.push(PushRelabelResidualEdge { to: edge.to, next: head[edge.from], capacity: edge.capacity });
        head[edge.from] = forward;
        let backward = residual.len;
        residual.push(PushRelabelResidualEdge { to: edge.from, next: head[edge.to], capacity: 0 });
        head[edge.to] = backward;
    }

    let bucket_count = 2 * vertex_count + 2;
    var bucket_head: i64[>..] = [];
    var height_count: i64[>..] = [];
    for _ in bucket_count { bucket_head.push(-1); height_count.push(0); }
    var next_active: i64[>..] = [];
    var height: i64[>..] = [];
    var current_edge: i64[>..] = [];
    var excess: u64[>..] = [];
    var active: bool[>..] = [];
    for vertex in vertex_count {
        next_active.push(-1);
        height.push(0);
        current_edge.push(head[vertex]);
        excess.push(0);
        active.push(false);
    }
    height[source] = vertex_count;
    height_count[0] = vertex_count - 1;
    height_count[vertex_count] = 1;
    var highest = -1;

    // Saturate source arcs to establish a preflow. Unsigned excess allows a
    // vertex to hold more than int64 temporarily and later return it.
    var edge_id = head[source];
    while edge_id >= 0 {
        let edge = residual[edge_id];
        if edge.to != source && edge.capacity > 0 {
            let amount = edge.capacity as! u64;
            if excess[edge.to] > PUSH_RELABEL_MAX_EXCESS - amount { return false; }
            if edge.to == sink && excess[sink] > (PUSH_RELABEL_MAX_FLOW as! u64) - amount { return false; }
            residual[edge_id].capacity = 0;
            residual[edge_id ^ 1].capacity = edge.capacity;
            let was_zero = excess[edge.to] == 0;
            excess[edge.to] += amount;
            if edge.to != sink && was_zero {
                active[edge.to] = true;
                next_active[edge.to] = bucket_head[height[edge.to]];
                bucket_head[height[edge.to]] = edge.to;
                if height[edge.to] > highest { highest = height[edge.to]; }
            }
        }
        edge_id = residual[edge_id].next;
    }

    loop {
        while highest >= 0 && bucket_head[highest] < 0 { highest -= 1; }
        if highest < 0 { break; }
        let vertex = bucket_head[highest];
        bucket_head[highest] = next_active[vertex];
        next_active[vertex] = -1;
        active[vertex] = false;
        if height[vertex] != highest || excess[vertex] == 0 {
            if excess[vertex] > 0 {
                active[vertex] = true;
                next_active[vertex] = bucket_head[height[vertex]];
                bucket_head[height[vertex]] = vertex;
                if height[vertex] > highest { highest = height[vertex]; }
            }
            continue;
        }

        while excess[vertex] > 0 {
            if current_edge[vertex] >= 0 {
                let candidate_id = current_edge[vertex];
                let edge = residual[candidate_id];
                if edge.capacity == 0 || height[vertex] != height[edge.to] + 1 {
                    current_edge[vertex] = edge.next;
                    continue;
                }

                var amount = excess[vertex];
                if (edge.capacity as! u64) < amount { amount = edge.capacity as! u64; }
                if edge.to != source {
                    if excess[edge.to] > PUSH_RELABEL_MAX_EXCESS - amount { return false; }
                    if edge.to == sink && excess[sink] > (PUSH_RELABEL_MAX_FLOW as! u64) - amount { return false; }
                }
                let delta = amount as! i64;
                residual[candidate_id].capacity -= delta;
                residual[candidate_id ^ 1].capacity += delta;
                excess[vertex] -= amount;
                if edge.to != source {
                    let was_zero = excess[edge.to] == 0;
                    excess[edge.to] += amount;
                    if edge.to != sink && was_zero && !active[edge.to] {
                        active[edge.to] = true;
                        next_active[edge.to] = bucket_head[height[edge.to]];
                        bucket_head[height[edge.to]] = edge.to;
                        if height[edge.to] > highest { highest = height[edge.to]; }
                    }
                }
                continue;
            }

            var minimum_height = bucket_count;
            var scan = head[vertex];
            while scan >= 0 {
                if residual[scan].capacity > 0 && height[residual[scan].to] < minimum_height {
                    minimum_height = height[residual[scan].to];
                }
                scan = residual[scan].next;
            }
            if minimum_height == bucket_count || minimum_height + 1 >= bucket_count { return false; }
            let old_height = height[vertex];
            height_count[old_height] -= 1;
            height[vertex] = minimum_height + 1;
            height_count[height[vertex]] += 1;
            current_edge[vertex] = head[vertex];

            if old_height < vertex_count && height_count[old_height] == 0 {
                for other in vertex_count {
                    if other == source || other == sink || height[other] <= old_height || height[other] >= vertex_count { continue; }
                    height_count[height[other]] -= 1;
                    height[other] = vertex_count + 1;
                    height_count[height[other]] += 1;
                    current_edge[other] = head[other];
                }
                for bucket in bucket_count { bucket_head[bucket] = -1; }
                highest = -1;
                for other in vertex_count {
                    if active[other] && excess[other] > 0 {
                        next_active[other] = bucket_head[height[other]];
                        bucket_head[height[other]] = other;
                        if height[other] > highest { highest = height[other]; }
                    }
                }
            }
        }
    }

    max_flow = excess[sink] as! i64;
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
    assert(push_relabel(6, network, 0, 5, flow) && flow == 23);

    let parallel: FlowEdge[>..] = [
        FlowEdge { from: 0, to: 1, capacity: 4 }, FlowEdge { from: 0, to: 1, capacity: 3 },
        FlowEdge { from: 1, to: 0, capacity: 5 }, FlowEdge { from: 1, to: 2, capacity: 10 },
        FlowEdge { from: 1, to: 1, capacity: 99 }, FlowEdge { from: 0, to: 2, capacity: 0 },
    ];
    assert(push_relabel(3, parallel, 0, 2, flow) && flow == 7);
    assert(push_relabel(3, parallel, 1, 1, flow) && flow == 0);

    let temporary_excess: FlowEdge[>..] = [
        FlowEdge { from: 0, to: 1, capacity: PUSH_RELABEL_MAX_FLOW },
        FlowEdge { from: 0, to: 1, capacity: PUSH_RELABEL_MAX_FLOW },
        FlowEdge { from: 1, to: 2, capacity: 1 },
    ];
    assert(push_relabel(3, temporary_excess, 0, 2, flow) && flow == 1);

    let overflow: FlowEdge[>..] = [
        FlowEdge { from: 0, to: 1, capacity: PUSH_RELABEL_MAX_FLOW },
        FlowEdge { from: 0, to: 1, capacity: 1 },
    ];
    flow = 73;
    assert(!push_relabel(2, overflow, 0, 1, flow) && flow == 73);
    let invalid: FlowEdge[>..] = [FlowEdge { from: 0, to: 1, capacity: -1 }];
    assert(!push_relabel(2, invalid, 0, 1, flow) && flow == 73);

    // Check every directed topology on four vertices against exhaustive cuts.
    for sample in 4096 {
        var generated: FlowEdge[>..] = [];
        var edge_index = 0;
        for from in 4 {
            for to in 4 {
                if from != to {
                    if sample & (1 << edge_index) != 0 {
                        let capacity = (sample * 13 + edge_index * 7) % 8;
                        generated.push(FlowEdge { from: from, to: to, capacity: capacity });
                    }
                    edge_index += 1;
                }
            }
        }
        let expected = push_relabel_min_cut(4, generated);
        assert(push_relabel(4, generated, 0, 3, flow) && flow == expected);
    }
    print("Goose highest-label push-relabel maximum flow: ok");
}
