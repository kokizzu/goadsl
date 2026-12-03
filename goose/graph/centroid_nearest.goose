import std;

const CENTROID_MAX_TREE_SIZE: i64 = 4611686018427387903;

struct CentroidEdge { from: i64, to: i64 }
struct CentroidIncidence { vertex: i64, edge_id: i64 }
struct CentroidWalk { vertex: i64, parent: i64, distance: i64 }
struct CentroidNearestRecord { centroid: i64, distance: i64, next: i64, rank: i64 }
struct CentroidNearestPair { centroid: i64, distance: i64, record: i64 }

root struct CentroidNearest {
    length: i64 = 0,
    vertex_record: i64[>..] = [],
    records: CentroidNearestRecord[>..] = [],
    coordinate_start: i64[>..] = [],
    coordinate_count: i64[>..] = [],
    coordinates: i64[>..] = [],
    frequency: i64[>..] = [],
    fenwick_start: i64[>..] = [],
    fenwick: i64[>..] = [],
    minimum_rank: i64[>..] = [],
    active: bool[>..] = [],
}

fn centroid_nearest_append_record(records: CentroidNearestRecord[>..]&, heads: i64[>..]&, vertex: i64, centroid: i64, distance: i64) {
    let record_id = records.len;
    records.push(CentroidNearestRecord { centroid: centroid, distance: distance, next: heads[vertex], rank: -1 });
    heads[vertex] = record_id;
}

fn centroid_nearest_sort_pairs(pairs: CentroidNearestPair[>..]&, scratch: CentroidNearestPair[:], vertex_count: i64, by_distance: bool) {
    var counts: i64[>..] = [];
    for _ in vertex_count { counts.push(0); }
    for pair in pairs {
        var key = pair.centroid;
        if by_distance { key = pair.distance; }
        counts[key] += 1;
    }
    var offset = 0;
    for key in vertex_count {
        let count = counts[key];
        counts[key] = offset;
        offset += count;
    }
    for pair in pairs {
        var key = pair.centroid;
        if by_distance { key = pair.distance; }
        scratch[counts[key]] = pair;
        counts[key] += 1;
    }
    for index in pairs.len { pairs[index] = scratch[index]; }
}

