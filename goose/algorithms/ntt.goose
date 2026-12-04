import std;

const NTT998244353_MOD: u64 = 998244353;
const NTT998244353_MAX_LENGTH: i64 = 8388608;

fn ntt998244353_power(base_start: u64, exponent_start: u64) -> u64 {
    var base = base_start;
    var exponent = exponent_start;
    var result: u64 = 1;
    while exponent > 0 {
        if exponent & 1 != 0 { result = result * base % NTT998244353_MOD; }
        base = base * base % NTT998244353_MOD;
        exponent >>= 1;
    }
    return result;
}

fn ntt998244353_multiply(left: u32, right: u32) -> u32 {
    return ((left as! u64 * right) % NTT998244353_MOD) as! u32;
}

fn ntt998244353_transform(values: u32[>..]&, inverse: bool) {
    let length = values.len;
    var reversed = 0;
    for index in 1..length {
        var bit = length / 2;
        while reversed & bit != 0 {
            reversed ^= bit;
            bit /= 2;
        }
        reversed ^= bit;
        if index < reversed { swap(values[index], values[reversed]); }
    }

    var stage_length = 2;
    while stage_length <= length {
        let stage_root = ntt998244353_power(3, (NTT998244353_MOD - 1) / (stage_length as! u64));
        var root = stage_root;
        if inverse { root = ntt998244353_power(stage_root, NTT998244353_MOD - 2); }
        let half = stage_length / 2;
        var start = 0;
        while start < length {
            var factor: u64 = 1;
            for offset in half {
                let even = values[start + offset] as! u64;
                let odd = ntt998244353_multiply(values[start + offset + half], factor as! u32) as! u64;
                var sum = even + odd;
                if sum >= NTT998244353_MOD { sum -= NTT998244353_MOD; }
                var difference = even;
                if difference < odd { difference += NTT998244353_MOD; }
                difference -= odd;
                values[start + offset] = sum as! u32;
                values[start + offset + half] = difference as! u32;
                factor = factor * root % NTT998244353_MOD;
            }
            start += stage_length;
        }
        stage_length *= 2;
    }
    if inverse {
        let inverse_length = ntt998244353_power(length as! u64, NTT998244353_MOD - 2);
        for index in length {
            values[index] = ntt998244353_multiply(values[index], inverse_length as! u32);
        }
    }
}

fn ntt998244353_convolution_fits(left_length: i64, right_length: i64) -> bool {
    if left_length < 0 || right_length < 0 { return false; }
    if left_length == 0 || right_length == 0 { return true; }
    if left_length > NTT998244353_MAX_LENGTH || right_length > NTT998244353_MAX_LENGTH { return false; }
    return left_length <= NTT998244353_MAX_LENGTH - right_length + 1;
}

// Returns the linear convolution modulo 998244353. Inputs are reduced modulo
// the prime; an empty input produces an empty output. The maximum output length
// is 2^23, the largest radix-2 transform supported by this modulus.
fn ntt998244353_convolution(left: u32[:], right: u32[:], output: u32[>..]&) -> bool {
    output = [];
    if !ntt998244353_convolution_fits(left.len, right.len) { return false; }
    if left.len == 0 || right.len == 0 { return true; }
    let result_length = left.len + right.len - 1;
    var transform_length = 1;
    while transform_length < result_length { transform_length *= 2; }

    var a: u32[>..] = [];
    var b: u32[>..] = [];
    for _ in transform_length { a.push(0); b.push(0); }
    for index in left.len { a[index] = (left[index] % NTT998244353_MOD) as! u32; }
    for index in right.len { b[index] = (right[index] % NTT998244353_MOD) as! u32; }
    ntt998244353_transform(a, false);
    ntt998244353_transform(b, false);
    for index in transform_length { a[index] = ntt998244353_multiply(a[index], b[index]); }
    ntt998244353_transform(a, true);
    for index in result_length { output.push(a[index]); }
    return true;
}

fn bitwise998244353_length_fits(length: i64) -> bool {
    if length < 0 || length > NTT998244353_MAX_LENGTH { return false; }
    return length == 0 || length & (length - 1) == 0;
}

fn bitwise998244353_add(left: u32, right: u32) -> u32 {
    let modulus = NTT998244353_MOD as! u32;
    let sum = left + right;
    if sum >= modulus { return sum - modulus; }
    return sum;
}

fn bitwise998244353_subtract(left: u32, right: u32) -> u32 {
    let modulus = NTT998244353_MOD as! u32;
    if left < right { return left + modulus - right; }
    return left - right;
}

fn bitwise998244353_transform(values: u32[>..]&, kind: i64, inverse: bool) -> bool {
    if !bitwise998244353_length_fits(values.len) || kind < 0 || kind > 2 { return false; }
    for index in values.len { values[index] = (values[index] % NTT998244353_MOD) as! u32; }
    let length = values.len;
    if kind == 0 {
        var half = 1;
        while half < length {
            let span = half * 2;
            var start = 0;
            while start < length {
                for offset in half {
                    let left = values[start + offset];
                    let right = values[start + half + offset];
                    values[start + offset] = bitwise998244353_add(left, right);
                    values[start + half + offset] = bitwise998244353_subtract(left, right);
                }
                start += span;
            }
            half *= 2;
        }
        if inverse && length > 0 {
            let inverse_length = ntt998244353_power(length as! u64, NTT998244353_MOD - 2) as! u32;
            for index in length { values[index] = ntt998244353_multiply(values[index], inverse_length); }
        }
        return true;
    }

    var bit = 1;
    while bit < length {
        for mask in length {
            if kind == 1 && mask & bit != 0 {
                if inverse { values[mask] = bitwise998244353_subtract(values[mask], values[mask ^ bit]); }
                else { values[mask] = bitwise998244353_add(values[mask], values[mask ^ bit]); }
            } else if kind == 2 && mask & bit == 0 {
                if inverse { values[mask] = bitwise998244353_subtract(values[mask], values[mask | bit]); }
                else { values[mask] = bitwise998244353_add(values[mask], values[mask | bit]); }
            }
        }
        bit *= 2;
    }
    return true;
}

fn bitwise998244353_convolution(left: u32[:], right: u32[:], kind: i64, output: u32[>..]&) -> bool {
    output = [];
    if left.len != right.len || !bitwise998244353_length_fits(left.len) || kind < 0 || kind > 2 { return false; }
    if left.len == 0 { return true; }
    var a: u32[>..] = [];
    var b: u32[>..] = [];
    for index in left.len {
        a.push((left[index] % NTT998244353_MOD) as! u32);
        b.push((right[index] % NTT998244353_MOD) as! u32);
    }
    assert(bitwise998244353_transform(a, kind, false));
    assert(bitwise998244353_transform(b, kind, false));
    for index in a.len { a[index] = ntt998244353_multiply(a[index], b[index]); }
    assert(bitwise998244353_transform(a, kind, true));
    for index in a.len { output.push(a[index]); }
    return true;
}

fn bitwise998244353_xor_convolution(left: u32[:], right: u32[:], output: u32[>..]&) -> bool {
    return bitwise998244353_convolution(left, right, 0, output);
}

fn bitwise998244353_or_convolution(left: u32[:], right: u32[:], output: u32[>..]&) -> bool {
    return bitwise998244353_convolution(left, right, 1, output);
}

fn bitwise998244353_and_convolution(left: u32[:], right: u32[:], output: u32[>..]&) -> bool {
    return bitwise998244353_convolution(left, right, 2, output);
}

fn bitwise998244353_naive(left: u32[:], right: u32[:], kind: i64) -> u32[>..] {
    var output: u32[>..] = [];
    for _ in left.len { output.push(0); }
    for left_index in left.len {
        for right_index in right.len {
            var target = left_index ^ right_index;
            if kind == 1 { target = left_index | right_index; }
            if kind == 2 { target = left_index & right_index; }
            let product = ntt998244353_multiply((left[left_index] % NTT998244353_MOD) as! u32, (right[right_index] % NTT998244353_MOD) as! u32);
            output[target] = bitwise998244353_add(output[target], product);
        }
    }
    return output;
}

fn bitwise998244353_check(left: u32[:], right: u32[:]) {
    for kind in 3 {
        var got: u32[>..] = [];
        assert(bitwise998244353_convolution(left, right, kind, got));
        let want = bitwise998244353_naive(left, right, kind);
        assert(got.len == want.len);
        for index in want.len { assert(got[index] == want[index]); }
    }
}

