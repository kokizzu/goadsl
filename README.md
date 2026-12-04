# goadsl

Generic algorithms and data structures for Go and Goose.

This repository is being modernized from its 2014 collection of standalone
programs. The original files are preserved under [`archive/2014/`](archive/2014/);
the supported library code lives in small packages and uses Go generics and
Goose's monomorphized generic functions. No reflection is used in the modern
implementations.

## Current implementation

| Area | Go | Goose |
|---|---|---|
| Sorting | insertion, cocktail, comb, Shell, heap, introspective three-way quicksort, pattern-defeating quicksort, stable TimSort run merge (without galloping), stable merge sort, stable in-place merge sort, stable LSD radix sort by signed or unsigned 64-bit keys | insertion, cocktail, comb, Shell, heap, introspective three-way quicksort, pattern-defeating quicksort, stable TimSort run merge (without galloping), stable merge sort, stable in-place merge sort, stable LSD radix sort by signed or unsigned 64-bit keys |
| Selection | generic in-place introselect with a deterministic median-of-medians fallback for O(n) worst-case rank selection | same generic introselect and worst-case bound |
| Searching | binary search, lower bound, jump search, signed 64-bit interpolation search | binary search, lower bound, jump search, signed 64-bit interpolation search |
| Number theory | exact uint64 Miller–Rabin primality testing and Pollard–Brent factorization with sorted prime factors | matching deterministic primality and factorization; add-and-double modular multiplication avoids overflow |
| Double-ended priority queues | generic min-max heap with O(1) minimum and maximum access, O(log n) insertion and deletion at either end, and O(n) bottom-up construction | generic min-max heap with O(1) minimum and maximum access, O(log n) insertion and deletion at either end, and O(n) bottom-up construction |
| Collections | ring-buffer deque, queue, binary min-heap, generic d-ary min-heap (`d ≥ 2`), Fibonacci heap with amortized O(1) decrease-key, O(log n) amortized pop and arbitrary deletion, pairing heap with decrease-key handles, monotone radix heap for `uint64` priorities, generic Fenwick prefix/range aggregates, generic monoid segment tree with ordered folds, path-copying persistent segment tree with historical versions, generic lazy segment tree with range mappings and range folds, Segment Tree Beats for range chmin/chmax and range min/max queries, generic implicit treap for indexed sequence edits, reversal, and ordered folds, static disjoint sparse table for O(1) ordered associative range folds; Fischer–Heun static RMQ with linear preprocessing/storage and O(1) range-minimum index queries, generic wavelet matrix for sequence access, range quantiles, and value counts, segmented vector, unrolled list, singly/doubly linked lists, singly/doubly circular lists | deque, queue, binary min-heap, generic d-ary min-heap (`d ≥ 2`), Fibonacci heap with amortized O(1) decrease-key, O(log n) amortized pop and arbitrary deletion, pairing heap with decrease-key handles, monotone radix heap for `u64` priorities, generic Fenwick prefix/range aggregates, generic monoid segment tree with ordered folds, path-copying persistent segment tree with historical versions, generic lazy segment tree with range mappings and range folds, Segment Tree Beats for range chmin/chmax and range min/max queries, generic implicit treap for indexed sequence edits, reversal, and ordered folds, static disjoint sparse table for O(1) ordered associative range folds; Fischer–Heun static RMQ with linear preprocessing/storage and O(1) range-minimum index queries, generic wavelet matrix for sequence access, range quantiles, and value counts, segmented vector, unrolled list, singly/doubly linked lists, singly/doubly circular lists |
| Bitwise indexes | binary XOR trie for configurable 1–64-bit unsigned multisets, with insertion, deletion, counts, min/max XOR queries, and zero-based kth selection | binary XOR trie for configurable 1–64-bit unsigned multisets, with insertion, deletion, counts, min/max XOR queries, and zero-based kth selection |
| Ordered maps | generic AVL tree with order-statistic rank/select, generic treap map with order-statistic rank/select, generic zip-tree map with compact geometric ranks, red-black tree, B-tree, B+ tree with range scans, unbalanced BST, self-adjusting splay tree, and seeded skip list | generic AVL tree with order-statistic rank/select, generic treap map with order-statistic rank/select, generic zip-tree map with compact geometric ranks, red-black tree, B-tree, B+ tree with range scans, index-backed BST, self-adjusting splay tree, and seeded skip list |
| Hash maps | Robin Hood probing, two-choice cuckoo hashing with bounded relocation and an exact overflow stash, and Swiss-style 16-slot control groups with SSE2 fingerprint/empty masks on amd64 and a portable fallback; hash maps accept caller-supplied hash/equality functions, and CuckooMap accepts two hashes | generic Robin Hood probing, two-choice cuckoo hashing with bounded relocation and an exact overflow stash, and Swiss-style 16-slot control groups with a Goose `simd fn` scan specialization; CuckooMap accepts two compile-time hash functions |
| Sharding | Jump Consistent Hash maps a well-distributed 64-bit key to sequential bucket IDs in expected O(log n) time and O(1) space; adding a bucket remaps only keys assigned to the new bucket | Jump Consistent Hash with the same bucket mapping and remapping behavior |
| String indexes | generic Adaptive Radix Tree (Node4/16/48/256), HAT-trie with bursting open-addressed buckets, byte trie, compressed radix tree with prefix enumeration, Ukkonen compressed suffix tree with occurrence counts and longest repeated substrings, Manacher palindrome radii with longest-substring and O(1) range-palindrome queries, online Eertree for distinct palindromes and occurrence counts, Knuth–Morris–Pratt byte search with linear-time prefix matching, Boyer–Moore byte search with bad-character and good-suffix shifts, Aho–Corasick multi-pattern byte matching, SA-IS byte suffix array with adjacent LCP values and substring search, byte suffix automaton for substring membership and longest common substrings, and FM-index with wavelet-matrix BWT ranks, sampled location, and no retained source text | generic Adaptive Radix Tree (Node4/16/48/256), HAT-trie with bursting open-addressed buckets and prefix counts, byte trie, compressed radix tree with prefix counts and ordered range scans, Ukkonen compressed suffix tree with occurrence counts and longest repeated substrings, Manacher palindrome radii with longest-substring and O(1) range-palindrome queries, online Eertree for distinct palindromes and occurrence counts, Knuth–Morris–Pratt byte search with linear-time prefix matching, Boyer–Moore byte search with bad-character and good-suffix shifts, generic Aho–Corasick matching, SA-IS byte suffix array with adjacent LCP values and substring search, byte suffix automaton for substring membership and longest common substrings, and FM-index with wavelet-matrix BWT ranks, sampled location, and no retained source text |
| Bitmaps and approximate membership | packed immutable rank/select bitvector with O(1) rank and O(log n) select; generic Bloom filter; delete-capable Cuckoo filter with four-slot buckets and rollback-safe insertion; immutable Xor filter built by three-partite peeling with seed retries, bit-packed fingerprints, and three fingerprint lookups per query; 32-bit Roaring bitmap with array/bitmap containers and set operations | packed immutable rank/select bitvector with O(1) rank and O(log n) select; generic Bloom filter; delete-capable Cuckoo filter with four-slot buckets and rollback-safe insertion; immutable Xor filter built by three-partite peeling with seed retries, bit-packed fingerprints, and three fingerprint lookups per query; 32-bit Roaring bitmap with array/bitmap containers and set operations |
| Cardinality sketches | generic HyperLogLog with 1-byte registers, linear counting for small sets, 64-bit large-range correction, and merge | HyperLogLog with 1-byte registers, linear counting for small sets, 64-bit large-range correction, and merge |
| Frequency sketches | generic Count-Min Sketch with epsilon/delta sizing, weighted updates, one-sided frequency estimates, overflow-safe merge, and clear; generic CountSketch with signed updates, median estimates, overflow-safe merge, and clear; generic Misra–Gries frequent-item summary with weighted updates, deterministic error bound, and merge; generic Space-Saving top-k summary with weighted updates, estimate/error intervals, and a min-heap plus Robin Hood index | Count-Min Sketch with epsilon/delta sizing, weighted updates, one-sided frequency estimates, overflow-safe merge, and clear; CountSketch with signed updates, median estimates, overflow-safe merge, and clear; Misra–Gries frequent-item summary with weighted updates, deterministic error bound, and merge; generic Space-Saving top-k summary with weighted updates, estimate/error intervals, and a min-heap plus Robin Hood index |
| Quantile sketches | generic mergeable KLL with randomized compaction, observed-item quantiles, and rank queries | mergeable KLL with randomized compaction, observed-item quantiles, and rank queries |
| Spatial indexes and geometry | static balanced k-d tree; dynamic R-tree with quadratic splits, intersection search, and condensing deletion; exact integer Andrew monotone-chain convex hull, rotating-calipers diameter, and divide-and-conquer closest pair for coordinates within ±1e9 | static balanced k-d tree; dynamic R-tree with quadratic splits, intersection search, and condensing deletion; exact integer monotone-chain convex hull, rotating-calipers diameter, and divide-and-conquer closest pair for coordinates within ±1e9; R-tree uses fixed node arrays and supports up to eight dimensions |
| Graphs | heap-based Dijkstra with path reconstruction; DAG shortest paths in O(V+E), including negative edges; A* goal-directed shortest paths with admissible heuristics; Bellman–Ford shortest paths with negative-edge and reachable-negative-cycle handling; Floyd–Warshall dense-graph all-pairs shortest paths with negative-edge and negative-cycle handling; Johnson all-pairs shortest paths for sparse graphs with negative edges; Hungarian minimum-cost maximum-cardinality rectangular assignment; Kruskal minimum spanning forest; Stoer–Wagner global minimum cut for nonnegative undirected weighted graphs; Gomory–Hu pairwise minimum-cut trees with O(log V) queries; Edmonds blossom maximum-cardinality matching in general graphs; Dinic and highest-label push-relabel maximum flow with a gap heuristic; successive-shortest-path min-cost max-flow with potentials; Hopcroft–Karp maximum bipartite matching; Kahn topological ordering with cycle detection; directed and undirected Eulerian trails and circuits; iterative undirected bridges and articulation points; vertex-biconnected edge blocks with articulation points; disjoint-set union (union-find) with path compression; rollback disjoint-set union with snapshots and reversible unions; offline dynamic connectivity for edge-add/remove timelines; iterative Tarjan, Kosaraju, and Gabow strongly connected components; Lengauer–Tarjan immediate dominators; implication-graph 2-SAT solver with assignment; generic link-cut tree for dynamic forests and ordered path folds | heap-based Dijkstra and Bellman–Ford over compressed sparse rows; DAG shortest paths in O(V+E), including negative edges; A* goal-directed shortest paths with admissible heuristics; Floyd–Warshall dense-graph all-pairs shortest paths with negative-edge and negative-cycle handling; Johnson all-pairs shortest paths with negative-edge support; Hungarian minimum-cost maximum-cardinality rectangular assignment; Kruskal minimum spanning forest; Stoer–Wagner global minimum cut for nonnegative undirected weighted graphs; Gomory–Hu pairwise minimum-cut trees with O(log V) queries; Edmonds blossom maximum-cardinality matching in general graphs; Dinic and highest-label push-relabel maximum flow with a gap heuristic; successive-shortest-path min-cost max-flow with potentials; Hopcroft–Karp maximum bipartite matching over compressed sparse rows; Kahn topological ordering with cycle detection; directed and undirected Eulerian trails and circuits; iterative undirected bridges and articulation points; vertex-biconnected edge blocks with articulation points; disjoint-set union (union-find) with path compression; rollback disjoint-set union with snapshots and reversible unions; offline dynamic connectivity for edge-add/remove timelines; iterative Tarjan, Kosaraju, and Gabow strongly connected components; Lengauer–Tarjan immediate dominators; implication-graph 2-SAT solver with assignment; generic link-cut tree for dynamic forests and ordered path folds |
| Repeated point-to-point routes | ALT A* with directed landmark distance bounds; bidirectional Dijkstra with a prebuilt reverse adjacency list; Contraction Hierarchy with bounded witness searches, upward queries, and shortcut path expansion | Same ALT A*, bidirectional Dijkstra, and exact Contraction Hierarchy APIs |
| Two edge-disjoint shortest paths | Suurballe with reduced costs; returns both paths and their original edge IDs | Same two-path result contract and edge-ID paths |
| K shortest loopless paths | Yen spur-path enumeration for up to K distinct simple paths in nondecreasing cost order; Go exposes `NewLooplessPathGraph` for repeated queries | Same query contract with flat Goose path records |
| Minimum spanning forests | Kruskal, Borůvka, and indexed-heap Prim algorithms for undirected weighted graphs, including disconnected inputs | Same Kruskal, Borůvka, and indexed-heap Prim minimum spanning forest algorithms |
| Dynamic forests | Euler-tour tree with edge-ID link/cut, connectivity, and component-size queries in expected O(log V) per operation | Same randomized implicit-treap Euler-tour representation and operations |
| Rooted directed spanning trees | Chu–Liu/Edmonds minimum arborescence with negative and parallel edge support; returns parent vertices and selected input edge indexes | Chu–Liu/Edmonds with signed 128-bit reduced costs; returns `false` for invalid, unreachable, or overflowing inputs |
| Tree queries | rooted-tree binary-lifting index for lowest common ancestor, kth ancestor, and distance queries; heavy-light decomposition with point updates, ordered path folds, subtree folds, LCA, and kth-ancestor queries; centroid decomposition for dynamic nearest-active-vertex distances | rooted-tree binary-lifting index for lowest common ancestor, kth ancestor, and distance queries; heavy-light decomposition with point updates, ordered path folds, subtree folds, LCA, and kth-ancestor queries; centroid decomposition for dynamic nearest-active-vertex distances |
| Optimization | SMAWK finds every row's leftmost minimum in O(rows+columns) value queries for totally monotone matrices; minimum Li Chao tree for arbitrary-order line insertion and discrete point queries; 0/1 and unbounded knapsack with item reconstruction | matching generic SMAWK row minima, minimum Li Chao tree, and 0/1 and unbounded knapsack operations |
| Polynomial transforms | iterative radix-2 number-theoretic transform and linear convolution modulo 998244353, for output lengths through 2^23; Newton polynomial quotient/remainder through 2^22 coefficients; product/remainder-tree multipoint evaluation and fast interpolation through 2^20 points; formal-series derivative, integral, logarithm, exponential, and inverse | matching NTT, fast division, multipoint evaluation, interpolation, and formal-series operations with the same limits |
| Bitwise convolution | Walsh–Hadamard XOR convolution and subset/superset zeta transforms for OR/AND convolution modulo 998244353, all in O(n log n) | Matching XOR, OR, and AND convolutions with the same limits and field |
| Subset convolution | Ranked subset zeta transforms compute disjoint subset products modulo 998244353 in O(n²·2ⁿ) time, with a 16-bit universe limit | Same algorithm and field limit |
| Linear recurrences | Berlekamp–Massey infers the shortest recurrence modulo 998244353 from observed terms in O(n²); Bostan–Mori evaluates zero-based terms modulo the same field in O(M(k) log n), including uint64 indices; orders beyond the NTT limit are rejected | Berlekamp–Massey infers the same shortest recurrence from observed terms in O(n²); Bostan–Mori evaluates distant terms in O(M(k) log n), including uint64 indices; orders beyond the NTT limit are rejected |