// Builds a static centroid decomposition for unweighted tree distance queries.
// Each vertex can transition between active and inactive states. Invalid input
// returns false without changing the existing index.
fn centroid_nearest_init(tree: CentroidNearest&, vertex_count: i64, edges: CentroidEdge[:]) -> bool {
    if vertex_count <= 0 || edges.len != vertex_count - 1 { return false; }
    for edge in edges {
        if edge.from < 0 || edge.from >= vertex_count || edge.to < 0 || edge.to >= vertex_count { return false; }
    }

    var degree: i64[>..] = [];
    for _ in vertex_count { degree.push(0); }
    for edge in edges { degree[edge.from] += 1; degree[edge.to] += 1; }
    var offsets: i64[>..] = [0];
    for vertex in vertex_count { offsets.push(offsets[vertex] + degree[vertex]); }
    var cursor: i64[>..] = [];
    for vertex in vertex_count { cursor.push(offsets[vertex]); }
    var neighbors: i64[>..] = [];
    var edge_ids: i64[>..] = [];
    for _ in edges.len * 2 { neighbors.push(0); edge_ids.push(0); }
    for edge_index in edges.len {
        let edge = edges[edge_index];
        let first_slot = cursor[edge.from];
        neighbors[first_slot] = edge.to;
        edge_ids[first_slot] = edge_index;
        cursor[edge.from] += 1;
        let second_slot = cursor[edge.to];
        neighbors[second_slot] = edge.from;
        edge_ids[second_slot] = edge_index;
        cursor[edge.to] += 1;
    }

    var parent: i64[>..] = [];
    var parent_edge: i64[>..] = [];
    for _ in vertex_count { parent.push(-1); parent_edge.push(-1); }
    parent[0] = 0;
    var queue: i64[>..] = [0];
    var queue_head = 0;
    while queue_head < queue.len {
        let vertex = queue[queue_head];
        queue_head += 1;
        for incidence in offsets[vertex]..offsets[vertex + 1] {
            if edge_ids[incidence] == parent_edge[vertex] { continue; }
            let neighbor = neighbors[incidence];
            if parent[neighbor] >= 0 { return false; }
            parent[neighbor] = vertex;
            parent_edge[neighbor] = edge_ids[incidence];
            queue.push(neighbor);
        }
    }
    if queue.len != vertex_count { return false; }

    var record_head: i64[>..] = [];
    var blocked: bool[>..] = [];
    var walk_parent: i64[>..] = [];
    var subtree_size: i64[>..] = [];
    for _ in vertex_count {
        record_head.push(-1);
        blocked.push(false);
        walk_parent.push(-1);
        subtree_size.push(0);
    }
    var records: CentroidNearestRecord[>..] = [];
    var work: i64[>..] = [0];
    while work.len > 0 {
        let seed = work[work.len - 1];
        work.pop();
        if blocked[seed] { continue; }
        walk_parent[seed] = -1;
        var component: i64[>..] = [seed];
        var component_index = 0;
        while component_index < component.len {
            let vertex = component[component_index];
            component_index += 1;
            for incidence in offsets[vertex]..offsets[vertex + 1] {
                let neighbor = neighbors[incidence];
                if blocked[neighbor] || neighbor == walk_parent[vertex] { continue; }
                walk_parent[neighbor] = vertex;
                component.push(neighbor);
            }
        }
        for vertex in component { subtree_size[vertex] = 1; }
        var reverse_index = component.len;
        while reverse_index > 1 {
            reverse_index -= 1;
            let vertex = component[reverse_index];
            subtree_size[walk_parent[vertex]] += subtree_size[vertex];
        }
        let total = component.len;
        var centroid = -1;
        for vertex in component {
            var largest_part = total - subtree_size[vertex];
            for incidence in offsets[vertex]..offsets[vertex + 1] {
                let neighbor = neighbors[incidence];
                if !blocked[neighbor] && walk_parent[neighbor] == vertex && subtree_size[neighbor] > largest_part {
                    largest_part = subtree_size[neighbor];
                }
            }
            if largest_part <= total / 2 { centroid = vertex; break; }
        }
        if centroid < 0 { return false; }

        blocked[centroid] = true;
        centroid_nearest_append_record(records, record_head, centroid, centroid, 0);
        for incidence in offsets[centroid]..offsets[centroid + 1] {
            let neighbor = neighbors[incidence];
            if blocked[neighbor] { continue; }
            work.push(neighbor);
            var walk: CentroidWalk[>..] = [CentroidWalk { vertex: neighbor, parent: centroid, distance: 1 }];
            var walk_index = 0;
            while walk_index < walk.len {
                let current = walk[walk_index];
                walk_index += 1;
                centroid_nearest_append_record(records, record_head, current.vertex, centroid, current.distance);
                for next_incidence in offsets[current.vertex]..offsets[current.vertex + 1] {
                    let next = neighbors[next_incidence];
                    if blocked[next] || next == current.parent { continue; }
                    walk.push(CentroidWalk { vertex: next, parent: current.vertex, distance: current.distance + 1 });
                }
            }
        }
    }

    var pairs: CentroidNearestPair[>..] = [];
    for record_id in records.len {
        pairs.push(CentroidNearestPair { centroid: records[record_id].centroid, distance: records[record_id].distance, record: record_id });
    }
    var scratch: CentroidNearestPair[>..] = [];
    for _ in pairs.len { scratch.push(CentroidNearestPair { centroid: 0, distance: 0, record: 0 }); }
    centroid_nearest_sort_pairs(pairs, scratch, vertex_count, true);
    centroid_nearest_sort_pairs(pairs, scratch, vertex_count, false);

    var coordinate_start: i64[>..] = [];
    var coordinate_count: i64[>..] = [];
    for _ in vertex_count { coordinate_start.push(0); coordinate_count.push(0); }
    var coordinates: i64[>..] = [];
    var previous_centroid = -1;
    var previous_distance = -1;
    for pair in pairs {
        if pair.centroid != previous_centroid || pair.distance != previous_distance {
            if coordinate_count[pair.centroid] == 0 { coordinate_start[pair.centroid] = coordinates.len; }
            coordinates.push(pair.distance);
            coordinate_count[pair.centroid] += 1;
            previous_centroid = pair.centroid;
            previous_distance = pair.distance;
        }
        records[pair.record].rank = coordinate_count[pair.centroid] - 1;
    }

    var fenwick_start: i64[>..] = [];
    var fenwick_length = 0;
    for centroid in vertex_count {
        fenwick_start.push(fenwick_length);
        fenwick_length += coordinate_count[centroid] + 1;
        if fenwick_length > CENTROID_MAX_TREE_SIZE { return false; }
    }
    var frequency: i64[>..] = [];
    var fenwick: i64[>..] = [];
    var minimum_rank: i64[>..] = [];
    var active: bool[>..] = [];
    for _ in coordinates.len { frequency.push(0); }
    for _ in fenwick_length { fenwick.push(0); }
    for _ in vertex_count { minimum_rank.push(-1); active.push(false); }

    tree.length = vertex_count;
    tree.vertex_record = [];
    tree.records = [];
    tree.coordinate_start = [];
    tree.coordinate_count = [];
    tree.coordinates = [];
    tree.frequency = [];
    tree.fenwick_start = [];
    tree.fenwick = [];
    tree.minimum_rank = [];
    tree.active = [];
    for value in record_head { tree.vertex_record.push(value); }
    for value in records { tree.records.push(value); }
    for value in coordinate_start { tree.coordinate_start.push(value); }
    for value in coordinate_count { tree.coordinate_count.push(value); }
    for value in coordinates { tree.coordinates.push(value); }
    for value in frequency { tree.frequency.push(value); }
    for value in fenwick_start { tree.fenwick_start.push(value); }
    for value in fenwick { tree.fenwick.push(value); }
    for value in minimum_rank { tree.minimum_rank.push(value); }
    for value in active { tree.active.push(value); }
    return true;
}