fn subset998244353_popcount(mask_start: i64) -> i64 {
    var mask = mask_start;
    var count = 0;
    while mask > 0 {
        count += mask & 1;
        mask >>= 1;
    }
    return count;
}

fn subset998244353_convolution(left: u32[:], right: u32[:], universe_bits: i64, output: u32[>..]&) -> bool {
    output = [];
    if universe_bits < 0 || universe_bits > 16 { return false; }
    let size = 1 << universe_bits;
    if left.len != size || right.len != size { return false; }
    let rank_count = universe_bits + 1;
    let table_length = rank_count * size;
    var left_ranks: u32[>..] = [];
    var right_ranks: u32[>..] = [];
    for _ in table_length { left_ranks.push(0); right_ranks.push(0); }
    for mask in size {
        let rank = subset998244353_popcount(mask);
        left_ranks[rank * size + mask] = (left[mask] % NTT998244353_MOD) as! u32;
        right_ranks[rank * size + mask] = (right[mask] % NTT998244353_MOD) as! u32;
    }

    for bit in universe_bits {
        let bit_mask = 1 << bit;
        for rank in rank_count {
            let row = rank * size;
            for mask in size {
                if mask & bit_mask != 0 {
                    let index = row + mask;
                    let parent = row + (mask ^ bit_mask);
                    left_ranks[index] = bitwise998244353_add(left_ranks[index], left_ranks[parent]);
                    right_ranks[index] = bitwise998244353_add(right_ranks[index], right_ranks[parent]);
                }
            }
        }
    }

    var products: u32[>..] = [];
    for _ in table_length { products.push(0); }
    for mask in size {
        for rank in rank_count {
            var value: u32 = 0;
            for split in (rank + 1) {
                let left_value = left_ranks[split * size + mask];
                let right_value = right_ranks[(rank - split) * size + mask];
                value = bitwise998244353_add(value, ntt998244353_multiply(left_value, right_value));
            }
            products[rank * size + mask] = value;
        }
    }

    for bit in universe_bits {
        let bit_mask = 1 << bit;
        for rank in rank_count {
            let row = rank * size;
            for mask in size {
                if mask & bit_mask != 0 {
                    let index = row + mask;
                    let parent = row + (mask ^ bit_mask);
                    products[index] = bitwise998244353_subtract(products[index], products[parent]);
                }
            }
        }
    }

    for mask in size {
        let rank = subset998244353_popcount(mask);
        output.push(products[rank * size + mask]);
    }
    return true;
}

fn subset998244353_naive(left: u32[:], right: u32[:]) -> u32[>..] {
    var output: u32[>..] = [];
    for _ in left.len { output.push(0); }
    for left_mask in left.len {
        for right_mask in right.len {
            if left_mask & right_mask == 0 {
                let target = left_mask | right_mask;
                let product = ntt998244353_multiply((left[left_mask] % NTT998244353_MOD) as! u32, (right[right_mask] % NTT998244353_MOD) as! u32);
                output[target] = bitwise998244353_add(output[target], product);
            }
        }
    }
    return output;
}

fn subset998244353_check(left: u32[:], right: u32[:], universe_bits: i64) {
    var got: u32[>..] = [];
    assert(subset998244353_convolution(left, right, universe_bits, got));
    let want = subset998244353_naive(left, right);
    assert(got.len == want.len);
    for index in want.len { assert(got[index] == want[index]); }
}

fn polynomial998244353_trim(values: u32[:], output: u32[>..]&) {
    output = [];
    var length = values.len;
    while length > 0 && values[length - 1] % NTT998244353_MOD == 0 { length -= 1; }
    for index in length { output.push((values[index] % NTT998244353_MOD) as! u32); }
}

fn polynomial998244353_divmod(dividend: u32[:], divisor: u32[:], quotient: u32[>..]&, remainder: u32[>..]&) -> bool {
    quotient = [];
    remainder = [];
    if dividend.len > 4194304 || divisor.len > 4194304 { return false; }
    var a: u32[>..] = [];
    var b: u32[>..] = [];
    polynomial998244353_trim(dividend, a);
    polynomial998244353_trim(divisor, b);
    if b.len == 0 { return false; }
    if a.len == 0 { return true; }
    if a.len < b.len { remainder = copy(a); return true; }
    if b.len == 1 {
        let inverse = ntt998244353_power(b[0], NTT998244353_MOD - 2) as! u32;
        for index in a.len { quotient.push(ntt998244353_multiply(a[index], inverse)); }
        return true;
    }

    let quotient_length = a.len - b.len + 1;
    var reversed_dividend: u32[>..] = [];
    var reversed_divisor: u32[>..] = [];
    for index in quotient_length { reversed_dividend.push(a[a.len - 1 - index]); }
    for index in b.len { reversed_divisor.push(b[b.len - 1 - index]); }
    var inverse: u32[>..] = [];
    if !ntt998244353_series_inverse(reversed_divisor, quotient_length, inverse) { return false; }
    var quotient_reversed: u32[>..] = [];
    if !ntt998244353_convolution(reversed_dividend, inverse, quotient_reversed) { return false; }
    for index in quotient_length { quotient.push(quotient_reversed[quotient_length - 1 - index]); }
    var product: u32[>..] = [];
    if !ntt998244353_convolution(quotient, b, product) { return false; }
    var raw_remainder: u32[>..] = [];
    for index in a.len {
        var product_coefficient: u32 = 0;
        if index < product.len { product_coefficient = product[index]; }
        raw_remainder.push(bitwise998244353_subtract(a[index], product_coefficient));
    }
    polynomial998244353_trim(raw_remainder, remainder);
    return remainder.len < b.len;
}

fn polynomial998244353_naive_divmod(dividend: u32[:], divisor: u32[:], quotient: u32[>..]&, remainder: u32[>..]&) {
    polynomial998244353_trim(dividend, remainder);
    var normalized_divisor: u32[>..] = [];
    polynomial998244353_trim(divisor, normalized_divisor);
    quotient = [];
    if remainder.len < normalized_divisor.len { return; }
    for _ in (remainder.len - normalized_divisor.len + 1) { quotient.push(0); }
    let inverse_leading = ntt998244353_power(normalized_divisor[normalized_divisor.len - 1], NTT998244353_MOD - 2) as! u32;
    while remainder.len >= normalized_divisor.len {
        let shift = remainder.len - normalized_divisor.len;
        let factor = ntt998244353_multiply(remainder[remainder.len - 1], inverse_leading);
        quotient[shift] = factor;
        for index in normalized_divisor.len {
            let product = ntt998244353_multiply(factor, normalized_divisor[index]);
            remainder[shift + index] = bitwise998244353_subtract(remainder[shift + index], product);
        }
        var trimmed: u32[>..] = [];
        polynomial998244353_trim(remainder, trimmed);
        remainder = copy(trimmed);
    }
    var trimmed_quotient: u32[>..] = [];
    polynomial998244353_trim(quotient, trimmed_quotient);
    quotient = copy(trimmed_quotient);
}

root struct PolynomialProductTree998244353 {
    point_count: i64 = 0,
    base: i64 = 0,
    offsets: i64[>..] = [],
    lengths: i64[>..] = [],
    coefficients: u32[>..] = [],
    workspace_offsets: i64[>..] = [],
    workspace_capacities: i64[>..] = [],
    workspace: u32[>..] = [],
}

