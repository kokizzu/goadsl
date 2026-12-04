import std;

const RANK_SELECT_WORDS_PER_BLOCK: i64 = 8;
const RANK_SELECT_BLOCKS_PER_SUPER: i64 = 8;

root struct RankSelectBitVector {
    length: i64 = 0,
    ones: i64 = 0,
    words: u64[>..] = [],
    block_ranks: u16[>..] = [],
    super_ranks: u64[>..] = [],
}

fn rank_select_popcount(word_start: u64) -> i64 {
    var word = word_start;
    var count = 0;
    while word != 0 { word &= word - 1; count += 1; }
    return count;
}

fn rank_select_build(vector: RankSelectBitVector&, bits: bool[:]) {
    vector.length = bits.len;
    vector.ones = 0;
    vector.words = [];
    vector.block_ranks = [];
    vector.super_ranks = [];
    let word_count = (bits.len + 63) / 64;
    for _ in word_count { vector.words.push(0); }
    for index in bits.len {
        if bits[index] {
            let word = index / 64;
            let shift = (index % 64) as! u64;
            vector.words[word] |= (1 as! u64) << shift;
        }
    }
    let block_count = (word_count + RANK_SELECT_WORDS_PER_BLOCK - 1) / RANK_SELECT_WORDS_PER_BLOCK;
    let super_count = (block_count + RANK_SELECT_BLOCKS_PER_SUPER - 1) / RANK_SELECT_BLOCKS_PER_SUPER;
    for _ in (super_count + 1) { vector.super_ranks.push(0); }
    var total = 0;
    for block_index in block_count {
        let superblock = block_index / RANK_SELECT_BLOCKS_PER_SUPER;
        if block_index % RANK_SELECT_BLOCKS_PER_SUPER == 0 {
            vector.super_ranks[superblock] = total as! u64;
        }
        vector.block_ranks.push((total - (vector.super_ranks[superblock] as! i64)) as! u16);
        let first_word = block_index * RANK_SELECT_WORDS_PER_BLOCK;
        var last_word = first_word + RANK_SELECT_WORDS_PER_BLOCK;
        if last_word > word_count { last_word = word_count; }
        for word in first_word..last_word { total += rank_select_popcount(vector.words[word]); }
    }
    vector.super_ranks[super_count] = total as! u64;
    let last_super = block_count / RANK_SELECT_BLOCKS_PER_SUPER;
    vector.block_ranks.push((total - (vector.super_ranks[last_super] as! i64)) as! u16);
    vector.ones = total;
}

fn rank_select_len(vector: RankSelectBitVector&) -> i64 { return vector.length; }
fn rank_select_ones(vector: RankSelectBitVector&) -> i64 { return vector.ones; }

fn rank_select_access(vector: RankSelectBitVector&, index: i64, value_out: bool&) -> bool {
    if index < 0 || index >= vector.length { return false; }
    value_out = (vector.words[index / 64] & ((1 as! u64) << ((index % 64) as! u64))) != 0;
    return true;
}

fn rank_select_rank1(vector: RankSelectBitVector&, end: i64, result: i64&) -> bool {
    if end < 0 || end > vector.length { return false; }
    let block_index = end / (RANK_SELECT_WORDS_PER_BLOCK * 64);
    result = (vector.super_ranks[block_index / RANK_SELECT_BLOCKS_PER_SUPER] as! i64) + vector.block_ranks[block_index];
    let first_word = block_index * RANK_SELECT_WORDS_PER_BLOCK;
    let word_end = end / 64;
    for word in first_word..word_end { result += rank_select_popcount(vector.words[word]); }
    let remainder = end % 64;
    if remainder > 0 {
        let mask = ((1 as! u64) << (remainder as! u64)) - 1;
        result += rank_select_popcount(vector.words[word_end] & mask);
    }
    return true;
}

fn rank_select_rank0(vector: RankSelectBitVector&, end: i64, result: i64&) -> bool {
    var ones = 0;
    if !rank_select_rank1(vector, end, ones) { return false; }
    result = end - ones;
    return true;
}

fn rank_select_block_prefix(vector: RankSelectBitVector&, block_index: i64, one: bool) -> i64 {
    let ones = (vector.super_ranks[block_index / RANK_SELECT_BLOCKS_PER_SUPER] as! i64) + vector.block_ranks[block_index];
    if one { return ones; }
    let start = block_index * RANK_SELECT_WORDS_PER_BLOCK * 64;
    let position = if start < vector.length { start } else { vector.length };
    return position - ones;
}

