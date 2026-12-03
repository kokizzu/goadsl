import std;

const MIN_COST_FLOW_MAX: i64 = 9223372036854775807;
const MIN_COST_FLOW_MIN: i64 = -9223372036854775807 - 1;

struct CostFlowInput { from: i64, to: i64, capacity: i64, cost: i64 }
struct CostFlowResidual { from: i64, to: i64, next: i64, capacity: i64, cost: i64 }
struct CostFlowQueueItem { vertex: i64, distance: i64 }

fn cost_flow_add(a: i64, b: i64, result: i64&) -> bool {
    if b > 0 && a > MIN_COST_FLOW_MAX - b { return false; }
    if b < 0 && a < MIN_COST_FLOW_MIN - b { return false; }
    result = a + b;
    return true;
}

fn cost_flow_subtract(a: i64, b: i64, result: i64&) -> bool {
    if b > 0 && a < MIN_COST_FLOW_MIN + b { return false; }
    if b < 0 && a > MIN_COST_FLOW_MAX + b { return false; }
    result = a - b;
    return true;
}

fn cost_flow_multiply_by_positive(value: i64, multiplier: i64, result: i64&) -> bool {
    if multiplier <= 0 { return false; }
    if value > 0 && value > MIN_COST_FLOW_MAX / multiplier { return false; }
    if value < 0 && value < MIN_COST_FLOW_MIN / multiplier { return false; }
    result = value * multiplier;
    return true;
}

fn cost_flow_queue_less(a: CostFlowQueueItem, b: CostFlowQueueItem) -> bool {
    return a.distance < b.distance || (a.distance == b.distance && a.vertex < b.vertex);
}

fn cost_flow_queue_push(queue: CostFlowQueueItem[>..]&, item: CostFlowQueueItem) {
    queue.push(item);
    var child = queue.len - 1;
    while child > 0 {
        let parent = (child - 1) / 2;
        if !cost_flow_queue_less(queue[child], queue[parent]) { break; }
        let previous = queue[parent];
        queue[parent] = queue[child];
        queue[child] = previous;
        child = parent;
    }
}

fn cost_flow_queue_pop(queue: CostFlowQueueItem[>..]&, result: CostFlowQueueItem&) -> bool {
    if queue.len == 0 { return false; }
    result = queue[0];
    let last = queue.pop();
    if queue.len == 0 { return true; }
    queue[0] = last;
    var parent = 0;
    loop {
        let left = parent * 2 + 1;
        if left >= queue.len { break; }
        let right = left + 1;
        var child = left;
        if right < queue.len && cost_flow_queue_less(queue[right], queue[left]) { child = right; }
        if !cost_flow_queue_less(queue[child], queue[parent]) { break; }
        let previous = queue[parent];
        queue[parent] = queue[child];
        queue[child] = previous;
        parent = child;
    }
    return true;
}