fn polynomial998244353_product_tree_init(tree: PolynomialProductTree998244353&, points: u32[:]) -> bool {
    if points.len > 1048576 { return false; }
    tree.point_count = points.len;
    tree.base = 1;
    while tree.base < points.len { tree.base *= 2; }
    let node_count = tree.base * 2;
    tree.offsets = [];
    tree.lengths = [];
    for _ in node_count { tree.offsets.push(0); tree.lengths.push(0); }
    for index in tree.base {
        if index < points.len { tree.lengths[tree.base + index] = 2; }
        else { tree.lengths[tree.base + index] = 1; }
    }
    var node = tree.base - 1;
    while node > 0 {
        tree.lengths[node] = tree.lengths[node * 2] + tree.lengths[node * 2 + 1] - 1;
        node -= 1;
    }
    var total_length = 0;
    for node in 1..node_count {
        tree.offsets[node] = total_length;
        total_length += tree.lengths[node];
    }
    tree.coefficients = [];
    for _ in total_length { tree.coefficients.push(0); }
    for index in tree.base {
        let node_index = tree.base + index;
        let offset = tree.offsets[node_index];
        if index < points.len {
            let point = (points[index] % NTT998244353_MOD) as! u32;
            if point != 0 { tree.coefficients[offset] = (NTT998244353_MOD - point) as! u32; }
            tree.coefficients[offset + 1] = 1;
        } else {
            tree.coefficients[offset] = 1;
        }
    }
    node = tree.base - 1;
    while node > 0 {
        var left: u32[>..] = [];
        var right: u32[>..] = [];
        let left_node = node * 2;
        let right_node = left_node + 1;
        for index in tree.lengths[left_node] { left.push(tree.coefficients[tree.offsets[left_node] + index]); }
        for index in tree.lengths[right_node] { right.push(tree.coefficients[tree.offsets[right_node] + index]); }
        var product: u32[>..] = [];
        if !ntt998244353_convolution(left, right, product) || product.len != tree.lengths[node] { return false; }
        for index in product.len { tree.coefficients[tree.offsets[node] + index] = product[index]; }
        node -= 1;
    }
    return true;
}

fn polynomial998244353_horner(coefficients: u32[:], point_start: u32) -> u32 {
    let point = (point_start % NTT998244353_MOD) as! u32;
    var value: u32 = 0;
    var index = coefficients.len;
    while index > 0 {
        index -= 1;
        value = bitwise998244353_add(ntt998244353_multiply(value, point), (coefficients[index] % NTT998244353_MOD) as! u32);
    }
    return value;
}

fn polynomial998244353_workspace_init(tree: PolynomialProductTree998244353&, coefficients: u32[:]) {
    var height = 0;
    var width = tree.base;
    while width > 1 { width /= 2; height += 1; }

    tree.workspace_offsets = [];
    tree.workspace_capacities = [];
    var total_length = 0;
    var parent_node = 1;
    for depth in (height + 1) {
        var capacity = coefficients.len;
        if depth > 0 {
            capacity = tree.lengths[parent_node] - 1;
            parent_node *= 2;
        }
        tree.workspace_offsets.push(total_length);
        tree.workspace_capacities.push(capacity);
        total_length += capacity;
    }
    tree.workspace = [];
    for _ in total_length { tree.workspace.push(0); }
    for index in coefficients.len { tree.workspace[index] = coefficients[index]; }
}

fn polynomial998244353_reduce_workspace(tree: PolynomialProductTree998244353&, source_start: i64, source_length: i64, node: i64, output_depth: i64, result_length: i64&) -> bool {
    result_length = 0;
    var dividend: u32[>..] = [];
    for index in source_length { dividend.push(tree.workspace[source_start + index]); }
    var divisor: u32[>..] = [];
    for index in tree.lengths[node] { divisor.push(tree.coefficients[tree.offsets[node] + index]); }

    var quotient: u32[>..] = [];
    var remainder: u32[>..] = [];
    if dividend.len >= divisor.len {
        if !polynomial998244353_divmod(dividend, divisor, quotient, remainder) { return false; }
    } else {
        polynomial998244353_trim(dividend, remainder);
    }
    if remainder.len > tree.workspace_capacities[output_depth] { return false; }
    let destination = tree.workspace_offsets[output_depth];
    for index in remainder.len { tree.workspace[destination + index] = remainder[index]; }
    result_length = remainder.len;
    return true;
}

recursive fn polynomial998244353_evaluate_tree(tree: PolynomialProductTree998244353&, polynomial_length: i64, points: u32[:], node: i64, low: i64, high: i64, depth: i64, values: u32[>..]&) -> bool {
    if low >= tree.point_count { return true; }
    var active_high = high;
    if active_high > tree.point_count { active_high = tree.point_count; }
    if active_high - low == 1 {
        let point = (points[low] % NTT998244353_MOD) as! u32;
        var value: u32 = 0;
        var index = polynomial_length;
        let polynomial_start = tree.workspace_offsets[depth];
        while index > 0 {
            index -= 1;
            value = bitwise998244353_add(ntt998244353_multiply(value, point), tree.workspace[polynomial_start + index]);
        }
        values[low] = value;
        return true;
    }
    var remainder_length = 0;
    if !polynomial998244353_reduce_workspace(tree, tree.workspace_offsets[depth], polynomial_length, node, depth + 1, remainder_length) { return false; }
    let middle = low + (high - low) / 2;
    return polynomial998244353_evaluate_tree(tree, remainder_length, points, node * 2, low, middle, depth + 1, values)
        && polynomial998244353_evaluate_tree(tree, remainder_length, points, node * 2 + 1, middle, high, depth + 1, values);
}

fn polynomial998244353_evaluate_many(coefficients: u32[:], points: u32[:], output: u32[>..]&) -> bool {
    output = [];
    if coefficients.len > 4194304 || points.len > 1048576 { return false; }
    if points.len == 0 { return true; }
    var tree = PolynomialProductTree998244353 {};
    if !polynomial998244353_product_tree_init(tree, points) { return false; }
    var polynomial: u32[>..] = [];
    polynomial998244353_trim(coefficients, polynomial);
    polynomial998244353_workspace_init(tree, polynomial);
    for _ in points.len { output.push(0); }
    return polynomial998244353_evaluate_tree(tree, polynomial.len, points, 1, 0, tree.base, 0, output);
}

fn polynomial998244353_interpolate(points: u32[:], values: u32[:], output: u32[>..]&) -> bool {
    output = [];
    if points.len != values.len || points.len > 1048576 { return false; }
    if points.len == 0 { return true; }

    var tree = PolynomialProductTree998244353 {};
    if !polynomial998244353_product_tree_init(tree, points) { return false; }
    var root: u32[>..] = [];
    for index in tree.lengths[1] { root.push(tree.coefficients[tree.offsets[1] + index]); }
    var derivative: u32[>..] = [];
    ntt998244353_series_derivative(root, derivative);
    polynomial998244353_workspace_init(tree, derivative);
    var derivative_values: u32[>..] = [];
    for _ in points.len { derivative_values.push(0); }
    if !polynomial998244353_evaluate_tree(tree, derivative.len, points, 1, 0, tree.base, 0, derivative_values) { return false; }

    // Batch-invert P'(x_i), rejecting repeated points with a zero denominator.
    var prefix_products: u32[>..] = [];
    var product: u32 = 1;
    for index in points.len {
        let denominator = derivative_values[index];
        if denominator == 0 { return false; }
        prefix_products.push(product);
        product = ntt998244353_multiply(product, denominator);
    }
    var inverse_product = ntt998244353_power(product, NTT998244353_MOD - 2) as! u32;
    var weights: u32[>..] = [];
    for _ in points.len { weights.push(0); }
    for index in points.len {
        let reverse_index = points.len - 1 - index;
        let inverse_derivative = ntt998244353_multiply(inverse_product, prefix_products[reverse_index]);
        inverse_product = ntt998244353_multiply(inverse_product, derivative_values[reverse_index]);
        weights[reverse_index] = ntt998244353_multiply((values[reverse_index] % NTT998244353_MOD) as! u32, inverse_derivative);
    }

    // Store one partial polynomial per tree node in a flat coefficient buffer.
    // Capacity at each node equals its product-tree degree (the point count).
    let node_count = tree.base * 2;
    var interpolation_offsets: i64[>..] = [];
    var interpolation_lengths: i64[>..] = [];
    var total_capacity: i64 = 0;
    for node in node_count {
        interpolation_offsets.push(total_capacity);
        interpolation_lengths.push(0);
        if node > 0 { total_capacity += tree.lengths[node] - 1; }
    }
    var interpolation_coefficients: u32[>..] = [];
    for _ in total_capacity { interpolation_coefficients.push(0); }
    for index in points.len {
        let node = tree.base + index;
        if weights[index] != 0 {
            interpolation_lengths[node] = 1;
            interpolation_coefficients[interpolation_offsets[node]] = weights[index];
        }
    }

    var node = tree.base - 1;
    while node > 0 {
        let left_node = node * 2;
        let right_node = left_node + 1;
        let left_count = tree.lengths[left_node] - 1;
        let right_count = tree.lengths[right_node] - 1;
        let destination = interpolation_offsets[node];
        if left_count == 0 {
            let source = interpolation_offsets[right_node];
            let source_length = interpolation_lengths[right_node];
            for index in source_length { interpolation_coefficients[destination + index] = interpolation_coefficients[source + index]; }
            interpolation_lengths[node] = source_length;
        } else if right_count == 0 {
            let source = interpolation_offsets[left_node];
            let source_length = interpolation_lengths[left_node];
            for index in source_length { interpolation_coefficients[destination + index] = interpolation_coefficients[source + index]; }
            interpolation_lengths[node] = source_length;
        } else {
            var left_interpolant: u32[>..] = [];
            var right_interpolant: u32[>..] = [];
            for index in interpolation_lengths[left_node] { left_interpolant.push(interpolation_coefficients[interpolation_offsets[left_node] + index]); }
            for index in interpolation_lengths[right_node] { right_interpolant.push(interpolation_coefficients[interpolation_offsets[right_node] + index]); }
            var left_product: u32[>..] = [];
            var right_product: u32[>..] = [];
            for index in tree.lengths[left_node] { left_product.push(tree.coefficients[tree.offsets[left_node] + index]); }
            for index in tree.lengths[right_node] { right_product.push(tree.coefficients[tree.offsets[right_node] + index]); }
            var left_term: u32[>..] = [];
            var right_term: u32[>..] = [];
            if left_interpolant.len > 0 && !ntt998244353_convolution(left_interpolant, right_product, left_term) { return false; }
            if right_interpolant.len > 0 && !ntt998244353_convolution(right_interpolant, left_product, right_term) { return false; }
            var combined_length = left_term.len;
            if combined_length < right_term.len { combined_length = right_term.len; }
            if combined_length > left_count + right_count { return false; }
            for index in combined_length {
                var coefficient: u32 = 0;
                if index < left_term.len { coefficient = left_term[index]; }
                if index < right_term.len { coefficient = bitwise998244353_add(coefficient, right_term[index]); }
                interpolation_coefficients[destination + index] = coefficient;
            }
            while combined_length > 0 && interpolation_coefficients[destination + combined_length - 1] == 0 { combined_length -= 1; }
            interpolation_lengths[node] = combined_length;
        }
        node -= 1;
    }
    for index in interpolation_lengths[1] { output.push(interpolation_coefficients[interpolation_offsets[1] + index]); }
    return true;
}

