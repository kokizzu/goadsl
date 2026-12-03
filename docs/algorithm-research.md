# Algorithm research and implementation queue

The former bounty list is a requirements inventory, not a ranking. Point
values have been dropped. The following candidates are grounded in primary
implementation notes or research papers and are prioritized by broad utility
and fit with the original repository.

## High-value additions

| Candidate | Why it belongs | Status | Source |
|---|---|---|---|
| Pattern-defeating quicksort (PDQsort) | Strong general-purpose comparison sort with pattern breaking, nearly-sorted detection, duplicate-aware partitioning, and a heapsort fallback. | Implemented in Go and Goose | [Go slices sort source](https://go.dev/src/slices/zsortordered.go) |
| Disjoint-set union (union-find) | Maintains incremental connected components with path compression and size-based linking; useful for Kruskal and connectivity workloads. | Implemented in Go and Goose | [Boost disjoint sets](https://www.boost.org/latest/libs/graph/doc/html/graph/algorithms/utility/disjoint_sets.html) |
| TimSort | Stable adaptive sort using natural runs, minrun extension, and a balanced merge stack. This implementation omits galloping mode. | Implemented in Go and Goose | [OpenJDK TimSort](https://github.com/openjdk/jdk/blob/master/src/java.base/share/classes/java/util/TimSort.java) |
| AVL tree | Height-balanced ordered map with worst-case logarithmic lookup, insertion, and deletion. | Implemented in Go and Goose | [GNU libavl balancing rule](https://adtinfo.org/libavl.html/AVL-Balancing-Rule.html) |
| Red-black tree | Parent-linked binary-search map with color invariants, rotations, and worst-case logarithmic lookup, insertion, and deletion. | Implemented in Go and Goose | [GNU libavl insertion](https://adtinfo.org/libavl.html/Inserting-into-a-PRB-Tree.html), [deletion](https://adtinfo.org/libavl.html/Deleting-from-a-PRB-Tree.html) |
| Robin Hood hash map | Open addressing that gives entries with longer probe distances priority, with backward-shift deletion and explicit generic hash/equality functions. | Implemented in Go and Goose | [Celis, Robin Hood Hashing](https://cs.uwaterloo.ca/research/tr/1986/CS-86-14.pdf) |
| Swiss-inspired control-byte map | 16-slot groups and 7-bit fingerprints filter key comparisons. Go uses SSE2 control masks on amd64 with a portable fallback; Goose uses a `simd fn` scan with the same scalar semantics. | Implemented in Go and Goose | [Abseil Swiss Tables design](https://abseil.io/about/design/swisstables), [Go Swiss Table design](https://go.dev/blog/swisstable), [Goose SIMD reference](https://aardappel.github.io/goose/docs/reference.html) |
| B-tree | Multiway ordered map with bounded node occupancy, shallow height, and split/borrow/merge updates. | Implemented in Go and Goose | [Google's generic Go B-tree](https://github.com/google/btree) |
| B+ tree | Balanced ordered map with values in linked leaves, separator-only internal nodes, range scans, and split/borrow/merge updates. | Implemented in Go and Goose | [Jannink, B+ tree deletion](https://cs.stanford.edu/people/chrismre/cs346/jannink.pdf) |
| Adaptive radix tree (ART) | Path-compressed keys and adaptive Node4/16/48/256 layouts support byte-ordered traversal, prefix queries, and range scans. | Implemented in Go and Goose | [Leis, Kemper, and Neumann, ART](https://db.in.tum.de/~leis/papers/ART.pdf) |
| Bloom filter | Generic approximate-membership filter sized from expected capacity and target false-positive rate with caller-supplied stable hashes; false positives are possible, false negatives are not. | Implemented in Go and Goose | [Bloom, Space/Time Trade-offs in Hash Coding with Allowable Errors](https://sigmod.org/publications/dblp/db/journals/cacm/Bloom70.html) |
| Roaring bitmap | Two-level 32-bit integer sets use sorted 16-bit arrays through cardinality 4096 and dense bitmap containers above it, with union, intersection, and difference. This implementation follows the original array/bitmap design and omits run containers. | Implemented in Go and Goose | [Chambi, Lemire, Kaser, and Godin, Better bitmap performance with Roaring bitmaps](https://arxiv.org/abs/1402.6407) |
| k-d tree | Static balanced point index with cyclic split axes, inclusive orthogonal range queries, and exact Euclidean nearest-neighbor search. Median selection usually gives O(n log n) construction; deterministic quickselect has an O(n²) worst case. | Implemented in Go and Goose | [Bentley, Multidimensional Binary Search Trees Used for Associative Searching (1975)](https://doi.org/10.1145/361002.361007) |
| R-tree | Dynamic rectangle index with quadratic splits, closed intersection queries, and condensing deletion. Both implementations use capacity 8, minimum non-root occupancy 4, and one through eight dimensions. | Implemented in Go and Goose | [Guttman, R-trees: A Dynamic Index Structure for Spatial Searching (SIGMOD 1984)](https://doi.org/10.1145/602259.602266) |
| HAT-trie | Combines a byte trie with cache-conscious hash buckets that burst into trie nodes at a configurable occupancy limit. Supports insert, lookup, replacement, deletion, and prefix queries; Goose reuses freed key-byte ranges. | Implemented in Go and Goose | [Askitis and Sinha, HAT-trie: A Cache-conscious Trie-based Data Structure for Strings](https://crpit.scem.westernsydney.edu.au/confpapers/CRPITV62Askitis.pdf) |
| Aho–Corasick | Fixed-set multi-pattern byte search with failure links and output links; reports overlaps, suffix matches, duplicate pattern IDs, and byte offsets in output-sensitive time. Empty patterns are rejected. | Implemented in Go and Goose | [Aho and Corasick, Efficient String Matching](https://doi.org/10.1145/360825.360855) |
| Monotone radix heap | A generic-value priority queue for nondecreasing `uint64` keys; redistributes XOR-prefix buckets when extracting a new minimum. It fits Dijkstra and other monotone-key workloads; lower-than-last pushes are rejected. | Implemented in Go and Goose | [Ahuja, Mehlhorn, Orlin, and Tarjan, Faster Algorithms for the Shortest Path Problem](https://doi.org/10.1145/77600.77615) |
| Fenwick tree | Generic point-delta updates and prefix/range aggregates over a commutative group; useful for cumulative frequencies and online sums in O(log n) per update or query. | Implemented in Go and Goose | [Fenwick, A New Data Structure for Cumulative Frequency Tables](https://doi.org/10.1002/spe.4380240306) |
| Segment tree | Generic monoid tree with point replacement, ordered range folds, and predicate-based left/right boundary searches; supports noncommutative operations in O(log n) per operation. | Implemented in Go and Goose | [AtCoder Library segment tree documentation](https://atcoder.github.io/ac-library/production/document_en/segtree.html), [reference implementation](https://github.com/atcoder/ac-library/blob/master/atcoder/segtree.hpp) |
| Lazy segment tree | Generic monoid actions support range mappings and ordered range folds in O(log n); action composition is explicit and tested with noncommutative affine updates. | Implemented in Go and Goose | [AtCoder Library lazy segment tree documentation](https://atcoder.github.io/ac-library/production/document_en/lazysegtree.html), [reference implementation](https://github.com/atcoder/ac-library/blob/master/atcoder/lazysegtree.hpp) |
| Disjoint sparse table | Immutable static arrays support O(1) ordered range folds for any associative operation, including noncommutative operations; preprocessing and storage are O(n log n). | Implemented in Go and Goose | [Disjoint sparse table design and reference](https://algorithms.alexli.ca/disjoint-sparse-table/) |
| Strongly connected components | Iterative Tarjan low-link traversal partitions directed graphs in O(V+E) time and space without recursion-depth dependence. | Implemented in Go and Goose | [Tarjan, Depth-First Search and Linear Graph Algorithms (1972)](https://epubs.siam.org/doi/abs/10.1137/0201010) |
| Bellman–Ford shortest paths | Single-source shortest paths support negative edge weights and detect negative cycles reachable from the selected source; runs in O(VE) time. | Implemented in Go and Goose | [Bellman, On a Routing Problem (1958)](https://doi.org/10.1090/S0033-569X-1958-0102435-2), [Ford, Network Flow Theory (RAND P-923, 1956)](https://www.rand.org/pubs/papers/P923.html) |
| Dinic maximum flow | Repeatedly builds residual level graphs and sends blocking flows; supports general directed capacities in O(V²E) time. | Implemented in Go and Goose | [Dinic, Algorithm for Solution of a Problem of Maximum Flow in Networks with Power Estimation (1970)](https://www.cs.bgu.ac.il/~dinitz/D70.pdf) |
| Johnson all-pairs shortest paths | Reweights a sparse directed graph with Bellman–Ford potentials, then runs Dijkstra from each vertex; detects negative cycles and uses O(VE + V(V+E)log V) time with binary heaps. | Implemented in Go and Goose | [Johnson, Efficient Algorithms for Shortest Paths in Sparse Networks (JACM 1977)](https://doi.org/10.1145/321992.321993) |
| Kruskal minimum spanning forest | Sorts weighted undirected edges and uses disjoint-set union to accept only cycle-free edges; returns one minimum tree per connected component in O(E log E) time. | Implemented in Go and Goose | [Kruskal, On the Shortest Spanning Subtree of a Graph and the Traveling Salesman Problem (1956)](https://doi.org/10.1090/S0002-9939-1956-0078686-7) |
| Hopcroft–Karp maximum bipartite matching | Finds a maximum-cardinality matching by batching vertex-disjoint shortest augmenting paths in O(E√V) time; the API keeps left and right vertex sets explicit. | Implemented in Go and Goose | [Hopcroft and Karp, An n^(5/2) Algorithm for Maximum Matchings in Bipartite Graphs (1973)](https://doi.org/10.1137/0202019) |
| Kahn topological sort | Orders a directed acyclic graph in O(V+E) time with a queue of zero-indegree vertices; reports cycles instead of returning a partial order. | Implemented in Go and Goose | [Kahn, Topological Sorting of Large Networks (1962)](https://doi.org/10.1145/368996.369025) |
| Undirected bridges and articulation points | Iterative DFS low-link values find cut edges and cut vertices in O(V+E) time; skipping the parent edge by ID preserves correctness for parallel edges. | Implemented in Go and Goose | [Tarjan, Depth-First Search and Linear Graph Algorithms (1972)](https://doi.org/10.1137/0201010) |
| Eulerian trails and circuits | Hierholzer's edge-stack traversal constructs directed or undirected trails in O(V+E) time; edge IDs preserve parallel edges and self-loops. | Implemented in Go and Goose | [Hierholzer, Ueber die Möglichkeit, einen Linienzug ohne Wiederholung und ohne Unterbrechung zu umfahren (1873)](https://doi.org/10.1007/BF01442866) |
| Lowest common ancestor | A validated rooted-tree index stores power-of-two ancestor jumps, answering LCA, kth-ancestor, and distance queries in O(log V) time after O(V log V) preprocessing. | Implemented in Go and Goose | [Harel and Tarjan, Fast Algorithms for Finding Nearest Common Ancestors (1984)](https://doi.org/10.1137/0213024) |

## Original feature inventory

The data-structure and algorithm examples in `archive/2014/` now have generic
Go and Goose counterparts in the current implementation table. The archived
`Hello` example remains history-only. The old point values are not used as a
priority signal.

## Remaining high-value candidates

Implement researched candidates in both languages when the design fits the
existing packages. Keep this queue selective and add candidates only when their
use cases, semantics, and source references are clear.

Each addition should define its key/value semantics, duplicate behavior,
mutation behavior, and complexity limits in package documentation and tests.
Go uses type parameters and comparator/hash functions; Goose uses
monomorphized type and compile-time function parameters. Neither side uses
reflection.
