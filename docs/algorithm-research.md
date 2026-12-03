# Algorithm research and implementation queue

The former bounty list is a requirements inventory, not a ranking. Point
values have been dropped. The following candidates are grounded in primary
implementation notes or research papers and are prioritized by broad utility
and fit with the original repository.

## High-value additions

| Candidate | Why it belongs | Source |
|---|---|---|
| Pattern-defeating quicksort (PDQsort) | Strong general-purpose comparison sort; Go's ordered slice sort documents its PDQsort basis. The current generic `QuickSort` is an introspective three-way sort and is not mislabeled as PDQsort. | [Go slices sort source](https://go.dev/src/slices/zsortordered.go) |
| TimSort | Stable, adaptive sort that exploits existing runs; a useful complement to in-place and general-purpose sorts. | [CPython's implementation notes](https://github.com/python/cpython/blob/main/Objects/listsort.txt) |
| Swiss-style open-addressed hash map | Control-byte fingerprints and group scans reduce full-key comparisons; the API needs an explicit hash function for generic keys. | [Abseil Swiss Tables design](https://abseil.io/about/design/swisstables) |
| B-tree / B+ tree | Ordered map and set with shallow height and cache-friendly nodes; useful for in-memory indexes and range scans. | [Google's generic Go B-tree](https://github.com/google/btree) |
| Adaptive radix tree (ART) | Adaptive node widths improve cache behavior while retaining ordered traversal and prefix/range queries. | [Leis, Kemper, and Neumann, ART](https://db.in.tum.de/~leis/papers/ART.pdf) |
| Roaring bitmap | Hybrid array/bitmap/run containers make integer-set operations useful across sparse and dense regions. | [Roaring bitmap paper](https://arxiv.org/abs/1402.6407) |
| R-tree | Dynamic multidimensional index for non-point objects such as rectangles and geographic bounds. | [Guttman, R-trees (SIGMOD 1984)](https://doi.org/10.1145/602259.602266) |

## Original feature inventory

The following work still needs matching Go and Goose implementations and
cross-language correctness checks:

- Lists and sequences: singly/doubly linked lists, circular lists, unrolled
  lists, VList, queue, deque, and heap.
- Ordered structures: generic BST, array and linked binary trees, AVL tree,
  red-black tree, splay tree, skip list, B-tree, and BST-backed heap.
- Hashing: documented hash functions, separate chaining, open addressing with
  collision strategies, array-backed hashing, and hash-array tree.
- String indexes: ordinary trie, compressed radix trie, burst trie, HAT-trie,
  and ART.
- Algorithms: the existing comparison sorts, stable and in-place merge sort,
  binary/jump/interpolation search, graph shortest paths, and both knapsack
  variants.
- Spatial indexes: k-d tree and R-tree.
- Additional candidates: Bloom filter, union-find, and Roaring bitmap.

Each structure will define its key/value semantics, duplicate behavior,
mutation behavior, and complexity limits in its package docs and tests. Go
uses type parameters and comparator/hash functions; Goose uses monomorphized
type and compile-time function parameters. Neither side uses reflection.