fn ntt998244353_series_derivative(coefficients: u32[:], output: u32[>..]&) {
    output = [];
    if coefficients.len < 2 { return; }
    for degree in 1..coefficients.len {
        let scalar = (degree as! u64 % NTT998244353_MOD) as! u32;
        output.push(ntt998244353_multiply((coefficients[degree] % NTT998244353_MOD) as! u32, scalar));
    }
}

fn ntt998244353_series_integral_fits(length: i64) -> bool {
    return length >= 0 && (length as! u64) < NTT998244353_MOD;
}

fn ntt998244353_series_integral(coefficients: u32[:], output: u32[>..]&) -> bool {
    output = [];
    if !ntt998244353_series_integral_fits(coefficients.len) { return false; }
    output.push(0);
    var inverses: u32[>..] = [];
    for _ in (coefficients.len + 1) { inverses.push(0); }
    if coefficients.len > 0 { inverses[1] = 1; }
    for degree in coefficients.len {
        let denominator = degree + 1;
        if denominator > 1 {
            let denominator_u64 = denominator as! u64;
            let remainder = (NTT998244353_MOD % denominator_u64) as! i64;
            let product = (NTT998244353_MOD / denominator_u64) * inverses[remainder] % NTT998244353_MOD;
            inverses[denominator] = ((NTT998244353_MOD - product) % NTT998244353_MOD) as! u32;
        }
        let coefficient = (coefficients[degree] % NTT998244353_MOD) as! u32;
        output.push(ntt998244353_multiply(coefficient, inverses[denominator]));
    }
    return true;
}

// Newton iteration doubles the known precision using B <- B * (2 - A*B).
// The 2^22 limit keeps each intermediate linear convolution within the NTT's
// maximum transform length of 2^23.
fn ntt998244353_series_inverse(coefficients: u32[:], requested_length: i64, output: u32[>..]&) -> bool {
    output = [];
    if requested_length < 0 || requested_length > 4194304 { return false; }
    if requested_length == 0 { return true; }
    if coefficients.len == 0 || coefficients[0] % NTT998244353_MOD == 0 { return false; }

    output.push(ntt998244353_power(coefficients[0] % NTT998244353_MOD, NTT998244353_MOD - 2) as! u32);
    while output.len < requested_length {
        var next_length = output.len * 2;
        if next_length > requested_length { next_length = requested_length; }
        var prefix_length = coefficients.len;
        if prefix_length > next_length { prefix_length = next_length; }
        var prefix: u32[>..] = [];
        for index in prefix_length {
            prefix.push((coefficients[index] % NTT998244353_MOD) as! u32);
        }

        var product: u32[>..] = [];
        if !ntt998244353_convolution(prefix, output, product) { return false; }
        var correction: u32[>..] = [];
        for index in next_length {
            var value: u64 = 0;
            if index < product.len { value = product[index]; }
            if index == 0 {
                correction.push(((2 + NTT998244353_MOD - value) % NTT998244353_MOD) as! u32);
            } else {
                correction.push(((NTT998244353_MOD - value) % NTT998244353_MOD) as! u32);
            }
        }
        var updated: u32[>..] = [];
        if !ntt998244353_convolution(output, correction, updated) { return false; }
        output = [];
        for index in next_length { output.push(updated[index]); }
    }
    return true;
}

fn ntt998244353_series_log(coefficients: u32[:], requested_length: i64, output: u32[>..]&) -> bool {
    output = [];
    if requested_length < 0 || requested_length > 4194304 { return false; }
    if requested_length == 0 { return true; }
    if coefficients.len == 0 || coefficients[0] % NTT998244353_MOD != 1 { return false; }
    output.push(0);
    if requested_length == 1 { return true; }

    var prefix_length = coefficients.len;
    if prefix_length > requested_length { prefix_length = requested_length; }
    var prefix: u32[>..] = [];
    for index in prefix_length { prefix.push((coefficients[index] % NTT998244353_MOD) as! u32); }
    var derivative: u32[>..] = [];
    ntt998244353_series_derivative(prefix, derivative);
    var inverse: u32[>..] = [];
    if !ntt998244353_series_inverse(prefix, requested_length - 1, inverse) { return false; }
    var product: u32[>..] = [];
    if !ntt998244353_convolution(derivative, inverse, product) { return false; }
    var product_length = product.len;
    if product_length > requested_length - 1 { product_length = requested_length - 1; }
    var truncated_product: u32[>..] = [];
    for index in product_length { truncated_product.push(product[index]); }
    var integral: u32[>..] = [];
    if !ntt998244353_series_integral(truncated_product, integral) { return false; }
    output = [];
    for index in requested_length {
        if index < integral.len { output.push(integral[index]); }
        else { output.push(0); }
    }
    return true;
}

fn ntt998244353_series_exp(coefficients: u32[:], requested_length: i64, output: u32[>..]&) -> bool {
    output = [];
    if requested_length < 0 || requested_length > 4194304 { return false; }
    if requested_length == 0 { return true; }
    if coefficients.len > 0 && coefficients[0] % NTT998244353_MOD != 0 { return false; }
    output.push(1);
    while output.len < requested_length {
        var next_length = output.len * 2;
        if next_length > requested_length { next_length = requested_length; }
        var logarithm: u32[>..] = [];
        if !ntt998244353_series_log(output, next_length, logarithm) { return false; }
        var correction: u32[>..] = [];
        for index in next_length {
            var value: u64 = 0;
            if index < coefficients.len { value = coefficients[index] % NTT998244353_MOD; }
            value = (value + NTT998244353_MOD - logarithm[index]) % NTT998244353_MOD;
            if index == 0 { value = (value + 1) % NTT998244353_MOD; }
            correction.push(value as! u32);
        }
        var updated: u32[>..] = [];
        if !ntt998244353_convolution(output, correction, updated) { return false; }
        output = [];
        for index in next_length { output.push(updated[index]); }
    }
    return true;
}