fn rank_select_valid_mask(vector: RankSelectBitVector&, word_index: i64) -> u64 {
    let remaining = vector.length - word_index * 64;
    if remaining >= 64 { return 18446744073709551615; }
    return ((1 as! u64) << (remaining as! u64)) - 1;
}

fn rank_select_select_word(word_start: u64, rank_start: i64) -> i64 {
    var word = word_start;
    var rank = rank_start;
    while rank > 0 { word &= word - 1; rank -= 1; }
    var position = 0;
    while (word & 1) == 0 { word >>= 1; position += 1; }
    return position;
}

fn rank_select_select(vector: RankSelectBitVector&, rank: i64, one: bool, index_out: i64&) -> bool {
    let total = if one { vector.ones } else { vector.length - vector.ones };
    if rank < 0 || rank >= total { return false; }
    let block_count = vector.block_ranks.len - 1;
    var low = 0;
    var high = block_count;
    while low + 1 < high {
        let middle = low + (high - low) / 2;
        if rank_select_block_prefix(vector, middle, one) <= rank { low = middle; }
        else { high = middle; }
    }
    var remaining = rank - rank_select_block_prefix(vector, low, one);
    let first_word = low * RANK_SELECT_WORDS_PER_BLOCK;
    var last_word = first_word + RANK_SELECT_WORDS_PER_BLOCK;
    let word_count = vector.words.len;
    if last_word > word_count { last_word = word_count; }
    for word_index in first_word..last_word {
        let mask = rank_select_valid_mask(vector, word_index);
        var word = vector.words[word_index] & mask;
        if !one { word = (word ^ mask) & mask; }
        let count = rank_select_popcount(word);
        if remaining >= count { remaining -= count; continue; }
        index_out = word_index * 64 + rank_select_select_word(word, remaining);
        return true;
    }
    return false;
}

fn rank_select_select1(vector: RankSelectBitVector&, rank: i64, index_out: i64&) -> bool {
    return rank_select_select(vector, rank, true, index_out);
}

fn rank_select_select0(vector: RankSelectBitVector&, rank: i64, index_out: i64&) -> bool {
    return rank_select_select(vector, rank, false, index_out);
}

fn rank_select_verify(bits: bool[:]) {
    var vector = RankSelectBitVector {};
    rank_select_build(vector, bits);
    var one_positions: i64[>..] = [];
    var zero_positions: i64[>..] = [];
    for index in bits.len {
        var value = false;
        assert(rank_select_access(vector, index, value));
        assert(value == bits[index]);
        if value { one_positions.push(index); }
        else { zero_positions.push(index); }
    }
    assert(rank_select_len(vector) == bits.len);
    assert(rank_select_ones(vector) == one_positions.len);
    var expected_ones = 0;
    for end in (bits.len + 1) {
        var got_ones = -1;
        var got_zeros = -1;
        assert(rank_select_rank1(vector, end, got_ones));
        assert(rank_select_rank0(vector, end, got_zeros));
        assert(got_ones == expected_ones && got_zeros == end - expected_ones);
        if end < bits.len && bits[end] { expected_ones += 1; }
    }
    for rank in one_positions.len {
        var index = -1;
        assert(rank_select_select1(vector, rank, index) && index == one_positions[rank]);
    }
    for rank in zero_positions.len {
        var index = -1;
        assert(rank_select_select0(vector, rank, index) && index == zero_positions[rank]);
    }
    var value = false;
    var index = -1;
    var count = -1;
    assert(!rank_select_access(vector, bits.len, value));
    assert(!rank_select_rank1(vector, bits.len + 1, count));
    assert(!rank_select_select1(vector, one_positions.len, index));
    assert(!rank_select_select0(vector, zero_positions.len, index));
}

fn main() {
    for length in [0, 1, 63, 64, 65, 511, 512, 513, 4095, 4096, 4097, 9001] {
        var bits: bool[>..] = [];
        for index in length { bits.push(((index * 37 + index / 11) % 17) < 8); }
        rank_select_verify(bits);
    }
    for fill in [false, true] {
        var bits: bool[>..] = [];
        for _ in 8193 { bits.push(fill); }
        rank_select_verify(bits);
    }
    print("Goose packed rank/select bit vector: ok");
}