// Sends up to limit units using successive shortest paths with Bellman-Ford
// potentials followed by Dijkstra on nonnegative reduced costs. Returns false
// for invalid input, a negative-cost cycle, or arithmetic overflow. Outputs
// are changed only on success.
fn min_cost_max_flow(vertex_count: i64, input: CostFlowInput[:], source: i64, sink: i64, limit: i64, output_flow: i64&, output_cost: i64&) -> bool {
    if vertex_count < 0 || source < 0 || source >= vertex_count || sink < 0 || sink >= vertex_count || limit < 0 { return false; }
    for edge in input {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count || edge.capacity < 0 || edge.cost == MIN_COST_FLOW_MIN { return false; }
    }
    if source == sink || limit == 0 { output_flow = 0; output_cost = 0; return true; }

    var head: i64[>..] = [];
    for _ in vertex_count { head.push(-1); }
    var residual: CostFlowResidual[>..] = [];
    for edge in input {
        let forward = residual.len;
        let from_head = head[edge.from];
        let to_head = head[edge.to];
        residual.push(CostFlowResidual { from: edge.from, to: edge.to, next: from_head, capacity: edge.capacity, cost: edge.cost });
        residual.push(CostFlowResidual { from: edge.to, to: edge.from, next: to_head, capacity: 0, cost: -edge.cost });
        if edge.from == edge.to {
            residual[forward + 1].next = forward;
            head[edge.from] = forward + 1;
        } else {
            head[edge.from] = forward;
            head[edge.to] = forward + 1;
        }
    }

    var potential: i64[>..] = [];
    for _ in vertex_count { potential.push(0); }
    var pass = 0;
    while pass < vertex_count {
        var changed = false;
        for edge_index in residual.len {
            let edge = residual[edge_index];
            if edge.capacity == 0 { continue; }
            var candidate = 0;
            if !cost_flow_add(potential[edge.from], edge.cost, candidate) { return false; }
            if candidate < potential[edge.to] {
                potential[edge.to] = candidate;
                changed = true;
            }
        }
        if !changed { break; }
        if pass == vertex_count - 1 { return false; }
        pass += 1;
    }

    var flow = 0;
    var total_cost = 0;
    while flow < limit {
        var distance: i64[>..] = [];
        var reached: bool[>..] = [];
        var previous_edge: i64[>..] = [];
        for _ in vertex_count { distance.push(0); reached.push(false); previous_edge.push(-1); }
        distance[source] = 0;
        reached[source] = true;
        var queue: CostFlowQueueItem[>..] = [];
        cost_flow_queue_push(queue, CostFlowQueueItem { vertex: source, distance: 0 });
        var current: CostFlowQueueItem = CostFlowQueueItem { vertex: -1, distance: 0 };
        while cost_flow_queue_pop(queue, current) {
            if !reached[current.vertex] || current.distance != distance[current.vertex] { continue; }
            var edge_index = head[current.vertex];
            while edge_index >= 0 {
                let edge = residual[edge_index];
                if edge.capacity > 0 {
                    var reduced = 0;
                    if !cost_flow_add(edge.cost, potential[edge.from], reduced) { return false; }
                    if !cost_flow_subtract(reduced, potential[edge.to], reduced) || reduced < 0 { return false; }
                    var candidate = 0;
                    if !cost_flow_add(current.distance, reduced, candidate) { return false; }
                    if !reached[edge.to] || candidate < distance[edge.to] {
                        distance[edge.to] = candidate;
                        reached[edge.to] = true;
                        previous_edge[edge.to] = edge_index;
                        cost_flow_queue_push(queue, CostFlowQueueItem { vertex: edge.to, distance: candidate });
                    }
                }
                edge_index = edge.next;
            }
        }
        if !reached[sink] { break; }
        for vertex in vertex_count {
            if reached[vertex] {
                var updated = 0;
                if !cost_flow_add(potential[vertex], distance[vertex], updated) { return false; }
                potential[vertex] = updated;
            }
        }

        var amount = limit - flow;
        var path_cost = 0;
        var vertex = sink;
        var hops = 0;
        while vertex != source {
            let edge_index = previous_edge[vertex];
            if edge_index < 0 || hops >= vertex_count { return false; }
            let edge = residual[edge_index];
            if edge.capacity < amount { amount = edge.capacity; }
            var updated_cost = 0;
            if !cost_flow_add(path_cost, edge.cost, updated_cost) { return false; }
            path_cost = updated_cost;
            vertex = edge.from;
            hops += 1;
        }
        if amount <= 0 { return false; }
        var cost_change = 0;
        if !cost_flow_multiply_by_positive(path_cost, amount, cost_change) { return false; }
        var updated_total = 0;
        if !cost_flow_add(total_cost, cost_change, updated_total) { return false; }
        vertex = sink;
        while vertex != source {
            let edge_index = previous_edge[vertex];
            var reverse_capacity = 0;
            if !cost_flow_add(residual[edge_index ^ 1].capacity, amount, reverse_capacity) { return false; }
            residual[edge_index].capacity -= amount;
            residual[edge_index ^ 1].capacity = reverse_capacity;
            vertex = residual[edge_index].from;
        }
        flow += amount;
        total_cost = updated_total;
    }
    output_flow = flow;
    output_cost = total_cost;
    return true;
}