fn ntt998244353_recurrence_order_fits(order: i64) -> bool {
    return order > 0 && order <= NTT998244353_MAX_LENGTH / 2 - 1;
}

// Bostan-Mori extracts a term from the rational generating function P/Q.
// The recurrence coefficients use a[n] = c[0]a[n-1] + ... + c[k-1]a[n-k].
fn ntt998244353_linear_recurrence_nth(initial: u32[:], recurrence: u32[:], n_start: u64, answer: u32&) -> bool {
    answer = 0;
    if initial.len == 0 || initial.len != recurrence.len { return false; }
    let order = initial.len;
    if n_start < order as! u64 {
        answer = (initial[n_start as! i64] % NTT998244353_MOD) as! u32;
        return true;
    }
    if !ntt998244353_recurrence_order_fits(order) { return false; }

    var denominator: u32[>..] = [1];
    for index in order {
        denominator.push(((NTT998244353_MOD - recurrence[index] % NTT998244353_MOD) % NTT998244353_MOD) as! u32);
    }
    var initial_product: u32[>..] = [];
    if !ntt998244353_convolution(initial, denominator, initial_product) { return false; }
    var numerator: u32[>..] = [];
    for degree in order { numerator.push(initial_product[degree]); }

    var n = n_start;
    while n > 0 {
        var reflected: u32[>..] = [];
        for degree in denominator.len {
            if degree & 1 == 0 { reflected.push(denominator[degree]); }
            else { reflected.push(((NTT998244353_MOD - denominator[degree]) % NTT998244353_MOD) as! u32); }
        }
        var numerator_product: u32[>..] = [];
        var denominator_product: u32[>..] = [];
        if !ntt998244353_convolution(numerator, reflected, numerator_product) { return false; }
        if !ntt998244353_convolution(denominator, reflected, denominator_product) { return false; }
        let parity = (n & 1) as! i64;
        var next_numerator: u32[>..] = [];
        for index in order {
            let coefficient = index * 2 + parity;
            if coefficient < numerator_product.len { next_numerator.push(numerator_product[coefficient]); }
            else { next_numerator.push(0); }
        }
        var next_denominator: u32[>..] = [];
        for index in (order + 1) {
            let coefficient = index * 2;
            if coefficient < denominator_product.len { next_denominator.push(denominator_product[coefficient]); }
            else { next_denominator.push(0); }
        }
        numerator = copy(next_numerator);
        denominator = copy(next_denominator);
        n >>= 1;
    }
    answer = numerator[0];
    return true;
}

fn ntt998244353_berlekamp_massey(sequence: u32[:], recurrence: u32[>..]&) {
    recurrence = [];
    var connection: u32[>..] = [1];
    var previous: u32[>..] = [1];
    var length = 0;
    var shift = 1;
    var previous_discrepancy: u32 = 1;
    for position in sequence.len {
        var discrepancy = (sequence[position] % NTT998244353_MOD) as! u32;
        var degree = 1;
        while degree <= length {
            let product = ntt998244353_multiply(connection[degree], (sequence[position - degree] % NTT998244353_MOD) as! u32);
            discrepancy = ((discrepancy as! u64 + product) % NTT998244353_MOD) as! u32;
            degree += 1;
        }
        if discrepancy == 0 { shift += 1; continue; }

        let old_connection = copy(connection);
        let factor = ntt998244353_multiply(discrepancy, ntt998244353_power(previous_discrepancy, NTT998244353_MOD - 2) as! u32);
        let required_length = previous.len + shift;
        while connection.len < required_length { connection.push(0); }
        for index in previous.len {
            let at = index + shift;
            let subtract = ntt998244353_multiply(factor, previous[index]);
            connection[at] = ((connection[at] + NTT998244353_MOD - subtract) % NTT998244353_MOD) as! u32;
        }

        if 2 * length <= position {
            length = position + 1 - length;
            previous = copy(old_connection);
            previous_discrepancy = discrepancy;
            shift = 1;
        } else {
            shift += 1;
        }
    }
    for degree in length {
        recurrence.push(((NTT998244353_MOD - connection[degree + 1]) % NTT998244353_MOD) as! u32);
    }
}

fn ntt998244353_direct_recurrence(initial: u32[:], recurrence: u32[:], n: i64) -> u32 {
    var sequence: u32[>..] = [];
    for index in (n + 1) { sequence.push(0); }
    for index in initial.len {
        if index <= n { sequence[index] = (initial[index] % NTT998244353_MOD) as! u32; }
    }
    var index = initial.len;
    while index <= n {
        var value: u64 = 0;
        for offset in recurrence.len {
            let coefficient = (recurrence[offset] % NTT998244353_MOD) as! u32;
            let term = ntt998244353_multiply(coefficient, sequence[index - offset - 1]);
            value = (value + term) % NTT998244353_MOD;
        }
        sequence[index] = value as! u32;
        index += 1;
    }
    return sequence[n];
}

struct NTTFibPair { first: u64, second: u64 }

recursive fn ntt998244353_fibonacci_pair(n: u64) -> NTTFibPair {
    if n == 0 { return NTTFibPair{first: 0, second: 1}; }
    let pair = ntt998244353_fibonacci_pair(n >> 1);
    let twice = (2 * pair.second + NTT998244353_MOD - pair.first) % NTT998244353_MOD;
    let c = pair.first * twice % NTT998244353_MOD;
    let d = (pair.first * pair.first + pair.second * pair.second) % NTT998244353_MOD;
    if n & 1 == 0 { return NTTFibPair{first: c, second: d}; }
    return NTTFibPair{first: d, second: (c + d) % NTT998244353_MOD};
}

fn ntt998244353_schoolbook(left: u32[:], right: u32[:]) -> u32[>..] {
    var result: u32[>..] = [];
    if left.len == 0 || right.len == 0 { return result; }
    for _ in (left.len + right.len - 1) { result.push(0); }
    for left_index in left.len {
        for right_index in right.len {
            let a = left[left_index] % NTT998244353_MOD;
            let b = right[right_index] % NTT998244353_MOD;
            let position = left_index + right_index;
            result[position] = ((result[position] + a * b) % NTT998244353_MOD) as! u32;
        }
    }
    return result;
}

fn ntt998244353_check(left: u32[:], right: u32[:]) {
    var got: u32[>..] = [];
    assert(ntt998244353_convolution(left, right, got));
    let want = ntt998244353_schoolbook(left, right);
    assert(got.len == want.len);
    for index in want.len { assert(got[index] == want[index]); }
}

fn ntt998244353_series_check_inverse(coefficients: u32[:], length: i64) {
    var inverse: u32[>..] = [];
    assert(ntt998244353_series_inverse(coefficients, length, inverse));
    var prefix: u32[>..] = [];
    var prefix_length = coefficients.len;
    if prefix_length > inverse.len { prefix_length = inverse.len; }
    for index in prefix_length { prefix.push(coefficients[index]); }
    var product: u32[>..] = [];
    assert(ntt998244353_convolution(prefix, inverse, product));
    for degree in inverse.len {
        var value: u32 = 0;
        if degree < product.len { value = product[degree]; }
        if degree == 0 { assert(value == 1); }
        else { assert(value == 0); }
    }
}

fn ntt998244353_test_random(state: u64&) -> u64 {
    state += 0x9e3779b97f4a7c15;
    var value = state;
    value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9;
    value = (value ^ (value >> 27)) * 0x94d049bb133111eb;
    return value ^ (value >> 31);
}