This table is updated as implementations and matching tests are completed.

## Algorithm and data-structure comparisons

Comparisons are grouped by operation category so alternatives have the same
input and workload. Each category reports its operation complexity alongside
local measurements. Results are reference measurements for this machine and
toolchain, not universal rankings. Measured tables currently cover sorting,
selection, searching, polynomial convolution, suffix-array construction, hash maps, priority queues,
integer predecessor sets, minimum spanning forests, ordered maps, static range
quantiles, static range minimum queries, exact and multi-pattern byte search,
point-to-point shortest paths, K-shortest loopless routes, two edge-disjoint
routes, strongly connected components, and maximum flow. More categories will
be added as their workloads are defined and verified.

### Sorting

Median elapsed time per sort for 4,096 `int64` values. Go and Goose receive the
same deterministic full-range random values, ascending values, descending
values, and duplicate-heavy values drawn from 32 distinct integers. Input
copying and reference construction are outside the timed region. Each cell is
the median `[minimum–maximum]` of three 200 ms samples in ns/op. Every algorithm
is checked element-by-element against a reference before timing and again
after each sample. Goose is ahead-of-time compiled with `goose build -O2`.

Environment: Go 1.26.4, Goose v2026.4 with GCC 13.3.0, Linux/amd64, AMD Ryzen 9
5950X. `slices.Sort` is shown as a Go-only standard-library baseline; the other
rows compare the matching generic Go and Goose implementations. Run with
`make go-bench-sort` and `make goose-bench-sort`.

Random input:

| Algorithm | Go median ns/op [min–max] | Goose median ns/op [min–max] |
|---|---:|---:|
| Go `slices.Sort` baseline | 131,467 [129,464–131,644] | — |
| Signed 64-bit LSD radix | 110,512 [109,235–116,935] | 81,471 [80,444–81,887] |
| Pattern-defeating quicksort | 196,646 [195,898–198,979] | 109,756 [108,337–112,582] |
| Introspective three-way quicksort | 231,214 [229,197–232,188] | 115,076 [114,770–117,165] |
| TimSort run merge | 260,872 [252,514–266,611] | 154,739 [151,982–157,426] |
| Stable merge sort | 254,398 [254,125–256,212] | 153,235 [149,260–154,164] |
| Heap sort | 301,536 [298,828–302,661] | 161,347 [159,286–163,426] |
| Shell sort | 313,312 [309,774–316,757] | 189,157 [188,246–191,831] |
| Comb sort | 352,623 [352,211–355,276] | 180,665 [179,051–193,033] |
| Stable in-place merge sort | 636,394 [632,987–645,744] | 455,318 [454,401–458,342] |
| Insertion sort | 1,112,255 [1,081,015–1,217,303] | 24,756,790 [23,362,957–28,355,988] |
| Cocktail sort | 12,366,418 [12,258,845–12,788,693] | 4,193,782 [3,950,491–4,236,082] |

Ascending input:

| Algorithm | Go median ns/op [min–max] | Goose median ns/op [min–max] |
|---|---:|---:|
| Go `slices.Sort` baseline | 2,869 [2,507–3,047] | — |
| Signed 64-bit LSD radix | 120,083 [119,463–120,320] | 68,588 [66,396–69,537] |
| Pattern-defeating quicksort | 9,235 [8,745–9,419] | 2,062 [2,043–2,073] |
| Introspective three-way quicksort | 479,105 [472,375–517,647] | 35,936 [35,506–36,193] |
| TimSort run merge | 9,505 [9,445–9,940] | 1,094 [1,084–1,172] |
| Stable merge sort | 123,704 [116,790–134,163] | 49,535 [48,043–50,929] |
| Heap sort | 263,121 [257,075–268,511] | 135,670 [135,035–138,869] |
| Shell sort | 95,256 [83,147–98,555] | 27,431 [27,005–31,763] |
| Comb sort | 203,921 [202,973–220,149] | 50,661 [50,043–50,692] |
| Stable in-place merge sort | 16,035 [16,007–17,742] | 10,260 [9,756–10,368] |
| Insertion sort | 4,718 [4,554–4,805] | 2,973 [2,943–2,977] |
| Cocktail sort | 8,722 [8,657–8,783] | 2,046 [2,016–2,067] |

Descending input:

| Algorithm | Go median ns/op [min–max] | Goose median ns/op [min–max] |
|---|---:|---:|
| Go `slices.Sort` baseline | 3,835 [3,785–4,076] | — |
| Signed 64-bit LSD radix | 107,638 [106,499–110,825] | 65,786 [64,612–66,292] |
| Pattern-defeating quicksort | 9,306 [9,302–10,971] | 3,036 [3,006–3,138] |
| Introspective three-way quicksort | 403,186 [402,009–414,243] | 35,506 [34,412–38,694] |
| TimSort run merge | 11,722 [11,350–12,209] | 3,048 [3,022–3,103] |
| Stable merge sort | 125,313 [119,517–128,191] | 49,519 [47,062–49,676] |
| Heap sort | 302,459 [292,080–314,743] | 139,314 [137,743–146,858] |
| Shell sort | 142,448 [131,150–154,256] | 39,795 [38,192–41,030] |
| Comb sort | 262,502 [253,310–265,924] | 65,727 [62,161–65,890] |
| Stable in-place merge sort | 199,813 [198,889–208,314] | 118,557 [116,647–120,380] |
| Insertion sort | 2,502,475 [2,134,777–2,882,594] | 48,727,950 [47,688,098–48,760,727] |
| Cocktail sort | 15,744,973 [15,439,869–19,457,880] | 4,264,914 [4,074,599–4,378,527] |

32-value duplicate input:

| Algorithm | Go median ns/op [min–max] | Goose median ns/op [min–max] |
|---|---:|---:|
| Go `slices.Sort` baseline | 24,306 [23,791–24,816] | — |
| Signed 64-bit LSD radix | 82,926 [80,901–84,651] | 58,754 [57,622–58,966] |
| Pattern-defeating quicksort | 70,865 [66,266–74,216] | 20,512 [20,427–21,088] |
| Introspective three-way quicksort | 70,270 [69,869–70,625] | 20,507 [20,447–22,175] |
| TimSort run merge | 196,638 [190,818–203,575] | 110,919 [108,573–112,207] |
| Stable merge sort | 219,140 [214,468–220,292] | 105,452 [104,071–106,303] |
| Heap sort | 289,734 [279,761–310,895] | 153,163 [153,091–153,171] |
| Shell sort | 191,310 [188,257–192,385] | 98,504 [93,345–103,802] |
| Comb sort | 254,780 [251,617–256,876] | 101,096 [99,827–103,140] |
| Stable in-place merge sort | 482,244 [480,773–484,487] | 347,852 [334,392–352,894] |
| Insertion sort | 1,062,444 [1,020,144–1,079,569] | 23,125,095 [23,090,858–23,382,911] |
| Cocktail sort | 12,079,369 [12,070,770–12,221,516] | 4,065,479 [4,045,956–4,157,304] |

Worst-case operation cost and auxiliary storage for the same sorting category:

| Algorithm | Worst-case time | Extra space | Stable |
|---|---:|---:|:---:|
| Go `slices.Sort` baseline | O(n log n) | O(log n) stack | No |
| Insertion sort | O(n²) | O(1) | Yes |
| Cocktail sort | O(n²) | O(1) | Yes |
| Comb sort | O(n²) | O(1) | No |
| Shell sort (Ciura gaps) | O(n²) | O(log n) gap list | No |
| Heap sort | O(n log n) | O(1) | No |
| Introspective three-way quicksort | O(n log n) | O(log n) stack | No |
| Pattern-defeating quicksort | O(n log n) | O(log n) stack | No |
| TimSort run merge | O(n log n) | O(n) | Yes |
| Stable merge sort | O(n log n) | O(n) | Yes |
| Stable in-place merge sort | O(n log² n) | O(1) | Yes |
| Signed 64-bit LSD radix | O(p(n + 256)), p ≤ 8 | O(n + 256) | Yes |

### Selection

Each operation selects the median of the same deterministic 32,768-element
`int64` fixture. Introselect and the PDQ-sort baseline copy the input into a
preallocated work slice during each timed operation; input generation and
correctness checks are outside timing. Cells are the median `[minimum–maximum]`
of three 200 ms samples in ns/op. Go reports allocated bytes and allocations;
both measured Go methods allocate zero bytes per operation. Goose is
ahead-of-time compiled with `goose build -O2` and reuses the same work buffer;
comparable allocation counts are not reported for Goose. Both languages verify
the selected value against the sort-based result before timing.

Environment: Go 1.26.4, Goose v2026.4 with GCC 13.3.0, Linux/amd64, AMD Ryzen 9
5950X. Run with `make go-bench-selection` and `make goose-bench-selection`.

| Method | Go median ns/op [min–max] | Goose median ns/op [min–max] |
|---|---:|---:|
| Introselect with BFPRT fallback | 593,371 [574,658–620,853] | 257,105 [251,236–275,071] |
| PDQ sort, then read the median | 2,464,402 [2,459,231–2,523,715] | 1,471,044 [1,420,100–1,472,509] |