fn centroid_nearest_len(tree: CentroidNearest&) -> i64 { return tree.length; }

fn centroid_nearest_valid(tree: CentroidNearest&, vertex: i64) -> bool {
    return vertex >= 0 && vertex < tree.length;
}

fn centroid_nearest_fenwick_add(tree: CentroidNearest&, centroid: i64, rank: i64, delta: i64) {
    let frequency_index = tree.coordinate_start[centroid] + rank;
    tree.frequency[frequency_index] += delta;
    var position = rank + 1;
    while position <= tree.coordinate_count[centroid] {
        tree.fenwick[tree.fenwick_start[centroid] + position] += delta;
        position += position & -position;
    }
}

fn centroid_nearest_first_active_rank(tree: CentroidNearest&, centroid: i64) -> i64 {
    let count = tree.coordinate_count[centroid];
    var position = 0;
    var prefix = 0;
    var step = 1;
    while step <= count / 2 { step *= 2; }
    while step > 0 {
        let next = position + step;
        if next <= count && prefix + tree.fenwick[tree.fenwick_start[centroid] + next] < 1 {
            position = next;
            prefix += tree.fenwick[tree.fenwick_start[centroid] + next];
        }
        step /= 2;
    }
    if position >= count { return -1; }
    return position;
}

fn centroid_nearest_activate(tree: CentroidNearest&, vertex: i64) -> bool {
    if !centroid_nearest_valid(tree, vertex) || tree.active[vertex] { return false; }
    tree.active[vertex] = true;
    var record_id = tree.vertex_record[vertex];
    while record_id >= 0 {
        let record = tree.records[record_id];
        centroid_nearest_fenwick_add(tree, record.centroid, record.rank, 1);
        if tree.minimum_rank[record.centroid] < 0 || record.rank < tree.minimum_rank[record.centroid] {
            tree.minimum_rank[record.centroid] = record.rank;
        }
        record_id = record.next;
    }
    return true;
}

fn centroid_nearest_deactivate(tree: CentroidNearest&, vertex: i64) -> bool {
    if !centroid_nearest_valid(tree, vertex) || !tree.active[vertex] { return false; }
    tree.active[vertex] = false;
    var record_id = tree.vertex_record[vertex];
    while record_id >= 0 {
        let record = tree.records[record_id];
        let slot = tree.coordinate_start[record.centroid] + record.rank;
        centroid_nearest_fenwick_add(tree, record.centroid, record.rank, -1);
        if record.rank == tree.minimum_rank[record.centroid] && tree.frequency[slot] == 0 {
            tree.minimum_rank[record.centroid] = centroid_nearest_first_active_rank(tree, record.centroid);
        }
        record_id = record.next;
    }
    return true;
}

fn centroid_nearest_is_active(tree: CentroidNearest&, vertex: i64) -> bool {
    return centroid_nearest_valid(tree, vertex) && tree.active[vertex];
}

fn centroid_nearest_distance(tree: CentroidNearest&, vertex: i64, distance: i64&) -> bool {
    if !centroid_nearest_valid(tree, vertex) { return false; }
    var nearest = -1;
    var record_id = tree.vertex_record[vertex];
    while record_id >= 0 {
        let record = tree.records[record_id];
        let rank = tree.minimum_rank[record.centroid];
        if rank >= 0 {
            let candidate = record.distance + tree.coordinates[tree.coordinate_start[record.centroid] + rank];
            if nearest < 0 || candidate < nearest { nearest = candidate; }
        }
        record_id = record.next;
    }
    if nearest < 0 { return false; }
    distance = nearest;
    return true;
}