fn main() {
    let left: u32[>..] = [1, 2, 3];
    let right: u32[>..] = [4, 5];
    let expected: u32[>..] = [4, 13, 22, 15];
    var got: u32[>..] = [];
    assert(ntt998244353_convolution(left, right, got) && got.len == expected.len);
    for index in expected.len { assert(got[index] == expected[index]); }
    ntt998244353_check(left, right);

    let series: u32[>..] = [7, 2, 3, 998244357];
    var derivative: u32[>..] = [];
    ntt998244353_series_derivative(series, derivative);
    let derivative_expected: u32[>..] = [2, 6, 12];
    assert(derivative.len == derivative_expected.len);
    for index in derivative.len { assert(derivative[index] == derivative_expected[index]); }
    var integral: u32[>..] = [];
    assert(ntt998244353_series_integral(derivative, integral));
    let integral_expected: u32[>..] = [0, 2, 3, 4];
    assert(integral.len == integral_expected.len);
    for index in integral.len { assert(integral[index] == integral_expected[index]); }
    let inverse_series: u32[>..] = [1, 1];
    var inverse_expected: u32[>..] = [1, 998244352, 1, 998244352, 1, 998244352, 1, 998244352];
    var inverse: u32[>..] = [];
    assert(ntt998244353_series_inverse(inverse_series, 8, inverse));
    assert(inverse.len == inverse_expected.len);
    for index in inverse.len { assert(inverse[index] == inverse_expected[index]); }
    ntt998244353_series_check_inverse(inverse_series, 8);
    let constant_series: u32[>..] = [2];
    ntt998244353_series_check_inverse(constant_series, 4);
    let no_series: u32[>..] = [];
    assert(!ntt998244353_series_inverse(no_series, 2, inverse));
    let zero_constant: u32[>..] = [0, 1];
    assert(!ntt998244353_series_inverse(zero_constant, 2, inverse));
    assert(!ntt998244353_series_inverse(inverse_series, -1, inverse));
    assert(!ntt998244353_series_inverse(inverse_series, 4194305, inverse));
    assert(ntt998244353_series_integral_fits(998244352));
    assert(!ntt998244353_series_integral_fits(998244353));
    let log_input: u32[>..] = [1, 1];
    let log_expected: u32[>..] = [0, 1, 499122176, 332748118, 249561088];
    var logarithm: u32[>..] = [];
    assert(ntt998244353_series_log(log_input, 5, logarithm));
    assert(logarithm.len == log_expected.len);
    for index in logarithm.len { assert(logarithm[index] == log_expected[index]); }
    let exp_input: u32[>..] = [0, 1];
    let exp_expected: u32[>..] = [1, 1, 499122177, 166374059, 291154603];
    var exponential: u32[>..] = [];
    assert(ntt998244353_series_exp(exp_input, 5, exponential));
    assert(exponential.len == exp_expected.len);
    for index in exponential.len { assert(exponential[index] == exp_expected[index]); }
    let empty_exp_input: u32[>..] = [];
    assert(ntt998244353_series_exp(empty_exp_input, 4, exponential));
    assert(exponential.len == 4 && exponential[0] == 1 && exponential[1] == 0 && exponential[2] == 0 && exponential[3] == 0);
    assert(!ntt998244353_series_log(no_series, 4, logarithm));
    let invalid_log_input: u32[>..] = [2];
    assert(!ntt998244353_series_log(invalid_log_input, 4, logarithm));
    let invalid_exp_input: u32[>..] = [1];
    assert(!ntt998244353_series_exp(invalid_exp_input, 4, exponential));
    assert(ntt998244353_series_log(no_series, 0, logarithm) && logarithm.len == 0);
    assert(ntt998244353_series_exp(invalid_exp_input, 0, exponential) && exponential.len == 0);

    var series_state: u64 = 20261205;
    for trial in 300 {
        var random_series: u32[>..] = [];
        let input_length = (ntt998244353_test_random(series_state) % 100) as! i64;
        for _ in input_length { random_series.push(ntt998244353_test_random(series_state) as! u32); }
        if random_series.len == 0 { random_series.push(1); }
        if random_series[0] % NTT998244353_MOD == 0 { random_series[0] = 1; }
        var random_derivative: u32[>..] = [];
        ntt998244353_series_derivative(random_series, random_derivative);
        var random_integral: u32[>..] = [];
        assert(ntt998244353_series_integral(random_derivative, random_integral));
        assert(random_integral.len == random_series.len);
        for degree in random_series.len {
            if degree == 0 { assert(random_integral[degree] == 0); }
            else { assert(random_integral[degree] == (random_series[degree] % NTT998244353_MOD) as! u32); }
        }
        let output_length = (ntt998244353_test_random(series_state) % 128 + 1) as! i64;
        ntt998244353_series_check_inverse(random_series, output_length);

        var unit_series: u32[>..] = [1];
        for _ in input_length { unit_series.push(ntt998244353_test_random(series_state) as! u32); }
        var unit_log: u32[>..] = [];
        var unit_recovered: u32[>..] = [];
        assert(ntt998244353_series_log(unit_series, output_length, unit_log));
        assert(ntt998244353_series_exp(unit_log, output_length, unit_recovered));
        for degree in output_length {
            var expected_value: u32 = 0;
            if degree < unit_series.len { expected_value = (unit_series[degree] % NTT998244353_MOD) as! u32; }
            assert(unit_recovered[degree] == expected_value);
        }

        var zero_series = copy(random_series);
        zero_series[0] = 0;
        var zero_exp: u32[>..] = [];
        var zero_recovered: u32[>..] = [];
        assert(ntt998244353_series_exp(zero_series, output_length, zero_exp));
        assert(ntt998244353_series_log(zero_exp, output_length, zero_recovered));
        for degree in output_length {
            var expected_value: u32 = 0;
            if degree < zero_series.len { expected_value = (zero_series[degree] % NTT998244353_MOD) as! u32; }
            assert(zero_recovered[degree] == expected_value);
        }
    }

    let fibonacci_initial: u32[>..] = [0, 1];
    let fibonacci_recurrence: u32[>..] = [1, 1];
    let fibonacci_expected: u32[>..] = [0, 1, 1, 2, 3, 5, 8, 13, 21, 34, 55];
    var recurrence_answer: u32 = 0;
    for index in fibonacci_expected.len {
        assert(ntt998244353_linear_recurrence_nth(fibonacci_initial, fibonacci_recurrence, index as! u64, recurrence_answer));
        assert(recurrence_answer == fibonacci_expected[index]);
    }
    let large_fibonacci_index: u64 = 1000000000000000007;
    assert(ntt998244353_linear_recurrence_nth(fibonacci_initial, fibonacci_recurrence, large_fibonacci_index, recurrence_answer));
    assert(recurrence_answer == ntt998244353_fibonacci_pair(large_fibonacci_index).first);
    let geometric_initial: u32[>..] = [3];
    let geometric_recurrence: u32[>..] = [2];
    assert(ntt998244353_linear_recurrence_nth(geometric_initial, geometric_recurrence, 100, recurrence_answer));
    assert(recurrence_answer == (3 * ntt998244353_power(2, 100) % NTT998244353_MOD) as! u32);
    let empty_recurrence: u32[>..] = [];
    let mismatch_recurrence: u32[>..] = [1, 2];
    assert(!ntt998244353_linear_recurrence_nth(empty_recurrence, empty_recurrence, 0, recurrence_answer));
    assert(!ntt998244353_linear_recurrence_nth(geometric_initial, mismatch_recurrence, 20, recurrence_answer));
    assert(ntt998244353_recurrence_order_fits(4194303));
    assert(!ntt998244353_recurrence_order_fits(4194304));

    var recurrence_state: u64 = 20261208;
    for trial in 300 {
        let order = (ntt998244353_test_random(recurrence_state) % 10 + 1) as! i64;
        var random_initial: u32[>..] = [];
        var random_recurrence: u32[>..] = [];
        for _ in order {
            random_initial.push(ntt998244353_test_random(recurrence_state) as! u32);
            random_recurrence.push(ntt998244353_test_random(recurrence_state) as! u32);
        }
        let n = order + (ntt998244353_test_random(recurrence_state) % 300) as! i64;
        let expected = ntt998244353_direct_recurrence(random_initial, random_recurrence, n);
        assert(ntt998244353_linear_recurrence_nth(random_initial, random_recurrence, n as! u64, recurrence_answer));
        assert(recurrence_answer == expected);
    }

    var fibonacci_sequence: u32[>..] = [0, 1];
    while fibonacci_sequence.len < 24 {
        let last = fibonacci_sequence[fibonacci_sequence.len - 1];
        let previous_term = fibonacci_sequence[fibonacci_sequence.len - 2];
        fibonacci_sequence.push((last + previous_term) % (NTT998244353_MOD as! u32));
    }
    var inferred: u32[>..] = [];
    ntt998244353_berlekamp_massey(fibonacci_sequence, inferred);
    assert(inferred.len == 2 && inferred[0] == 1 && inferred[1] == 1);
    var geometric_sequence: u32[>..] = [3];
    while geometric_sequence.len < 20 {
        geometric_sequence.push(geometric_sequence[geometric_sequence.len - 1] * 2);
    }
    ntt998244353_berlekamp_massey(geometric_sequence, inferred);
    assert(inferred.len == 1 && inferred[0] == 2);
    let zero_sequence: u32[>..] = [0, 0, 0, 0, 0];
    ntt998244353_berlekamp_massey(zero_sequence, inferred);
    assert(inferred.len == 0);
    let empty_sequence: u32[>..] = [];
    ntt998244353_berlekamp_massey(empty_sequence, inferred);
    assert(inferred.len == 0);

    var sequence_state: u64 = 20261209;
    for trial in 300 {
        var random_sequence: u32[>..] = [];
        let sequence_length = (ntt998244353_test_random(sequence_state) % 160) as! i64;
        for _ in sequence_length { random_sequence.push(ntt998244353_test_random(sequence_state) as! u32); }
        ntt998244353_berlekamp_massey(random_sequence, inferred);
        var position = inferred.len;
        while position < random_sequence.len {
            var value: u64 = 0;
            for offset in inferred.len {
                let term = ntt998244353_multiply(inferred[offset], random_sequence[position - offset - 1]);
                value = (value + term) % NTT998244353_MOD;
            }
            assert(value as! u32 == (random_sequence[position] % NTT998244353_MOD) as! u32);
            position += 1;
        }
    }

    var generated_state: u64 = 20261210;
    for trial in 200 {
        let order = (ntt998244353_test_random(generated_state) % 10 + 1) as! i64;
        var generated_initial: u32[>..] = [];
        var generated_recurrence: u32[>..] = [];
        for _ in order {
            generated_initial.push(ntt998244353_test_random(generated_state) as! u32);
            generated_recurrence.push(ntt998244353_test_random(generated_state) as! u32);
        }
        generated_initial[0] = 1;
        var observed: u32[>..] = [];
        for _ in (order * 8) { observed.push(0); }
        for index in order { observed[index] = (generated_initial[index] % NTT998244353_MOD) as! u32; }
        for index in order..observed.len {
            observed[index] = ntt998244353_direct_recurrence(generated_initial, generated_recurrence, index);
        }
        let training_length = order * 3;
        var training: u32[>..] = [];
        for index in training_length { training.push(observed[index]); }
        ntt998244353_berlekamp_massey(training, inferred);
        assert(inferred.len > 0);
        var position = inferred.len;
        while position < observed.len {
            var value: u64 = 0;
            for offset in inferred.len {
                let term = ntt998244353_multiply(inferred[offset], observed[position - offset - 1]);
                value = (value + term) % NTT998244353_MOD;
            }
            assert(value as! u32 == observed[position]);
            position += 1;
        }
        var inferred_initial: u32[>..] = [];
        for index in inferred.len { inferred_initial.push(observed[index]); }
        assert(ntt998244353_linear_recurrence_nth(inferred_initial, inferred, (observed.len - 1) as! u64, recurrence_answer));
        assert(recurrence_answer == observed[observed.len - 1]);
    }

    let bitwise_left: u32[>..] = [1, 2, 3, 4];
    let bitwise_right: u32[>..] = [4, 3, 2, 1];
    let bitwise_xor_expected: u32[>..] = [20, 22, 28, 30];
    let bitwise_or_expected: u32[>..] = [4, 17, 20, 59];
    let bitwise_and_expected: u32[>..] = [59, 20, 17, 4];
    var bitwise_result: u32[>..] = [];
    assert(bitwise998244353_xor_convolution(bitwise_left, bitwise_right, bitwise_result));
    for index in bitwise_xor_expected.len { assert(bitwise_result[index] == bitwise_xor_expected[index]); }
    assert(bitwise998244353_or_convolution(bitwise_left, bitwise_right, bitwise_result));
    for index in bitwise_or_expected.len { assert(bitwise_result[index] == bitwise_or_expected[index]); }
    assert(bitwise998244353_and_convolution(bitwise_left, bitwise_right, bitwise_result));
    for index in bitwise_and_expected.len { assert(bitwise_result[index] == bitwise_and_expected[index]); }
    let empty_bitwise: u32[>..] = [];
    assert(bitwise998244353_xor_convolution(empty_bitwise, empty_bitwise, bitwise_result));
    assert(bitwise_result.len == 0);
    let mismatched_bitwise: u32[>..] = [1, 2];
    let invalid_bitwise: u32[>..] = [1, 2, 3];
    assert(!bitwise998244353_xor_convolution(bitwise_left, mismatched_bitwise, bitwise_result));
    assert(!bitwise998244353_or_convolution(invalid_bitwise, invalid_bitwise, bitwise_result));
    for kind in 3 {
        var bitwise_round_trip: u32[>..] = [11, 998244354, 2, 998244352, 17, 42, 99, 123456789];
        let bitwise_original = copy(bitwise_round_trip);
        assert(bitwise998244353_transform(bitwise_round_trip, kind, false));
        assert(bitwise998244353_transform(bitwise_round_trip, kind, true));
        for index in bitwise_original.len {
            assert(bitwise_round_trip[index] == (bitwise_original[index] % NTT998244353_MOD) as! u32);
        }
    }
    var bitwise_state: u64 = 20261211;
    for trial in 250 {
        let exponent = (ntt998244353_test_random(bitwise_state) % 7) as! i64;
        let length = 1 << exponent;
        var random_bitwise_left: u32[>..] = [];
        var random_bitwise_right: u32[>..] = [];
        for _ in length {
            random_bitwise_left.push(ntt998244353_test_random(bitwise_state) as! u32);
            random_bitwise_right.push(ntt998244353_test_random(bitwise_state) as! u32);
        }
        bitwise998244353_check(random_bitwise_left, random_bitwise_right);
    }

    let subset_left: u32[>..] = [1, 2, 3, 4];
    let subset_right: u32[>..] = [4, 3, 2, 1];
    let subset_expected: u32[>..] = [4, 11, 14, 30];
    var subset_result: u32[>..] = [];
    assert(subset998244353_convolution(subset_left, subset_right, 2, subset_result));
    assert(subset_result.len == subset_expected.len);
    for index in subset_expected.len { assert(subset_result[index] == subset_expected[index]); }
    let subset_identity: u32[>..] = [1, 0, 0, 0];
    assert(subset998244353_convolution(subset_identity, subset_right, 2, subset_result));
    for index in subset_right.len { assert(subset_result[index] == subset_right[index]); }
    let singleton_left: u32[>..] = [7];
    let singleton_right: u32[>..] = [9];
    assert(subset998244353_convolution(singleton_left, singleton_right, 0, subset_result));
    assert(subset_result.len == 1 && subset_result[0] == 63);
    assert(!subset998244353_convolution(mismatched_bitwise, mismatched_bitwise, 0, subset_result));
    assert(!subset998244353_convolution(singleton_left, singleton_right, 17, subset_result));
    var subset_state: u64 = 20261212;
    for trial in 250 {
        let exponent = (ntt998244353_test_random(subset_state) % 7) as! i64;
        let size = 1 << exponent;
        var random_subset_left: u32[>..] = [];
        var random_subset_right: u32[>..] = [];
        for _ in size {
            random_subset_left.push(ntt998244353_test_random(subset_state) as! u32);
            random_subset_right.push(ntt998244353_test_random(subset_state) as! u32);
        }
        subset998244353_check(random_subset_left, random_subset_right, exponent);
    }

    let division_dividend: u32[>..] = [1, 2, 3, 4];
    let division_divisor: u32[>..] = [1, 1];
    let division_expected_quotient: u32[>..] = [3, 998244352, 4];
    let division_expected_remainder: u32[>..] = [998244351];
    var division_quotient: u32[>..] = [];
    var division_remainder: u32[>..] = [];
    assert(polynomial998244353_divmod(division_dividend, division_divisor, division_quotient, division_remainder));
    assert(division_quotient.len == division_expected_quotient.len && division_remainder.len == division_expected_remainder.len);
    for index in division_quotient.len { assert(division_quotient[index] == division_expected_quotient[index]); }
    for index in division_remainder.len { assert(division_remainder[index] == division_expected_remainder[index]); }
    let constant_dividend: u32[>..] = [12, 18, 0];
    let constant_divisor: u32[>..] = [6, 0];
    assert(polynomial998244353_divmod(constant_dividend, constant_divisor, division_quotient, division_remainder));
    assert(division_quotient.len == 2 && division_quotient[0] == 2 && division_quotient[1] == 3 && division_remainder.len == 0);
    let lower_degree: u32[>..] = [5, 7];
    let higher_divisor: u32[>..] = [1, 2, 3];
    assert(polynomial998244353_divmod(lower_degree, higher_divisor, division_quotient, division_remainder));
    assert(division_quotient.len == 0 && division_remainder.len == 2 && division_remainder[0] == 5 && division_remainder[1] == 7);
    let zero_divisor: u32[>..] = [0, 998244353];
    assert(!polynomial998244353_divmod(division_dividend, zero_divisor, division_quotient, division_remainder));
    var division_state: u64 = 20261213;
    for trial in 350 {
        var random_dividend: u32[>..] = [];
        var random_divisor: u32[>..] = [];
        let dividend_length = (ntt998244353_test_random(division_state) % 96) as! i64;
        let divisor_length = (ntt998244353_test_random(division_state) % 48 + 1) as! i64;
        for _ in dividend_length { random_dividend.push(ntt998244353_test_random(division_state) as! u32); }
        for _ in divisor_length { random_divisor.push(ntt998244353_test_random(division_state) as! u32); }
        if random_divisor[random_divisor.len - 1] % NTT998244353_MOD == 0 { random_divisor[random_divisor.len - 1] = 1; }
        assert(polynomial998244353_divmod(random_dividend, random_divisor, division_quotient, division_remainder));
        var expected_quotient: u32[>..] = [];
        var expected_remainder: u32[>..] = [];
        polynomial998244353_naive_divmod(random_dividend, random_divisor, expected_quotient, expected_remainder);
        assert(division_quotient.len == expected_quotient.len && division_remainder.len == expected_remainder.len);
        for index in division_quotient.len { assert(division_quotient[index] == expected_quotient[index]); }
        for index in division_remainder.len { assert(division_remainder[index] == expected_remainder[index]); }
    }

    let multipoint_coefficients: u32[>..] = [1, 2, 3];
    let multipoint_points: u32[>..] = [0, 1, 2, 998244352, 1];
    let multipoint_expected: u32[>..] = [1, 6, 17, 2, 6];
    var multipoint_values: u32[>..] = [];
    assert(polynomial998244353_evaluate_many(multipoint_coefficients, multipoint_points, multipoint_values));
    assert(multipoint_values.len == multipoint_expected.len);
    for index in multipoint_values.len { assert(multipoint_values[index] == multipoint_expected[index]); }
    let zero_multipoint_polynomial: u32[>..] = [];
    assert(polynomial998244353_evaluate_many(zero_multipoint_polynomial, multipoint_points, multipoint_values));
    for index in multipoint_values.len { assert(multipoint_values[index] == 0); }
    let empty_multipoint: u32[>..] = [];
    assert(polynomial998244353_evaluate_many(multipoint_coefficients, empty_multipoint, multipoint_values));
    assert(multipoint_values.len == 0);
    var multipoint_state: u64 = 20261214;
    for trial in 250 {
        var random_coefficients: u32[>..] = [];
        var random_points: u32[>..] = [];
        let coefficient_length = (ntt998244353_test_random(multipoint_state) % 128) as! i64;
        let point_count = (ntt998244353_test_random(multipoint_state) % 65) as! i64;
        for _ in coefficient_length { random_coefficients.push(ntt998244353_test_random(multipoint_state) as! u32); }
        for _ in point_count { random_points.push(ntt998244353_test_random(multipoint_state) as! u32); }
        assert(polynomial998244353_evaluate_many(random_coefficients, random_points, multipoint_values));
        assert(multipoint_values.len == random_points.len);
        for index in random_points.len {
            assert(multipoint_values[index] == polynomial998244353_horner(random_coefficients, random_points[index]));
        }
    }

    let interpolation_points: u32[>..] = [0, 1, 2];
    let interpolation_values: u32[>..] = [1, 6, 17];
    let interpolation_expected: u32[>..] = [1, 2, 3];
    var interpolation_coefficients: u32[>..] = [];
    assert(polynomial998244353_interpolate(interpolation_points, interpolation_values, interpolation_coefficients));
    assert(interpolation_coefficients.len == interpolation_expected.len);
    for index in interpolation_expected.len { assert(interpolation_coefficients[index] == interpolation_expected[index]); }
    let single_interpolation_point: u32[>..] = [0];
    let single_interpolation_value: u32[>..] = [5];
    assert(polynomial998244353_interpolate(single_interpolation_point, single_interpolation_value, interpolation_coefficients));
    assert(interpolation_coefficients.len == 1 && interpolation_coefficients[0] == 5);
    let zero_interpolation_values: u32[>..] = [0, 0];
    let zero_interpolation_points: u32[>..] = [2, 3];
    assert(polynomial998244353_interpolate(zero_interpolation_points, zero_interpolation_values, interpolation_coefficients));
    assert(interpolation_coefficients.len == 0);
    let empty_interpolation: u32[>..] = [];
    assert(polynomial998244353_interpolate(empty_interpolation, empty_interpolation, interpolation_coefficients));
    assert(interpolation_coefficients.len == 0);
    let mismatched_interpolation_values: u32[>..] = [1];
    assert(!polynomial998244353_interpolate(interpolation_points, mismatched_interpolation_values, interpolation_coefficients));
    let duplicate_interpolation_points: u32[>..] = [3, 998244356];
    let duplicate_interpolation_values: u32[>..] = [1, 2];
    assert(!polynomial998244353_interpolate(duplicate_interpolation_points, duplicate_interpolation_values, interpolation_coefficients));
    var interpolation_state: u64 = 20261215;
    for trial in 250 {
        let point_count = (ntt998244353_test_random(interpolation_state) % 65) as! i64;
        let coefficient_count: i64 = if point_count == 0 { 0 } else { (ntt998244353_test_random(interpolation_state) % ((point_count + 1) as! u64)) as! i64 };
        var random_interpolation_points: u32[>..] = [];
        var random_interpolation_polynomial: u32[>..] = [];
        for index in point_count { random_interpolation_points.push((index * 7 + trial * 13) as! u32); }
        for _ in coefficient_count { random_interpolation_polynomial.push(ntt998244353_test_random(interpolation_state) as! u32); }
        var random_interpolation_values: u32[>..] = [];
        for index in point_count { random_interpolation_values.push(polynomial998244353_horner(random_interpolation_polynomial, random_interpolation_points[index])); }
        assert(polynomial998244353_interpolate(random_interpolation_points, random_interpolation_values, interpolation_coefficients));
        var normalized_interpolation_polynomial: u32[>..] = [];
        polynomial998244353_trim(random_interpolation_polynomial, normalized_interpolation_polynomial);
        assert(interpolation_coefficients.len == normalized_interpolation_polynomial.len);
        for index in interpolation_coefficients.len { assert(interpolation_coefficients[index] == normalized_interpolation_polynomial[index]); }
    }

    let edge_left: u32[>..] = [998244352, 998244354, 4294967295];
    let edge_right: u32[>..] = [2, 0, 998244353];
    ntt998244353_check(edge_left, edge_right);
    let empty: u32[>..] = [];
    ntt998244353_check(empty, right);
    assert(ntt998244353_convolution_fits(4194304, 4194304));
    assert(!ntt998244353_convolution_fits(8388608, 2));
    assert(!ntt998244353_convolution_fits(-1, 2));

    var round_trip: u32[>..] = [0, 1, 2, 3, 4, 5, 998244352, 17];
    let original = copy(round_trip);
    ntt998244353_transform(round_trip, false);
    ntt998244353_transform(round_trip, true);
    for index in original.len { assert(round_trip[index] == original[index]); }

    var state: u64 = 20261204;
    for trial in 300 {
        let left_length = (ntt998244353_test_random(state) % 80) as! i64;
        let right_length = (ntt998244353_test_random(state) % 80) as! i64;
        var a: u32[>..] = [];
        var b: u32[>..] = [];
        for _ in left_length { a.push(ntt998244353_test_random(state) as! u32); }
        for _ in right_length { b.push(ntt998244353_test_random(state) as! u32); }
        ntt998244353_check(a, b);
    }
    print("Goose NTT, bitwise/subset convolution, polynomial division/multipoint evaluation/interpolation, formal power series, and recurrence checks: ok");
}
