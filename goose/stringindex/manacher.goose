import std;

root struct Manacher {
    text: u8[>..] = [],
    odd: i64[>..] = [],
    even: i64[>..] = [],
    longest_start: i64 = 0,
    longest_length: i64 = 0,
}

fn manacher_keep_longest(index: Manacher&, start: i64, length: i64) {
    if length > index.longest_length || (length == index.longest_length && start < index.longest_start) {
        index.longest_start = start;
        index.longest_length = length;
    }
}

// Build odd/even palindrome radii in linear time and space.
fn manacher_init(index: Manacher&, text: u8[:]) {
    index.text = [];
    index.odd = [];
    index.even = [];
    index.longest_start = 0;
    index.longest_length = 0;
    for byte in text {
        index.text.push(byte);
        index.odd.push(0);
        index.even.push(0);
    }

    var left = 0;
    var right = -1;
    for center in text.len {
        var radius = 1;
        if center <= right {
            radius = index.odd[left + right - center];
            let bound = right - center + 1;
            if radius > bound { radius = bound; }
        }
        while center - radius >= 0 && center + radius < text.len && text[center - radius] == text[center + radius] { radius += 1; }
        index.odd[center] = radius;
        if center + radius - 1 > right {
            left = center - radius + 1;
            right = center + radius - 1;
        }
        manacher_keep_longest(index, center - radius + 1, 2 * radius - 1);
    }

    left = 0;
    right = -1;
    for center in text.len {
        var radius = 0;
        if center <= right {
            radius = index.even[left + right - center + 1];
            let bound = right - center + 1;
            if radius > bound { radius = bound; }
        }
        while center - radius - 1 >= 0 && center + radius < text.len && text[center - radius - 1] == text[center + radius] { radius += 1; }
        index.even[center] = radius;
        if center + radius - 1 > right {
            left = center - radius;
            right = center + radius - 1;
        }
        manacher_keep_longest(index, center - radius, 2 * radius);
    }
}

// Query the half-open byte range [start, end). Empty in-bounds ranges are palindromes.
fn manacher_is_palindrome(index: Manacher&, start: i64, end: i64) -> bool {
    if start < 0 || end < start || end > index.text.len { return false; }
    let length = end - start;
    if length <= 1 { return true; }
    if length % 2 == 1 {
        let center = start + length / 2;
        return index.odd[center] >= length / 2 + 1;
    }
    let center = start + length / 2;
    return index.even[center] >= length / 2;
}

fn manacher_longest(index: Manacher&, start: i64&, length: i64&) {
    start = index.longest_start;
    length = index.longest_length;
}

fn manacher_word(code: i64, length: i64) -> u8[>..] {
    var output: u8[>..] = [];
    var value = code;
    for _ in length {
        output.push((value % 3) as! u8);
        value /= 3;
    }
    return output;
}

fn manacher_naive(text: u8[:], start: i64, end: i64) -> bool {
    var left = start;
    var right = end - 1;
    while left < right {
        if text[left] != text[right] { return false; }
        left += 1;
        right -= 1;
    }
    return true;
}

fn main() {
    let text: u8[>..] = [98, 97, 98, 97, 100];
    var index = Manacher {};
    manacher_init(index, text);
    var start = -1;
    var length = -1;
    manacher_longest(index, start, length);
    assert(start == 0 && length == 3);
    assert(manacher_is_palindrome(index, 0, 3));
    assert(!manacher_is_palindrome(index, -1, 1));
    assert(manacher_is_palindrome(index, 2, 2));

    var text_length = 0;
    while text_length <= 7 {
        var text_count = 1;
        for _ in text_length { text_count *= 3; }
        var text_code = 0;
        while text_code < text_count {
            let small_text = manacher_word(text_code, text_length);
            manacher_init(index, small_text);
            var want_start = 0;
            var want_length = 0;
            var range_start = 0;
            while range_start <= text_length {
                var range_end = range_start;
                while range_end <= text_length {
                    let want = manacher_naive(small_text, range_start, range_end);
                    assert(manacher_is_palindrome(index, range_start, range_end) == want);
                    let range_length = range_end - range_start;
                    if want && (range_length > want_length || (range_length == want_length && range_start < want_start)) {
                        want_start = range_start;
                        want_length = range_length;
                    }
                    range_end += 1;
                }
                range_start += 1;
            }
            manacher_longest(index, start, length);
            assert(start == want_start && length == want_length);
            text_code += 1;
        }
        text_length += 1;
    }
}
