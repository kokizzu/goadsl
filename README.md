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
| Sorting | insertion, cocktail, comb, Shell, heap, introspective three-way quicksort, pattern-defeating quicksort, stable TimSort run merge (without galloping), stable merge sort, stable in-place merge sort | insertion, cocktail, comb, Shell, heap, introspective three-way quicksort, pattern-defeating quicksort, stable TimSort run merge (without galloping), stable merge sort, stable in-place merge sort |
| Searching | binary search, lower bound, jump search, signed 64-bit interpolation search | binary search, lower bound, jump search, signed 64-bit interpolation search |
| Collections | ring-buffer deque, queue, binary heap, segmented vector, unrolled list, singly/doubly linked lists, singly/doubly circular lists | deque, queue, binary heap, segmented vector, unrolled list, singly/doubly linked lists, singly/doubly circular lists |
| Ordered maps | generic B-tree and AVL tree, unbalanced BST, self-adjusting splay tree, and seeded skip list | generic B-tree and AVL tree, index-backed BST, self-adjusting splay tree, and seeded skip list |
| Hash maps | Robin Hood open addressing with supplied hash/equality functions and backward-shift deletion | generic Robin Hood open addressing with supplied hash/equality functions and backward-shift deletion |
| String indexes | byte trie and compressed radix tree with prefix enumeration | generic byte trie and compressed radix tree with prefix counts |
| Graphs | heap-based Dijkstra with path reconstruction; disjoint-set union (union-find) | heap-based Dijkstra over compressed sparse rows; disjoint-set union (union-find) |
| Optimization | 0/1 and unbounded knapsack with item reconstruction | 0/1 and unbounded knapsack with item reconstruction |

This table is updated as implementations and matching tests are completed.
The older bounty list is treated as a feature inventory; its point values are
obsolete.

Go collection operations report empty or out-of-range results with booleans.
Goose collection `pop`, `remove`, and indexed `at` operations assert their
non-empty or in-range preconditions; insertion and update operations return a
boolean when their index can be rejected without mutating the collection.
Go Dijkstra and knapsack functions return errors for invalid input; Goose
Dijkstra returns `false` and Goose knapsack returns `-1` for invalid input or
an unrepresentable value.

## Checks

The Makefile is the command entry point:

```sh
make verify
```

It runs Go tests, `go vet`, and the Goose programs as executable checks. Set
`GOOSE_BIN` to the Goose language compiler if it is not at the local default
path.

## Algorithm selection

Candidate algorithms and data structures are documented with primary-source
references in [`docs/algorithm-research.md`](docs/algorithm-research.md). The
goal is to provide useful, tested implementations rather than claim one
structure is universally fastest; workload and key distribution matter.