Operation bounds for rank selection. `SelectNth` rearranges in place so the
requested value is at its sorted rank, every earlier value is no greater, and
every later value is no smaller. Its linear partition-work budget switches to
the deterministic median-of-medians fallback, keeping the worst-case time
linear. See [Blum, Floyd, Pratt, Rivest, and Tarjan, *Time Bounds for
Selection* (1973)](https://people.csail.mit.edu/rivest/pubs/BFPRT73.pdf).

| Method | Worst-case time | Extra space |
|---|---:|---:|
| Introselect with BFPRT fallback | O(n) | O(log n) stack |
| PDQ sort, then read the median | O(n log n) | O(log n) stack |

### Searching

Median elapsed time for searches in a sorted array of 1,048,576 `int64` values.
The uniform input uses distinct keys spaced by three; the duplicate-heavy input
has groups of four equal keys, with distinct groups spaced by three. Each hit
and miss set has 4,096 queries selected from the same SplitMix64 sequence in Go
and Goose. Misses are one greater than a present key. Each cell is the median
`[minimum–maximum]` of three 200 ms samples in ns/search. All answers are checked
before timing: hits must point to an equal key and misses must return -1.
Goose is ahead-of-time compiled with `goose build -O2`.

Environment: Go 1.26.4, Goose v2026.4 with GCC 13.3.0, Linux/amd64, AMD Ryzen 9
5950X. `slices.BinarySearch` is the Go-only standard-library baseline; the other
rows compare matching Go and Goose implementations. Run with
`make go-bench-search` and `make goose-bench-search`.

Uniform hits:

| Algorithm | Go median ns/search [min–max] | Goose median ns/search [min–max] |
|---|---:|---:|
| Go `slices.BinarySearch` baseline | 124.3 [122.4–127.4] | — |
| Binary search | 164.1 [162.5–166.6] | 130 [129–134] |
| Lower bound plus equality check | 130.1 [129.2–131.9] | 127 [126–128] |
| Jump search | 3,680 [3,540–3,689] | 3,215 [3,142–3,307] |
| Interpolation search | 7.037 [6.885–7.264] | 6 [6–6] |

Uniform misses:

| Algorithm | Go median ns/search [min–max] | Goose median ns/search [min–max] |
|---|---:|---:|
| Go `slices.BinarySearch` baseline | 127.3 [125.7–135.6] | — |
| Binary search | 164.6 [164.0–169.0] | 133 [118–135] |
| Lower bound plus equality check | 131.2 [129.2–133.8] | 132 [128–132] |
| Jump search | 3,663 [3,647–3,701] | 3,105 [3,105–3,124] |
| Interpolation search | 7.397 [7.333–7.711] | 6 [6–6] |

Duplicate-heavy hits:

| Algorithm | Go median ns/search [min–max] | Goose median ns/search [min–max] |
|---|---:|---:|
| Go `slices.BinarySearch` baseline | 120.1 [118.5–124.4] | — |
| Binary search | 150.0 [147.8–161.5] | 121 [110–131] |
| Lower bound plus equality check | 129.2 [128.2–133.9] | 126 [116–135] |
| Jump search | 3,613 [3,606–3,855] | 3,732 [3,422–3,765] |
| Interpolation search | 8.447 [8.207–8.502] | 5 [5–6] |

Duplicate-heavy misses:

| Algorithm | Go median ns/search [min–max] | Goose median ns/search [min–max] |
|---|---:|---:|
| Go `slices.BinarySearch` baseline | 120.2 [116.4–126.7] | — |
| Binary search | 160.7 [159.0–172.1] | 131 [130–132] |
| Lower bound plus equality check | 128.1 [126.8–130.0] | 113 [112–113] |
| Jump search | 3,580 [3,575–3,607] | 3,128 [3,117–3,185] |
| Interpolation search | 12.41 [11.47–13.80] | 10 [10–12] |

Worst-case operation cost and auxiliary storage for the same searching category:

| Algorithm | Search time | Extra space |
|---|---:|---:|
| Go `slices.BinarySearch` baseline | O(log n) | O(1) |
| Binary search | O(log n) | O(1) |
| Lower bound plus equality check | O(log n) | O(1) |
| Jump search | O(√n) | O(1) |
| Interpolation search | O(n) worst case; O(log log n) expected for uniform keys | O(1) |

### Exact byte-pattern search

Each search returns every byte offset, including overlaps. The Go and Goose
implementations receive the same deterministic fixtures: 262,144 SplitMix64
bytes with a 17-byte pattern inserted twice, and 32,768 repeated `a` bytes with
a 64-byte `a` pattern, which exercises overlapping matches. Pattern preprocessing
is outside the timed region; result offsets are checked against the fixed expected
offsets before timing, and Goose checks every measured result. The Go timings are
three 200 ms `go test` samples; Goose is ahead-of-time compiled with `goose build
-O2` and uses three 200 ms samples per algorithm and fixture.

Environment: Go 1.26.4, Goose v2026.4 with GCC 13.3.0, Linux/amd64, AMD Ryzen 9
5950X. Timings are median ns/search with the minimum and maximum of three samples.
Run with `make go-bench-pattern-search` and `make goose-bench-pattern-search`.

| Fixture | Algorithm | Go median ns/search [min–max] | Goose median ns/search [min–max] |
|---|---|---:|---:|
| Random bytes, N=262,144, M=17 | KMP | 399,645 [393,525–409,766] | 210,115 [198,249–212,173] |
| Random bytes, N=262,144, M=17 | Boyer–Moore | 47,341 [46,547–47,409] | 52,818 [52,642–53,279] |
| Periodic overlaps, N=32,768, M=64 | KMP | 257,142 [239,522–300,604] | 48,417 [45,964–57,128] |
| Periodic overlaps, N=32,768, M=64 | Boyer–Moore | 1,928,858 [1,865,078–1,966,784] | 1,441,153 [1,420,402–1,444,850] |

Preprocessing time and auxiliary space (excluding returned match offsets):

| Algorithm | Pattern setup | Find-all worst-case time | Auxiliary space |
|---|---:|---:|---:|
| KMP | O(m) | O(n + k) | O(m) |
| Boyer–Moore (bad-character + good-suffix; no Galil rule) | O(m + σ) | O(nm + k) | O(m + σ) |

Here `n` is text length, `m` is pattern length, `k` is the number of matches,
and `σ = 256` for byte patterns. KMP's bound follows its linear-time prefix
matching construction in the [original KMP paper](https://www.cin.ufpe.br/~paguso/courses/if767/bib/KMP_1977.pdf).
Boyer–Moore often skips much of a high-entropy text, as the random-byte fixture
shows, but this implementation does not use the Galil rule, so periodic inputs
with many overlapping matches can trigger repeated comparisons. See the
[original Boyer–Moore paper](https://www.cs.utexas.edu/~moore/publications/fstrpos.pdf).

### Multi-pattern byte search

Each strategy reports all `(pattern ID, byte offset)` matches for the same
262,144-byte SplitMix64 text over a four-byte alphabet and a dictionary of 32
seven-byte patterns sharing the `ABCD` prefix. Each pattern is inserted once at
a separate offset; the independent naive reference and both implementations
agree on all 538 matches and the shared match checksum `2,138,320,314` (the sum
of `pattern ID × (N + 1) + offset`). This measures a one-shot lookup: each
operation builds the matcher or automaton and searches the text. Output
allocation is included. The Go samples use `go test -benchmem -benchtime=1s
-count=3`; Goose is ahead-of-time compiled with `goose build -O2` and uses three
1 s samples.

Environment: Go 1.26.4, Goose v2026.4 with GCC 13.3.0, Linux/amd64, AMD Ryzen 9
5950X. Timings are median ns/operation with the minimum and maximum of three
samples. The Go benchmark also reports allocation totals; Goose allocation data
is not included because its custom runner does not expose a comparable metric.
Run with `make go-bench-multi-pattern-search` and
`make goose-bench-multi-pattern-search`.

| Strategy | Matches | Go median ns/op [min–max] | Go B/op / allocs | Goose median ns/op [min–max] |
|---|---:|---:|---:|---:|
| Aho–Corasick | 538 | 8,055,900 [7,980,771–8,325,364] | 77,330 / 146 | 2,115,958 [2,045,701–2,139,844] |
| Repeated KMP, 32 patterns | 538 | 43,112,043 [41,232,506–44,177,147] | 13,568 / 268 | 37,921,019 [36,775,278–37,991,669] |

Let `n` be text length, `q` the number of patterns, `L` their total length,
`m` the longest pattern, `k` the number of matches, and `σ = 256` the byte
alphabet. Bounds below describe the current sparse implementations; output
storage is listed separately.

| Strategy | Build/setup | Search after setup | Retained index space |
|---|---:|---:|---:|
| Aho–Corasick, Go map transitions | O(Lm) expected upper bound for trie and failure-link construction | O(n + k) expected | O(L) |
| Aho–Corasick, Goose linked-byte edges | O(Lmσ) upper bound for trie and failure-link construction | O(nσ + k) upper bound | O(L) |
| Repeated KMP | O(L) | O(qn + k) | O(L) |

The classic Aho–Corasick automaton scans one text pass and reports matches via
failure/output links; see the [1975 paper by Aho and Corasick](https://par.cse.nsysu.edu.tw/resource/paper/2022/220913/Efficient%20String%20Matching%20an%20Aid%20to%20Bibliographic%20Search.pdf).
The Go implementation uses hash-map transitions, while Goose walks each state's
linked edge list, so the byte-alphabet factor is explicit in the Goose bounds.
Repeated KMP preprocesses each pattern once per operation, then makes a separate
linear scan of the text for every pattern. Aho–Corasick materializes one `O(k)`
match slice; the repeated-KMP benchmark processes one pattern's `O(k_i)` offsets
at a time, for `O(max k_i)` live output storage and `O(k)` total output volume.
On this one-shot fixture, Aho–Corasick is about 5.4× faster in Go and 17.9×
faster in Goose; the repeated-KMP path uses less Go output memory but makes more
small allocations.

### Polynomial convolution

Both methods multiply two equal-length coefficient arrays modulo 998244353 and
return all `2n−1` coefficients. Inputs come from the same SplitMix64 stream in
Go and Goose, reduced modulo the field. Fixture creation and output validation
are outside the timed region. The complete output is checked against schoolbook
multiplication for `n ≤ 2,048`; at `n = 32,768`, the output is checked using
polynomial evaluation at four points. The checksums and a middle-coefficient
probe are fixed and identical in both implementations. Schoolbook multiplication
is omitted at 32,768 because its quadratic work would dominate the sample.
Each cell is the median `[minimum–maximum]` across three 200 ms samples in
nanoseconds per convolution. Go reports allocations; Goose is built with
`goose build -O2`.

Environment: Go 1.26.4, Goose v2026.4 with GCC 13.3.0, Linux/amd64, AMD Ryzen 9
5950X. Run `make go-test-polynomial-convolution` and
`make goose-test-polynomial-convolution` for correctness checks, or run
`make go-bench-polynomial-convolution` and
`make goose-bench-polynomial-convolution` for measurements.

| Input coefficients per operand | Method | Go median ns/op [min–max] | Go bytes/op (allocs/op) | Goose median ns/op [min–max] | Verified checksum |
|---:|---|---:|---:|---:|---:|
| 256 | Schoolbook | 167,015 [164,912–168,729] | 2,048 (1) | 119,952 [110,023–121,129] | 530,882,615 |
| 256 | NTT | 28,802 [28,765–29,406] | 4,096 (2) | 26,525 [26,019–27,583] | 530,882,615 |
| 2,048 | Schoolbook | 10,414,782 [10,394,471–10,456,458] | 16,384 (1) | 7,022,761 [6,893,135–7,098,237] | 412,736,664 |
| 2,048 | NTT | 273,406 [271,445–280,660] | 32,768 (2) | 255,196 [254,831–288,931] | 412,736,664 |
| 32,768 | NTT | 5,841,420 [5,763,128–5,938,956] | 524,288 (2) | 5,495,558 [5,458,627–5,889,130] | 600,465,638 |

Time and auxiliary-space bounds for an `n × n` convolution. For unequal input
lengths `n` and `m`, replace `n²` with `nm` for schoolbook multiplication and
use `L`, the next power of two at least `n+m−1`, for the NTT.

| Method | Time | Auxiliary space |
|---|---:|---:|
| Schoolbook | O(n²) | O(n) output |
| Number-theoretic transform | O(n log n) | O(n) |

### Suffix-array construction

Each operation builds suffix order and its adjacent LCP array for the same
deterministic 262,144-byte SplitMix64 fixture. The timed operation includes
copying the input and computing the LCP array with Kasai's scan. The old
prefix-doubling constructor is retained as a benchmark baseline. All suffix
orders and LCP values are compared before timing. Each cell is the median
`[minimum–maximum]` from three 200 ms samples in ns/op. Go reports allocation
metrics; Goose's matching allocation counters are not currently reported.

Environment: Go 1.26.4, Goose v2026.4 with GCC 13.3.0, Linux/amd64, AMD Ryzen 9
5950X. Goose is ahead-of-time compiled with `goose build -O2`. Run with
`make go-bench-suffix-array` and `make goose-bench-suffix-array`.

| Constructor | Go median ns/op [min–max] | Go B/op | Go allocs/op | Goose median ns/op [min–max] |
|---|---:|---:|---:|---:|
| SA-IS | 72,443,229 [67,656,155–80,154,294] | 21,472,560 | 31 | 51,739,291 [50,696,205–66,884,264] |
| Prefix doubling | 85,704,122 [78,571,428–112,579,919] | 34,855,904 | 24 | 75,658,752 [69,681,970–80,681,735] |

Construction and operation bounds for the same byte-string index. The byte
alphabet size is `σ = 256`; an internal sentinel adds one symbol. Kasai's LCP
scan is shared by both constructors.

| Operation | SA-IS | Prefix doubling |
|---|---:|---:|
| Suffix-order construction | O(n + σ) time | O(n log n) time |
| Adjacent LCP construction | O(n) time | O(n) time |
| Extra space | O(n + σ) | O(n + σ) |

### Hash maps

Build measurements insert 65,536 deterministic `uint64`/`u64` keys spaced by
three plus one into a fresh map. Values are the key XOR `0x9e3779b97f4a7c15`.
The three custom maps use the same SplitMix64 hash; Cuckoo uses a second hash
with the same salt as Go. Lookups use the populated map and 4,096 queries from
the same deterministic stream in both languages. Each hit query is present;
each miss is above the key range. Cells show the median `[minimum–maximum]` of
three 200 ms samples. All hit and miss queries are validated before timing, and
each hit must return the expected value. Goose is ahead-of-time compiled with
`goose build -O2`.

Environment: Go 1.26.4, Goose v2026.4 with GCC 13.3.0, Linux/amd64, AMD Ryzen 9
5950X. The built-in Go map is the Go-only baseline. Go allocation measurements
use `testing.B.ReportAllocs`; the current Goose runner does not report
comparable allocation counts. Run with `make go-bench-hashmaps` and
`make goose-bench-hashmaps`.

Build:

| Map | Go median ns/map [min–max] | Goose median ns/map [min–max] | Go allocated MiB/map |
|---|---:|---:|---:|
| Go built-in map | 6,930,495 [6,597,607–7,025,599] | — | 4.51 |
| Robin Hood | 9,167,704 [8,925,920–9,238,911] | 4,831,082 [4,710,163–4,935,032] | 10.00 |
| Cuckoo | 18,274,560 [17,763,307–18,987,184] | 9,924,070 [9,691,751–12,733,962] | 24.01 |
| Swiss-inspired | 5,410,183 [5,337,024–5,759,919] | 10,180,755 [9,856,133–10,927,815] | 6.25 |

Lookup:

| Map | Go hit ns/op [min–max] | Goose hit ns/op [min–max] | Go miss ns/op [min–max] | Goose miss ns/op [min–max] |
|---|---:|---:|---:|---:|
| Go built-in map | 17.79 [17.24–18.58] | — | 12.95 [11.26–13.70] | — |
| Robin Hood | 13.45 [12.79–14.09] | 10 [10–11] | 11.80 [11.59–11.89] | 7 [7–7] |
| Cuckoo | 14.85 [14.55–15.04] | 11 [11–11] | 12.31 [12.13–12.35] | 13 [12–13] |
| Swiss-inspired | 18.49 [17.98–19.49] | 43 [41–45] | 10.57 [9.917–10.63] | 38 [37–38] |

Expected operation costs assume well-distributed hashes and the maps' normal
load factors. All have linear worst cases under pathological collisions; the
Cuckoo map's exact overflow stash can therefore make its lookup linear.

| Map | Get | Set | Delete | Space |
|---|---:|---:|---:|---:|
| Go built-in map | O(1) average; O(n) worst | O(1) amortized; O(n) worst during growth | O(1) average; O(n) worst | O(n) |
| Robin Hood | O(1) expected; O(n) worst | O(1) amortized; O(n) worst during growth | O(1) expected; O(n) worst | O(n) |
| Cuckoo | O(1) expected; O(n) worst | O(1) expected amortized; O(n) worst | O(1) expected; O(n) worst | O(n) |
| Swiss-inspired | O(1) expected; O(n) worst | O(1) amortized; O(n) worst during growth | O(1) expected; O(n) worst | O(n) |

### Ordered maps

Each batch builds a map from the same deterministic permutation of 4,096
`int64` keys, performs 4,096 successful and 4,096 unsuccessful lookups,
replaces half the values, then deletes those same 2,048 keys. Map construction,
all operations, and final length reads are timed; fixture generation and
correctness checks are outside the timed region. All implementations verify
the same workload checksum, and Go tests check every remaining key/value pair.
Each cell is the median `[minimum–maximum]` across three 500 ms samples in
nanoseconds per full batch. Go also reports allocated bytes and allocations
per batch. Goose uses `goose build -O2`; Go and Goose use matching operation
sequences, deterministic treap priorities, and geometric zip-tree ranks.

Environment: Go 1.26.4, Goose v2026.4 with GCC 13.3.0, Linux/amd64, AMD Ryzen 9
5950X. Run with `make go-bench-ordered-maps` and
`make goose-bench-ordered-maps`.

| Map | Go median ns/batch [min–max] | Go bytes/batch (allocs/batch) | Goose median ns/batch [min–max] |
|---|---:|---:|---:|
| AVL | 1,529,635 [1,523,395–1,558,732] | 196,633 (4,097) | 1,325,866 [1,306,624–1,372,473] |
| Red-black | 991,095 [987,573–1,079,277] | 196,632 (4,097) | 661,134 [657,698–723,629] |
| B-tree | 1,512,812 [1,497,395–1,522,320] | 182,616 (952) | 1,271,221 [1,224,001–1,301,691] |
| B+ tree | 1,617,618 [1,615,279–1,638,021] | 246,873 (1,103) | 1,250,049 [1,144,852–1,263,992] |
| Treap | 1,548,317 [1,531,031–1,568,485] | 196,640 (4,097) | 1,427,221 [1,336,305–1,447,947] |
| Zip tree | 1,632,203 [1,631,732–1,644,357] | 196,641 (4,097) | 1,538,019 [1,491,678–1,636,484] |

Operation bounds for the measured ordered maps. Treap and zip-tree expectations
assume random priorities or ranks are independent of key order; deterministic
seeds make these measurements repeatable, so callers facing adversarial input
should choose unpredictable seeds.

| Map | Find | Insert / replace | Delete | Rank / select | Range | Space |
|---|---:|---:|---:|---:|---:|---:|
| AVL | O(log n) worst | O(log n) worst | O(log n) worst | O(log n) worst | — | O(n) |
| Red-black | O(log n) worst | O(log n) worst | O(log n) worst | — | — | O(n) |
| B-tree (degree 4) | O(log n) worst | O(log n) worst | O(log n) worst | — | — | O(n) |
| B+ tree (maximum 7 keys per node) | O(log n) worst | O(log n) worst | O(log n) worst | — | O(log n + k) | O(n) |
| Treap | O(log n) expected; O(n) worst | O(log n) expected; O(n) worst | O(log n) expected; O(n) worst | O(log n) expected; O(n) worst | — | O(n) |
| Zip tree | O(log n) expected; O(n) worst | O(log n) expected; O(n) worst | O(log n) expected; O(n) worst | — | — | O(n) |

An em dash means the API does not provide that operation. Treaps combine a
binary-search order on keys with a max-heap order on randomized priorities.
Zip trees use geometric ranks and resolve ties in favor of the smaller key;
the implementation stores ranks in one-byte fields. Both structures have
expected logarithmic operations. See [Aragon and Seidel, *Randomized Search
Trees*](https://faculty.washington.edu/aragon/pubs/rst96.pdf) and [Tarjan, Levy,
and Timmel, *Zip Trees*](https://arxiv.org/abs/1806.06726).

### Priority queues

Each measurement inserts and then removes all 16,384 deterministic nonnegative
63-bit priorities. Go and Goose use the same SplitMix64 input. The timer covers
heap initialization, insertion, and draining; input generation, output storage,
and exact comparison with the sorted reference are outside the timed region.
Each cell is the median `[minimum–maximum]` across three 200 ms samples, in
nanoseconds per full insert-and-drain batch. Go also reports allocated bytes
and allocations per batch; Goose does not currently provide comparable
allocation counts. Goose is ahead-of-time compiled with `goose build -O2`.

Environment: Go 1.26.4, Goose v2026.4 with GCC 13.3.0, Linux/amd64, AMD Ryzen 9
5950X. Run with `make go-bench-priority-queues` and
`make goose-bench-priority-queues`.

| Heap | Go median ns/batch [min–max] | Go bytes/op (allocs/op) | Goose median ns/batch [min–max] |
|---|---:|---:|---:|
| Binary heap | 1,839,442 [1,836,930–1,862,630] | 488,697 (20) | 964,188 [937,640–972,047] |
| 4-ary heap | 2,101,501 [2,061,079–2,112,277] | 488,697 (20) | 648,690 [600,757–655,065] |
| Min-max heap | 3,510,642 [3,447,847–4,072,773] | 488,698 (20) | 1,529,379 [1,488,489–1,596,574] |
| Pairing heap | 4,787,033 [4,734,874–4,802,334] | 5,244,912 (58) | 2,558,013 [2,415,340–2,598,780] |
| Fibonacci heap | 9,498,523 [8,578,691–11,177,659] | 5,060,094 (42) | 5,870,298 [5,842,056–6,073,163] |

Operation bounds for the implemented heaps. Push bounds include amortized
dynamic-array growth where applicable; pairing-heap and Fibonacci-heap bounds
are amortized. Pairing-heap decrease-key uses the proven upper bound for the
standard two-pass variant; its tight bound remains open.

| Heap | Build | Push | Peek min / max | Pop min / max | Decrease key | Delete by handle | Space |
|---|---:|---:|---:|---:|---:|---:|---:|
| Binary heap | — | O(log n) amortized | O(1) / — | O(log n) / — | — | — | O(n) |
| D-ary heap | O(n) | O(log_d n) amortized | O(1) / — | O(d log_d n) / — | — | — | O(n) |
| Min-max heap | O(n) | O(log n) amortized | O(1) / O(1) | O(log n) / O(log n) | — | — | O(n) |
| Pairing heap | — | O(1) amortized | O(1) / — | O(log n) amortized / — | O(2^√(log log n)) amortized | — | O(n) |
| Fibonacci heap | — | O(1) amortized | O(1) / — | O(log n) amortized / — | O(1) amortized | O(log n) amortized | O(n) |

An em dash means the API does not provide that operation. Pairing-heap bounds
follow [Pettie's analysis of the standard two-pass heap](https://drops.dagstuhl.de/entities/document/10.4230/DagSemProc.06091.5); Fibonacci-heap bounds follow [Fredman and Tarjan](https://doi.org/10.1145/28869.28874).

### Integer predecessor sets

The comparison uses the same 2,048 keys from a 12-bit universe (`U=4,096`),
with identical deterministic insert, hit, miss, predecessor, and successor
queries in both languages. Each implementation checks every query against a
sorted reference before timing. Build measures a fresh set; lookup columns are
median ns/op. Cells show median `[minimum–maximum]` across three 500 ms samples.
Go uses `go test`; Goose uses an AOT executable from `goose build -O2` and its
monotonic clock (not the unoptimized TinyCC `goose run` path). The runners also
verify checksums for every timed sample.

Environment: Go 1.26.4; Goose v2026.4 with GCC 13.3.0; Linux/amd64, AMD Ryzen 9
5950X. Run the measurements with `make go-bench-ordered-sets` and
`make goose-bench-ordered-sets`.

| Set | Language | Build 2,048 (ns/set) | Contains hit (ns/op) | Contains miss (ns/op) | Predecessor (ns/op) | Successor (ns/op) |
|---|---|---:|---:|---:|---:|---:|
| X-fast | Go | 3,998,464 [3,910,501–4,325,718] | 17.7 [15.8–19.8] | 15.0 [10.2–18.9] | 89.7 [84.1–105.1] | 99.1 [90.2–113.9] |
| X-fast | Goose | 1,019,800 [837,238–1,037,228] | 5.4 [5.3–5.4] | 6.9 [6.7–7.1] | 55.8 [54.7–72.0] | 117.9 [57.0–118.5] |
| Y-fast | Go | 1,650,204 [1,644,333–1,766,984] | 219.4 [171.8–223.2] | 91.2 [90.2–115.2] | 171.8 [128.6–225.2] | 153.3 [147.0–171.9] |
| Y-fast | Goose | 552,520 [530,267–878,844] | 98.6 [98.0–144.4] | 54.9 [54.9–69.2] | 131.8 [131.1–138.6] | 139.7 [135.5–161.3] |
| van Emde Boas | Go | 44,787 [44,476–47,617] | 5.4 [5.1–7.5] | 6.1 [5.3–6.4] | 11.4 [10.8–12.4] | 9.2 [9.2–10.1] |
| van Emde Boas | Goose | 24,533 [22,967–25,634] | 4.2 [4.2–4.4] | 3.9 [3.8–4.3] | 62.5 [58.5–64.0] | 40.9 [36.6–50.1] |

Go build allocations are shown separately because this comparison does not
measure Goose allocation counts:

| Set | Go build B/op | Go build allocs/op |
|---|---:|---:|
| X-fast | 1,751,584 | 164 |
| Y-fast | 485,208 | 151 |
| van Emde Boas | 5,816 | 68 |

Theoretical operation bounds for the same ordered-set category:

| Set | Contains | Insert / delete | Min / max | Predecessor / successor | Space |
|---|---:|---:|---:|---:|---:|
| X-fast | O(1) expected | O(log U) expected | O(1) | O(log log U) expected | O(n log U) |
| Y-fast | O(log log U) expected | O(log log U) expected | O(log log U) expected | O(log log U) expected | O(n) expected |
| van Emde Boas | O(log log U) worst | O(log log U) worst | O(1) | O(log log U) worst | O(U) worst |

The van Emde Boas set supports 1–20-bit universes. X-fast and Y-fast support
1–64-bit universes. The Y-fast trie indexes a random 1/log(U) sample in an
X-fast trie and stores each sample's interval in a randomized treap. The X-fast
trie uses prefix hash tables and O(n log U) space; it supports full-width
64-bit keys.

### Static range quantiles

The Go and Goose Wavelet Matrices index the same 32,768 deterministic `int64`
values, generated from SplitMix64 and restricted to a 20-bit universe. The
workload contains 512 fixed windows of 2,048 values each. It measures
`KthSmallest`, `CountLess`, and `RangeCount` on a prebuilt index; construction
and query generation are outside the timed region. Before timing, every
quantile is checked against a sorted window and both count operations against
direct scans. Each timed batch also checks its result checksum. Cells show the
median `[minimum–maximum]` ns/query across three 200 ms samples. Goose is
ahead-of-time compiled with `goose build -O2`.

Environment: Go 1.26.4; Goose v2026.4 with GCC 13.3.0; Linux/amd64, AMD Ryzen 9
5950X. Run the checks and measurements with `make go-test-wavelet-matrix`,
`make goose-test-wavelet-matrix`, `make go-bench-wavelet-matrix`, and
`make goose-bench-wavelet-matrix`.

| Operation | Go median ns/query [min–max] | Goose median ns/query [min–max] |
|---|---:|---:|
| `KthSmallest` — O(log σ) | 136.6 [116.6–139.4] | 505 [494–524] |
| `CountLess` — O(log σ) | 135.4 [134.0–147.2] | 600 [554–650] |
| `RangeCount` — O(log σ) | 372.6 [358.7–377.9] | 1,036 [1,026–1,088] |

The index takes O(n log n + n log σ) construction time. It stores O(n log σ)
bitvector bits, O((n/64) log σ) rank-directory words, and O(n + σ) words for
the retained sequence and alphabet. `Access` is O(1) because the original
values are retained. `KthSmallest`, `CountLess`, and `RangeCount` each take
O(log σ), where σ is the number of distinct indexed values; `RangeCount`
performs two rank traversals. Go reports zero heap allocations for each timed
512-query batch; the Goose compiler does not report comparable allocation
counts.

### Static range minimum queries

Fischer–Heun, disjoint sparse table, and segment tree answer the same 2,048
non-empty windows over 32,768 deterministic, distinct `int64` values. The
values use the same SplitMix64 sequence in Go and Goose. Query spans range from
1 to 2,048 elements. Each index is built before timing; every query is checked
against a direct scan first, and every timed batch verifies its checksum.
Cells show median `[minimum–maximum]` ns/query across three 200 ms samples.
Fischer–Heun returns the minimum index, so its timed query includes reading the
indexed value. Goose is ahead-of-time compiled with `goose build -O2`.

Environment: Go 1.26.4; Goose v2026.4 with GCC 13.3.0; Linux/amd64, AMD Ryzen 9
5950X. Run the checks and measurements with `make go-test-static-rmq`,
`make goose-test-static-rmq`, `make go-bench-static-rmq`, and
`make goose-bench-static-rmq`.

| Structure | Query complexity | Go median ns/query [min–max] | Goose median ns/query [min–max] |
|---|---:|---:|---:|
| Fischer–Heun | O(1) | 26.26 [25.81–26.84] | 51 [37–55] |
| Disjoint sparse table | O(1) | 6.843 [6.631–7.204] | 17 [14–18] |
| Segment tree | O(log n) | 91.57 [83.42–92.91] | 54 [53–56] |

Build, update, and storage bounds for these range-minimum structures:

| Structure | Build / preprocessing | Range minimum | Point update | Space |
|---|---:|---:|---:|---:|
| Fischer–Heun | O(n) | O(1) | — | O(n) |
| Disjoint sparse table | O(n log n) | O(1) | — | O(n log n) |
| Segment tree | O(n) | O(log n) | O(log n) | O(n) |

Go reports zero heap allocations per timed 2,048-query batch. The Goose
compiler does not report comparable allocation counts.

Go collection operations report empty or out-of-range results with booleans.
Goose collection `pop`, `remove`, and indexed `at` operations assert their
non-empty or in-range preconditions; insertion and update operations return a
boolean when their index can be rejected without mutating the collection.
Go Dijkstra, DAG shortest paths, A*, Bellman–Ford, Floyd–Warshall, Johnson,
Hungarian assignment, Dinic, push-relabel, min-cost max-flow, Hopcroft–Karp, and
topological sort return errors for invalid input; DAG shortest paths reject
cycles anywhere in the graph and report `int64` distance overflow. Min-cost max-flow rejects initial negative-cost
cycles and reports arithmetic overflow. `Solve2SAT` returns errors for invalid
variable counts and literals; valid unsatisfiable formulas return no assignment
without an error.
`OfflineDynamicConnectivity` returns errors for invalid vertices, event kinds,
duplicate active edge IDs, and removals of inactive IDs; successful results are
in query order. The Goose implementation returns `false` for the same invalid
timelines.
Go Eulerian trail functions return `ErrNoEulerianTrail` when degree or
connectivity conditions prevent using every edge exactly once.
`NewLCAIndex` rejects invalid roots and graphs that are not connected trees.
`ImmediateDominators` validates every endpoint and returns `-1` for vertices
unreachable from the selected root; the root's immediate dominator is itself.
Goose provides the same result using compressed sparse rows and returns `false`
for invalid input.
`NewGomoryHuTree` requires at least two vertices and nonnegative undirected
weighted edges; it returns an error for invalid endpoints or pairwise cut
overflow. `MinCut` returns false for invalid vertices or a same-vertex query.
`NewHeavyLightTree` also rejects invalid endpoints, cycles, and disconnected
graphs; its path folds preserve vertex order even when the monoid is
noncommutative.
`NewCentroidNearest` accepts only connected unweighted trees. `Activate` and
`Deactivate` require a real state change; `NearestDistance` returns false when
the vertex is invalid or no vertex is active.
`NewMinLiChaoTree` requires strictly increasing coordinates. `AddLine` rejects
line evaluations that exceed `int64`; `Query` accepts only configured
coordinates. The Goose Li Chao initializer, insertion, and query functions
return `false` for invalid input or overflow.
`NewImplicitTreap` requires a monoid identity and combine function; its seed
controls reproducible pseudo-random priorities. Indexed edits, range reversal,
and ordered folds have expected O(log n) time when the priority stream is not
adversarial. Goose uses the same indexed sequence and ordered-fold semantics.
`AVLTree.Rank` counts keys strictly below a key (including the insertion rank for
missing keys), and `Select` returns the zero-based entry in sorted order. Both
operations take O(log n) worst-case time; Goose provides the same operations.
`HungarianMinCost` returns one assigned column per row when rows do not exceed
columns; if there are more rows, unmatched rows contain `-1`. It supports
negative costs and reports checked arithmetic overflow.
`AStar` requires nonnegative edge weights and a nonnegative admissible heuristic
that is zero at the target; it reopens vertices for inconsistent heuristics.
The caller is responsible for keeping the heuristic admissible.
Bellman–Ford reports reachable negative cycles; Floyd–Warshall and Johnson
report any negative cycle. All three shortest-path APIs report distances
outside the supported `int64` range. Dinic and
push-relabel report when the maximum flow exceeds `int64` or internal excess
overflows. Kruskal returns the minimum forest for disconnected
graphs and errors if its total weight exceeds `int64`. `StoerWagnerMinCut`
accepts nonnegative undirected weights, sums parallel edges, ignores self-loops,
and returns one sorted cut side; it errors if the minimum cut exceeds `int64`.
Goose Stoer–Wagner returns `false` for invalid input or an unrepresentable cut.
`EdmondsMaximumMatching` returns a symmetric partner array with `-1` for
unmatched vertices; it ignores self-loops, accepts parallel edges, and rejects
invalid endpoints. Goose Edmonds matching returns `false` for invalid input.
Goose Dijkstra, DAG shortest paths, A*, Bellman–Ford, Floyd–Warshall, Johnson,
Hungarian assignment, Dinic, push-relabel, min-cost max-flow, Hopcroft–Karp, topological sort,
undirected low-link, 2-SAT, and Kruskal return `false` for invalid input; Goose
DAG shortest paths and topological sort also return `false` for cycles. DAG
shortest paths also return `false` for distance overflow. Goose min-cost max-flow
returns `false` for negative-cost cycles or arithmetic overflow. Goose Eulerian
trail functions return `false`
when no full trail exists; Goose LCA construction returns `false` for invalid
roots or non-trees.

Goose Bellman–Ford returns `false` for reachable negative cycles; Floyd–Warshall
and Johnson do so for any negative cycle. All three return `false` for distance
overflow. Goose Hungarian assignment also returns `false` for arithmetic
overflow. Goose Dinic and Kruskal return `false` if the result exceeds
`int64`. Goose push-relabel also returns `false` if the maximum flow or
temporary excess exceeds its supported range. Go knapsack returns errors for
invalid input; Goose knapsack returns `-1` for invalid input or an
unrepresentable value. Goose `solve_2sat` reports valid unsatisfiable formulas
through its separate satisfiability result.
Spatial range bounds are closed. The Goose k-d tree stores point-major flat
coordinates with a parallel value slice; the Goose R-tree uses fixed-size node
arrays for one through eight dimensions.

### Minimum spanning forests

Kruskal, Borůvka, and Prim use the same deterministic connected graph: 4,096 vertices
and 32,768 undirected weighted edges. A chain guarantees connectivity; remaining
edges and weights come from the same SplitMix64 sequence in both languages.
Weights are bounded to keep the forest total within `int64`. Before measurement,
each implementation is checked against Kruskal's minimum total weight and forest
edge count; property tests also check acyclicity on deterministic random graphs.
Each benchmark's final result is checked as well. Times are medians
`[minimum–maximum]` across three 200 ms samples per algorithm. Go reports
allocation counts; the Goose runner does not.

Environment: Go 1.26.4, Goose v2026.4 with GCC 13.3.0, Linux/amd64, AMD Ryzen 9
5950X. Run with `make go-bench-mst` and `make goose-bench-mst`.

| Algorithm | Go median ns/forest [min–max] | Go B/op | Go allocs/op | Goose median ns/forest [min–max] |
|---|---:|---:|---:|---:|
| Kruskal | 3,127,509 [3,106,420–3,330,225] | 950,272 | 4 | 2,660,898 [2,616,452–2,828,112] |
| Prim | 3,364,542 [3,298,956–3,393,911] | 1,282,049 | 7 | 2,160,994 [2,110,433–2,182,252] |
| Borůvka | 2,498,761 [2,446,432–2,526,528] | 229,376 | 5 | 1,441,749 [1,424,877–1,567,059] |

| Algorithm | Worst-case time | Auxiliary space, excluding input and returned forest |
|---|---:|---:|
| Kruskal | O(E log E) | O(V + E) for disjoint-set state and sorted edge copy |
| Prim with indexed binary heap | O((V + E) log V) | O(V + E) |
| Borůvka | O(V + E α(V) log V) | O(V) |

These are local reference measurements for the checked-in implementations and
toolchains; they are not a general ranking of Go and Goose.

### Point-to-point shortest paths

Early-stop Dijkstra, bidirectional Dijkstra, four-landmark ALT A*, and
Contraction Hierarchy queries use the same deterministic weighted 24×24
undirected grid (576 vertices, 2,208 directed arcs) and 128 fixed source/target
pairs. ALT uses the four grid corners as landmarks. Graph setup and index
construction are outside the timed region; every pair is checked against
direct Dijkstra before timing. The Dijkstra baseline stops when the target is
settled. Values are medians `[minimum–maximum]` from three 200 ms samples in
ns/query. Go also reports allocations. Goose uses the same graph, queries, and
sample duration. Run with `make go-bench-landmark-astar` and
`make goose-bench-landmark-astar`.

Environment: Go 1.26.4, Goose v2026.4 with GCC 13.3.0, Linux/amd64, AMD Ryzen 9
5950X.

| Algorithm | Go median ns/query [min–max] | Go B/op | Go allocs/op | Goose median ns/query [min–max] |
|---|---:|---:|---:|---:|
| Early-stop Dijkstra | 74,324 [70,307–85,223] | 7,573 | 8 | 30,212 [28,808–34,589] |
| Bidirectional Dijkstra | 88,136 [80,343–104,092] | 13,740 | 15 | 25,938 [25,908–26,395] |
| Four-landmark ALT A* | 35,616 [34,522–37,050] | 9,259 | 8 | 7,005 [6,933–7,069] |
| Contraction Hierarchy | 137,854 [133,025–149,950] | 14,598 | 15 | 35,845 [35,190–36,943] |

With four corner landmarks, ALT A* is the fastest method in this workload in
both languages. Go's bidirectional and direct Dijkstra ranges overlap, so this
run does not show a reliable Go speed difference between them. Goose
bidirectional Dijkstra is faster than its direct baseline. Contraction
Hierarchy is slower here; it targets repeated routes on suitable road networks.
These results describe this graph and query set, and do not guarantee the same
ordering on other inputs. Go ranges were wider on this run, so small differences
should not be treated as wins.

| Algorithm | Preprocessing and query time | Auxiliary space |
|---|---|---|
| Early-stop Dijkstra | O((V + E) log E) per point-to-point query with a lazy binary heap | O(V) query state |
| Bidirectional Dijkstra | O((V + E) log E) worst case per query; often scans fewer vertices; reverse adjacency is built in O(V + E) | O(V + E) for forward/reverse adjacency and O(V) query state |
| Four-landmark ALT A* | O(V + E + L(V + E) log E) preprocessing and O((V + E)(log E + L)) per query, for L landmarks | O(V + E + LV) |
| Contraction Hierarchy | Output-sensitive witness-search preprocessing is O(V² (V + E + S) log(V + E + S)); one query is O((V + E + S) log(V + E + S)), where S is the number of shortcuts | O(V + E + S) for the index and O(V) query state |

The hierarchy bound is a coarse output-sensitive worst-case bound, not a
practical estimate. Shortcut counts and query work depend strongly on graph
structure and contraction order.

### K shortest loopless paths

Yen’s algorithm returns up to eight distinct simple routes from vertex 0 to
vertex 143 on the same deterministic 12×12 undirected weighted grid (144
vertices, 528 directed arcs). Graph construction is outside the timed region in
both languages. Each measured operation returns eight routes; correctness checks
verify the route count and checksum on every iteration. Values are medians
[minimum–maximum] from three 200 ms samples in ns/call. Go also reports
allocations. Run with `make go-bench-yen-k-shortest` and
`make goose-bench-yen-k-shortest`.

Environment: Go 1.26.4, Goose v2026.4 with GCC 13.3.0, Linux/amd64, AMD Ryzen 9
5950X.

| Algorithm | Go median ns/call [min–max] | Go B/op | Go allocs/op | Goose median ns/call [min–max] |
|---|---:|---:|---:|---:|
| Yen spur-path enumeration (K=8) | 4,837,537 [4,595,121–6,349,920] | 653,893 | 2,336 | 1,052,810 [939,966–1,109,593] |

The Go timing range was wide on this run; treat these as local reference
measurements, not a language ranking. The implementations use the same graph,
query pair, K value, and correctness checksum.

| Algorithm | Preprocessing and query time | Auxiliary space |
|---|---|---|
| Yen loopless K-path enumeration | Expected O(V + E log E) graph construction; expected O(KV(E + V) log(E + V) + KV²) per query with lazy-heap Dijkstra and materialized candidates | O(V + E + KV²), including retained candidate and result paths |

Here V and E are the graph size, and K is the requested result count. The query
bound performs up to V spur searches for each of K accepted routes. Parallel
arcs are treated as one minimum-weight transition, self-loops are ignored in
loopless routes, and complete paths are compared when hashes collide. Equal-cost
route order is deterministic but unspecified.

### Two edge-disjoint shortest paths

Suurballe finds the minimum-total-weight pair of edge-disjoint routes from
vertex 0 to vertex 143 on the same deterministic 12×12 undirected weighted
grid (144 vertices, 528 directed arcs). The comparison baseline sends two units
through the existing successive-shortest-path min-cost-flow implementation.
Both include algorithm graph construction in each timed call, verify that two
routes or units are returned, and check the same optimum cost. Min-cost flow
reports flow and cost; only Suurballe reconstructs both original edge-ID paths.
Values are medians [minimum–maximum] from three 200 ms samples in ns/call. Go
also reports allocations. Run with `make go-bench-suurballe` and
`make goose-bench-suurballe`.

Environment: Go 1.26.4, Goose v2026.4 with GCC 13.3.0, Linux/amd64, AMD Ryzen 9
5950X.

| Method | Go median ns/call [min–max] | Go B/op | Go allocs/op | Goose median ns/call [min–max] |
|---|---:|---:|---:|---:|
| Suurballe | 94,347 [90,635–94,463] | 58,690 | 473 | 14,615 [12,699–17,478] |
| Min-cost max-flow (2 units) | 130,064 [130,003–134,158] | 71,859 | 800 | 23,163 [22,178–25,470] |

On this grid, Suurballe has lower median time and fewer Go allocations than
the general min-cost-flow baseline. These local measurements do not predict
results for other graph shapes or costs.

| Method | Query time | Auxiliary space |
|---|---|---|
| Suurballe (two paths) | O((V + E) log(V + E)) with two lazy-heap Dijkstra searches; edge-disjoint path decomposition is O(V + E) | O(V + E) |
| Successive-shortest-path min-cost flow (A augmentations) | O(VE + A E log(E + V)) for initial Bellman–Ford potentials and A Dijkstra augmentations | O(V + E) |

Here V and E are graph size. The min-cost-flow comparison sends A=2 units; its
general API also supports signed costs when the residual graph has no negative
cycle. Suurballe requires nonnegative input weights and returns an error if
fewer than two edge-disjoint paths exist.

### Maximum flow

Dinic and highest-label push-relabel solve the same two deterministic layered
directed networks. The dense case has 8 layers of 32 vertices (258 vertices,
7,232 arcs); the sparse case has 64 layers of 8 vertices (514 vertices,
4,048 arcs). Source and sink capacities use the same deterministic formulas in
Go and Goose. Every inter-layer arc has capacity greater than the maximum
possible source or sink cut, so the exact maximum flow is the smaller of those
two boundary-capacity sums. Both solvers are checked against that value; Go
also verifies the residual minimum-cut certificate. Fixture construction is
outside the timed region, while residual graph construction is part of each
solver call. Values are medians [minimum–maximum] from three 200 ms samples in
ns/call. Go reports allocations; Goose is compiled ahead of time with
`goose build -O2`.

Environment: Go 1.26.4, Goose v2026.4 with GCC 13.3.0, Linux/amd64, AMD Ryzen 9
5950X. The two languages use equivalent implementations and inputs, but the
compiler toolchains differ. These results describe only the two layered
workloads and are not a general ranking.

| Network | Method | Go median ns/call [min–max] | Go B/op | Go allocs/op | Goose median ns/call [min–max] |
|---|---|---:|---:|---:|---:|
| Dense layered 8×32 | Dinic | 304,713 [303,015–323,648] | 514,422 | 1,810 | 189,579 [184,349–196,659] |
| Dense layered 8×32 | Highest-label push-relabel | 351,553 [326,362–400,716] | 524,435 | 1,813 | 440,903 [379,944–564,163] |
| Sparse layered 64×8 | Dinic | 153,954 [147,959–169,709] | 291,314 | 2,574 | 38,188 [37,435–38,823] |
| Sparse layered 64×8 | Highest-label push-relabel | 244,475 [241,788–254,096] | 310,834 | 2,577 | 78,843 [73,996–93,752] |

| Method | Worst-case time | Auxiliary space |
|---|---|---|
| Dinic | O(V²E) | O(V+E) |
| Highest-label push-relabel with gap heuristic | O(V²√E + VE); O(V²√E) for simple directed graphs | O(V+E) |

Here V is the number of vertices and E is the number of directed input arcs.
The highest-label bound combines O(V²√E) push/relabel work with O(VE) scans
over adjacency lists when parallel arcs are accepted. The dense and sparse
measurements use simple directed graphs. See [Even and Tarjan on Dinic's
algorithm](https://doi.org/10.1137/0204043) and [Cheriyan and Maheshwari on the
highest-label rule](https://doi.org/10.1137/0218072). Run the matched
correctness checks and benchmarks with `make go-test-max-flow`,
`make goose-test-max-flow`, `make go-bench-max-flow`, and
`make goose-bench-max-flow`.

### Strongly connected components

Iterative Tarjan, Kosaraju–Sharir, and Gabow partition the same 8,192-vertex
directed graphs. The first workload has 1,024 strongly connected components of 8
vertices, joined by one-way edges between consecutive groups (32,752 arcs).
The second is one large strongly connected component with 32,768 arcs. Both
results are checked against the planted partition. Fixture construction is
outside timing; traversal, algorithm-specific workspace, and result storage are
included. Values are medians [minimum–maximum] from three 200 ms
samples in ns/call. Go reports allocations; Goose is compiled ahead of time
with `goose build -O2`.

Environment: Go 1.26.4, Goose v2026.4 with GCC 13.3.0, Linux/amd64, AMD Ryzen 9
5950X. Go uses adjacency lists and returns nested component slices; Goose uses
CSR input and flat component offsets/vertices. The algorithm comparison within
each language uses the same input and output representation. Toolchain and API
representation differences mean the Go and Goose absolute times are not a
direct language ranking.

| Graph | Method | Go median ns/call [min–max] | Go B/op | Go allocs/op | Goose median ns/call [min–max] |
|---|---|---:|---:|---:|---:|
| 1,024 components of 8 (V=8,192; E=32,752) | Tarjan | 1,880,874 [1,683,750–2,017,936] | 583,652 | 4,112 | 267,217 [220,738–320,163] |
| 1,024 components of 8 (V=8,192; E=32,752) | Kosaraju–Sharir | 2,636,546 [1,866,079–2,830,455] | 919,531 | 4,114 | 465,653 [455,297–470,016] |
| 1,024 components of 8 (V=8,192; E=32,752) | Gabow path-based | 1,376,044 [1,220,054–1,453,598] | 575,463 | 4,111 | 210,593 [187,116–216,757] |
| One large component (V=8,192; E=32,768) | Tarjan | 1,293,305 [1,109,305–1,313,184] | 660,772 | 25 | 256,644 [239,246–271,423] |
| One large component (V=8,192; E=32,768) | Kosaraju–Sharir | 1,742,844 [1,717,992–2,250,867] | 996,655 | 27 | 368,495 [326,937–407,986] |
| One large component (V=8,192; E=32,768) | Gabow path-based | 1,340,567 [1,231,127–1,391,992] | 652,571 | 24 | 254,268 [230,417–315,189] |

| Algorithm | Time | Auxiliary space |
|---|---|---|
| Tarjan | O(V+E) | O(V) |
| Kosaraju–Sharir | O(V+E) | O(V+E), including the transposed graph |
| Gabow path-based | O(V+E) | O(V) |

Here V and E are the directed graph's vertex and arc counts; auxiliary space
excludes input and returned components. Tarjan and Gabow each make one DFS pass;
Gabow maintains preorder numbers plus a path stack and a candidate-root stack.
Kosaraju–Sharir makes two passes and stores the transpose. See [Tarjan's linear
graph algorithms](https://doi.org/10.1137/0201010), the [Princeton
Kosaraju–Sharir reference](https://algs4.cs.princeton.edu/code/javadoc/edu/princeton/cs/algs4/KosarajuSharirSCC.html),
and [Gabow's path-based DFS algorithm](https://doi.org/10.1016/S0020-0190(00)00051-X).
Run `make go-test-scc`, `make goose-test-scc`, `make go-bench-scc`, and
`make goose-bench-scc` for the paired checks and benchmarks.

### All-pairs shortest paths

Floyd–Warshall and Johnson are checked on the same deterministic, simple
directed graphs. Both workloads have 256 vertices and a directed ring; sparse
adds arcs to 2,048 total, while dense adds arcs to 12,288 total. Edge weights
include negative values but have no negative cycles: each edge is a positive
reduced cost plus a vertex-potential difference. The complete distance matrices
are compared before timing, and fixed edge-list checksums guard against fixture
drift across Go and Goose. Matrix allocation and algorithm workspace are
included. Go reports memory allocations. Values are medians [minimum–maximum]
from three one-second samples in ns/call. Goose is compiled ahead of time with
`goose build -O2`.

Environment: Go 1.26.4, Goose v2026.4 with GCC 13.3.0, Linux/amd64, AMD Ryzen 9
5950X. Timings compare the algorithms within each language; absolute Go and
Goose results are not a direct language ranking.

| Graph | Method | Go median ns/call [min–max] | Go B/op | Go allocs/op | Goose median ns/call [min–max] |
|---|---|---:|---:|---:|---:|
| Sparse (V=256, E=2,048) | Floyd–Warshall | 30,942,327 [28,828,537–31,631,636] | 530,818 | 257 | 35,257,105 [30,653,523–36,125,889] |
| Sparse (V=256, E=2,048) | Johnson | 16,396,005 [16,305,940–17,625,176] | 6,500,765 | 6,069 | 10,282,983 [10,037,395–10,329,182] |
| Dense (V=256, E=12,288) | Floyd–Warshall | 30,162,939 [29,711,163–31,140,539] | 530,816 | 257 | 41,146,100 [37,227,149–43,644,071] |
| Dense (V=256, E=12,288) | Johnson | 30,382,591 [30,162,166–31,784,968] | 10,903,166 | 7,696 | 21,021,274 [20,746,095–21,142,937] |

| Algorithm | Time | Space (including output) |
|---|---|---|
| Floyd–Warshall | O(V³ + E) | O(V²) |
| Johnson | O(VE + V(V+E) log E) | O(V² + E) |

Here V and E are the vertex and arc counts. Johnson first runs Bellman–Ford to
compute potentials, then runs Dijkstra from every source; its full distance
matrix uses O(V²) space. Floyd–Warshall has predictable O(V³) work and is a
strong fit for dense graphs, while Johnson uses less work for sparse graphs.
On these fixtures, Go Johnson leads on sparse input and Floyd–Warshall is
slightly faster on dense input; the ranges overlap there. Goose Johnson is
faster on both fixtures. See [Floyd's original all-pairs recurrence](https://doi.org/10.1145/367766.368168)
and [Johnson's sparse-graph algorithm](https://doi.org/10.1145/321992.321993). Run `make go-test-apsp`,
`make goose-test-apsp`, `make go-bench-apsp`, and `make goose-bench-apsp` for the
shared correctness checks and benchmarks.

## Checks

The Makefile is the command entry point:

```sh
make verify
```

It runs Go tests, `go vet`, and the Goose programs as executable checks. Set
`GOOSE_BIN` to the Goose language compiler if it is not at the local default
path.

## Algorithm selection

Implemented algorithms and data structures are documented with primary-source
references in [`docs/algorithm-research.md`](docs/algorithm-research.md). The
goal is to provide useful, tested implementations rather than claim one
structure is universally fastest; workload and key distribution matter.