fn main() {
    let reroute: CostFlowInput[>..] = [
        CostFlowInput { from: 0, to: 1, capacity: 1, cost: 0 },
        CostFlowInput { from: 0, to: 2, capacity: 1, cost: 0 },
        CostFlowInput { from: 1, to: 2, capacity: 1, cost: 0 },
        CostFlowInput { from: 1, to: 3, capacity: 1, cost: 1 },
        CostFlowInput { from: 2, to: 3, capacity: 1, cost: 0 },
    ];
    var flow = -1;
    var cost = -1;
    assert(min_cost_max_flow(4, reroute, 0, 3, 2, flow, cost) && flow == 2 && cost == 1);

    let negative_edges: CostFlowInput[>..] = [
        CostFlowInput { from: 0, to: 1, capacity: 3, cost: -2 },
        CostFlowInput { from: 1, to: 2, capacity: 3, cost: 4 },
        CostFlowInput { from: 0, to: 2, capacity: 2, cost: 3 },
    ];
    assert(min_cost_max_flow(3, negative_edges, 0, 2, 4, flow, cost) && flow == 4 && cost == 9);
    assert(min_cost_max_flow(3, negative_edges, 0, 2, 1, flow, cost) && flow == 1 && cost == 2);
    assert(min_cost_max_flow(3, negative_edges, 2, 0, 5, flow, cost) && flow == 0 && cost == 0);
    assert(min_cost_max_flow(3, negative_edges, 0, 0, 5, flow, cost) && flow == 0 && cost == 0);
    let negative_path: CostFlowInput[>..] = [CostFlowInput { from: 0, to: 1, capacity: 1, cost: -5 }];
    assert(min_cost_max_flow(2, negative_path, 0, 1, 1, flow, cost) && flow == 1 && cost == -5);
    let maximum_capacity: CostFlowInput[>..] = [CostFlowInput { from: 0, to: 1, capacity: MIN_COST_FLOW_MAX, cost: 0 }];
    assert(min_cost_max_flow(2, maximum_capacity, 0, 1, MIN_COST_FLOW_MAX, flow, cost) && flow == MIN_COST_FLOW_MAX && cost == 0);

    let cycle: CostFlowInput[>..] = [
        CostFlowInput { from: 0, to: 1, capacity: 1, cost: -2 },
        CostFlowInput { from: 1, to: 0, capacity: 1, cost: 1 },
    ];
    flow = 77;
    cost = 88;
    assert(!min_cost_max_flow(3, cycle, 0, 2, 1, flow, cost) && flow == 77 && cost == 88);
    let disconnected_cycle: CostFlowInput[>..] = [
        CostFlowInput { from: 1, to: 2, capacity: 1, cost: -2 },
        CostFlowInput { from: 2, to: 1, capacity: 1, cost: 1 },
    ];
    assert(!min_cost_max_flow(4, disconnected_cycle, 0, 3, 1, flow, cost) && flow == 77 && cost == 88);
    let self_cycle: CostFlowInput[>..] = [CostFlowInput { from: 0, to: 0, capacity: 1, cost: -1 }];
    assert(!min_cost_max_flow(2, self_cycle, 0, 1, 1, flow, cost) && flow == 77 && cost == 88);
    let invalid: CostFlowInput[>..] = [CostFlowInput { from: 0, to: 1, capacity: -1, cost: 0 }];
    assert(!min_cost_max_flow(2, invalid, 0, 1, 1, flow, cost) && flow == 77 && cost == 88);
    let overflow: CostFlowInput[>..] = [CostFlowInput { from: 0, to: 1, capacity: 2, cost: MIN_COST_FLOW_MAX }];
    assert(!min_cost_max_flow(2, overflow, 0, 1, 2, flow, cost) && flow == 77 && cost == 88);
    assert(!min_cost_max_flow(2, reroute, 0, 1, -1, flow, cost) && flow == 77 && cost == 88);
    print("Goose successive-shortest-path min-cost max-flow: ok");
}
