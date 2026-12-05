import std;
import .sort_search;

struct InPlaceMergeItem {
    key: i64 = 0,
    position: i64 = 0,
}

fn in_place_merge_item_less(a: InPlaceMergeItem, b: InPlaceMergeItem) -> bool {
    return a.key < b.key;
}

fn in_place_merge_item_greater(a: InPlaceMergeItem, b: InPlaceMergeItem) -> bool {
    return a.key > b.key;
}

fn main() {
    var empty: i64[>..] = [];
    in_place_merge_sort(empty, less_i64);
    var singleton: i64[>..] = [7];
    in_place_merge_sort(singleton, less_i64);
    assert(singleton.len == 1 && singleton[0] == 7);

    var original: InPlaceMergeItem[>..] = [];
    for index in 257 {
        original.push(InPlaceMergeItem { key: (index * 37 + index / 7) % 23, position: index });
    }
    for threshold in [0, 1, 8, 16, 32, 64, 128, 256, 512, 32768] {
        var values = copy(original);
        in_place_merge_sort_with_threshold(values, threshold, in_place_merge_item_less);
        var seen: bool[>..] = [];
        for _ in original.len { seen.push(false); }
        for index in values.len {
            let value = values[index];
            assert(value.position >= 0 && value.position < values.len);
            assert(!seen[value.position]);
            seen[value.position] = true;
            if index > 0 {
                assert(values[index - 1].key <= value.key);
                if values[index - 1].key == value.key {
                    assert(values[index - 1].position < value.position);
                }
            }
        }
        for found in seen { assert(found); }
    }

    for threshold in [0, 8, 16, 32, 64, 128, 256, 512] {
        var values = copy(original);
        in_place_merge_symmetric_sort_with_threshold(values, threshold, in_place_merge_item_less);
        var seen: bool[>..] = [];
        for _ in original.len { seen.push(false); }
        for index in values.len {
            let value = values[index];
            assert(value.position >= 0 && value.position < values.len);
            assert(!seen[value.position]);
            seen[value.position] = true;
            if index > 0 {
                assert(values[index - 1].key <= value.key);
                if values[index - 1].key == value.key {
                    assert(values[index - 1].position < value.position);
                }
            }
        }
        for found in seen { assert(found); }
    }

    var public_sorted = copy(original);
    in_place_merge_sort(public_sorted, in_place_merge_item_less);
    for index in 1..public_sorted.len {
        assert(public_sorted[index - 1].key <= public_sorted[index].key);
        if public_sorted[index - 1].key == public_sorted[index].key {
            assert(public_sorted[index - 1].position < public_sorted[index].position);
        }
    }

    var descending = copy(original);
    in_place_merge_sort_with_threshold(descending, 32, in_place_merge_item_greater);
    for index in 1..descending.len {
        assert(descending[index - 1].key >= descending[index].key);
        if descending[index - 1].key == descending[index].key {
            assert(descending[index - 1].position < descending[index].position);
        }
    }

    var symmetric_descending = copy(original);
    in_place_merge_symmetric_sort_with_threshold(symmetric_descending, 64, in_place_merge_item_greater);
    for index in 1..symmetric_descending.len {
        assert(symmetric_descending[index - 1].key >= symmetric_descending[index].key);
        if symmetric_descending[index - 1].key == symmetric_descending[index].key {
            assert(symmetric_descending[index - 1].position < symmetric_descending[index].position);
        }
    }

    var partial: InPlaceMergeItem[>..] = [];
    partial.push(InPlaceMergeItem { key: -1, position: 0 });
    partial.push(InPlaceMergeItem { key: 1, position: 1 });
    partial.push(InPlaceMergeItem { key: 3, position: 2 });
    partial.push(InPlaceMergeItem { key: 5, position: 3 });
    partial.push(InPlaceMergeItem { key: 2, position: 4 });
    partial.push(InPlaceMergeItem { key: 3, position: 5 });
    partial.push(InPlaceMergeItem { key: 4, position: 6 });
    partial.push(InPlaceMergeItem { key: 99, position: 7 });
    var symmetric_partial = copy(partial);
    inplace_merge(partial, 1, 4, 7, 32, in_place_merge_item_less);
    assert(partial[0].key == -1 && partial[1].key == 1);
    assert(partial[2].key == 2 && partial[2].position == 4);
    assert(partial[3].key == 3 && partial[3].position == 2);
    assert(partial[4].key == 3 && partial[4].position == 5);
    assert(partial[5].key == 4 && partial[6].key == 5 && partial[7].key == 99);

    inplace_merge_symmetric(symmetric_partial, 1, 4, 7, 32, in_place_merge_item_less);
    assert(symmetric_partial[0].key == -1 && symmetric_partial[1].key == 1);
    assert(symmetric_partial[2].key == 2 && symmetric_partial[2].position == 4);
    assert(symmetric_partial[3].key == 3 && symmetric_partial[3].position == 2);
    assert(symmetric_partial[4].key == 3 && symmetric_partial[4].position == 5);
    assert(symmetric_partial[5].key == 4 && symmetric_partial[6].key == 5 && symmetric_partial[7].key == 99);
    print("Goose hybrid in-place merge sort: ok");
}