fn centroid_nearest_brute_distance(parent: i64[:], depth: i64[:], first: i64, second: i64) -> i64 {
    var left = first;
    var right = second;
    var distance = 0;
    while depth[left] > depth[right] { left = parent[left]; distance += 1; }
    while depth[right] > depth[left] { right = parent[right]; distance += 1; }
    while left != right { left = parent[left]; right = parent[right]; distance += 2; }
    return distance;
}

fn main() {
    let edges: CentroidEdge[>..] = [
        CentroidEdge { from: 0, to: 1 }, CentroidEdge { from: 1, to: 2 },
        CentroidEdge { from: 2, to: 3 }, CentroidEdge { from: 3, to: 4 },
    ];
    var tree = CentroidNearest {};
    assert(centroid_nearest_init(tree, 5, edges));
    var distance = -1;
    assert(!centroid_nearest_distance(tree, 0, distance));
    assert(centroid_nearest_activate(tree, 4) && !centroid_nearest_activate(tree, 4));
    assert(centroid_nearest_is_active(tree, 4));
    assert(centroid_nearest_distance(tree, 0, distance) && distance == 4);
    assert(centroid_nearest_activate(tree, 2) && !centroid_nearest_activate(tree, 2));
    assert(centroid_nearest_distance(tree, 3, distance) && distance == 1);
    assert(centroid_nearest_deactivate(tree, 2) && !centroid_nearest_deactivate(tree, 2));
    assert(!centroid_nearest_is_active(tree, 2));
    assert(centroid_nearest_distance(tree, 3, distance) && distance == 1);
    assert(centroid_nearest_deactivate(tree, 4));
    assert(!centroid_nearest_distance(tree, 3, distance));
    assert(!centroid_nearest_activate(tree, -1) && !centroid_nearest_deactivate(tree, 5));

    var state = 19831205;
    for _ in 70 {
        state = (state * 1103515245 + 12345) & 2147483647;
        let vertex_count = state % 25 + 1;
        var random_edges: CentroidEdge[>..] = [];
        var parent: i64[>..] = [0];
        var depth: i64[>..] = [0];
        for vertex in vertex_count {
            if vertex == 0 { continue; }
            state = (state * 1103515245 + 12345) & 2147483647;
            let ancestor = state % vertex;
            random_edges.push(CentroidEdge { from: vertex, to: ancestor });
            parent.push(ancestor);
            depth.push(depth[ancestor] + 1);
        }
        assert(centroid_nearest_init(tree, vertex_count, random_edges));
        var active: bool[>..] = [];
        for _ in vertex_count { active.push(false); }
        for _ in 60 {
            state = (state * 1103515245 + 12345) & 2147483647;
            let changed = state % vertex_count;
            if active[changed] {
                assert(centroid_nearest_deactivate(tree, changed));
                active[changed] = false;
            } else {
                assert(centroid_nearest_activate(tree, changed));
                active[changed] = true;
            }
            for query in vertex_count {
                var expected = -1;
                for target in vertex_count {
                    if !active[target] { continue; }
                    let candidate = centroid_nearest_brute_distance(parent, depth, query, target);
                    if expected < 0 || candidate < expected { expected = candidate; }
                }
                let found = centroid_nearest_distance(tree, query, distance);
                if expected < 0 { assert(!found); }
                else { assert(found && distance == expected); }
            }
        }
    }

    let single: CentroidEdge[>..] = [];
    assert(centroid_nearest_init(tree, 1, single));
    assert(centroid_nearest_activate(tree, 0));
    assert(centroid_nearest_distance(tree, 0, distance) && distance == 0);
    let invalid: CentroidEdge[>..] = [CentroidEdge { from: 0, to: 1 }, CentroidEdge { from: 0, to: 1 }];
    let previous_length = centroid_nearest_len(tree);
    assert(!centroid_nearest_init(tree, 3, invalid));
    assert(centroid_nearest_len(tree) == previous_length && centroid_nearest_is_active(tree, 0));

    let path_size = 5000;
    var path_edges: CentroidEdge[>..] = [];
    for vertex in path_size {
        if vertex + 1 < path_size { path_edges.push(CentroidEdge { from: vertex, to: vertex + 1 }); }
    }
    assert(centroid_nearest_init(tree, path_size, path_edges));
    assert(centroid_nearest_activate(tree, path_size - 1));
    assert(centroid_nearest_distance(tree, 0, distance) && distance == path_size - 1);
    print("Goose centroid nearest-active tree: ok");
}
