.PHONY: legacy-plan legacy-apply go-format go-format-heavy-light go-format-centroid-nearest go-format-stoer-wagner go-format-edmonds-matching go-format-implicit-treap go-format-gomory-hu go-format-segment-tree-beats go-format-order-statistics go-format-treap go-format-zip-tree go-format-selection go-test-selection go-bench-selection goose-test-selection goose-bench-selection go-test-treap go-test-zip-tree go-bench-ordered-maps goose-bench-ordered-maps go-format-dominator-tree go-format-floyd-warshall go-format-hungarian go-format-astar go-format-cuckoo go-format-cuckoo-filter go-format-xor-filter go-format-hyperloglog go-format-count-min go-format-count-sketch go-format-misra-gries go-format-kll go-format-space-saving go-format-binary-xor-trie go-format-min-max-heap go-format-radix-sort go-format-search go-format-hashmap-bench go-format-rank-select go-format-pairing-heap go-format-fibonacci-heap go-format-van-emde-boas go-format-x-fast-trie go-format-jump-consistent-hash go-format-fm-index go-format-ntt go-format-formal-power-series go-format-linear-recurrence go-format-berlekamp-massey go-format-bitwise-convolution go-format-subset-convolution go-format-polynomial-division go-format-polynomial-multipoint go-format-arborescence go-format-primality go-format-euler-tour-tree go-format-smawk go-format-fischer-heun-rmq go-format-biconnected go-format-dag-shortest-paths go-format-boyer-moore go-format-kmp go-format-manacher go-format-eertree go-format-suffix-tree go-format-convex-hull go-format-closest-pair go-bench-sort goose-bench-sort go-bench-search goose-bench-search go-bench-hashmaps go-version go-test go-vet goose-test goose-test-van-emde-boas goose-test-x-fast-trie goose-test-treap goose-test-zip-tree go-format-y-fast-trie goose-test-y-fast-trie go-bench-ordered-sets go-format-ordered-sets

.PHONY: goose-bench-sort goose-bench-search goose-bench-hashmaps
.PHONY: go-format-boruvka
.PHONY: go-bench-mst goose-bench-mst
.PHONY: go-format-suffix-array go-test-suffix-array go-bench-suffix-array goose-test-suffix-array goose-bench-suffix-array
.PHONY: go-format-contraction-hierarchy go-test-contraction-hierarchy go-bench-contraction-hierarchy goose-test-contraction-hierarchy goose-bench-contraction-hierarchy
.PHONY: go-format-bidirectional-dijkstra go-test-bidirectional-dijkstra go-bench-bidirectional-dijkstra goose-test-bidirectional-dijkstra goose-bench-bidirectional-dijkstra
.PHONY: go-format-landmark-astar go-test-landmark-astar go-bench-landmark-astar goose-test-landmark-astar goose-bench-landmark-astar
.PHONY: go-format-yen-k-shortest go-test-yen-k-shortest go-bench-yen-k-shortest goose-test-yen-k-shortest goose-bench-yen-k-shortest
.PHONY: go-format-suurballe go-test-suurballe go-bench-suurballe goose-test-suurballe goose-bench-suurballe

go-format: go-format-yen-k-shortest
go-format: go-format-suurballe
go-format: go-format-wavelet-matrix
go-format: go-format-static-rmq

go-format-yen-k-shortest:
	node scripts/format-go.mjs graph/yen_k_shortest.go graph/yen_k_shortest_test.go graph/yen_k_shortest_bench_test.go

go-test-yen-k-shortest:
	node scripts/project.mjs go-test-yen-k-shortest

go-bench-yen-k-shortest:
	node scripts/project.mjs go-bench-yen-k-shortest

goose-test-yen-k-shortest:
	node scripts/project.mjs goose-run goose/graph/yen_k_shortest.goose

goose-bench-yen-k-shortest:
	node scripts/project.mjs goose-bench-yen-k-shortest

go-format-suurballe:
	node scripts/format-go.mjs graph/suurballe.go graph/suurballe_test.go graph/suurballe_bench_test.go

go-test-suurballe:
	node scripts/project.mjs go-test-suurballe

go-bench-suurballe:
	node scripts/project.mjs go-bench-suurballe

goose-test-suurballe:
	node scripts/project.mjs goose-run goose/graph/suurballe.goose

goose-bench-suurballe:
	node scripts/project.mjs goose-bench-suurballe

go-format-landmark-astar:
	node scripts/format-go.mjs graph/landmark_astar.go graph/landmark_astar_test.go graph/contraction_hierarchy_bench_test.go

go-test-landmark-astar:
	node scripts/project.mjs go-test-landmark-astar

go-bench-landmark-astar:
	node scripts/project.mjs go-bench-landmark-astar

goose-test-landmark-astar:
	node scripts/project.mjs goose-run goose/graph/landmark_astar.goose

goose-bench-landmark-astar:
	node scripts/project.mjs goose-bench-landmark-astar

go-format-bidirectional-dijkstra:
	node scripts/format-go.mjs graph/bidirectional_dijkstra.go graph/bidirectional_dijkstra_test.go graph/contraction_hierarchy_bench_test.go

go-test-bidirectional-dijkstra:
	node scripts/project.mjs go-test-bidirectional-dijkstra

go-bench-bidirectional-dijkstra:
	node scripts/project.mjs go-bench-bidirectional-dijkstra

goose-test-bidirectional-dijkstra:
	node scripts/project.mjs goose-run goose/graph/bidirectional_dijkstra.goose

goose-bench-bidirectional-dijkstra:
	node scripts/project.mjs goose-bench-bidirectional-dijkstra

go-format-contraction-hierarchy:
	node scripts/format-go.mjs graph/contraction_hierarchy.go graph/contraction_hierarchy_test.go graph/contraction_hierarchy_bench_test.go

go-test-contraction-hierarchy:
	node scripts/project.mjs go-test-contraction-hierarchy

go-bench-contraction-hierarchy:
	node scripts/project.mjs go-bench-contraction-hierarchy

goose-test-contraction-hierarchy:
	node scripts/project.mjs goose-run goose/graph/contraction_hierarchy.goose

goose-bench-contraction-hierarchy:
	node scripts/project.mjs goose-bench-contraction-hierarchy

go-format-suffix-array:
	node scripts/format-go.mjs stringindex/suffix_array.go stringindex/suffix_array_test.go stringindex/suffix_array_bench_test.go

go-test-suffix-array:
	node scripts/project.mjs go-test-suffix-array

go-bench-suffix-array:
	node scripts/project.mjs go-bench-suffix-array

goose-test-suffix-array:
	node scripts/project.mjs goose-run goose/stringindex/suffix_array.goose

goose-bench-suffix-array:
	node scripts/project.mjs goose-bench-suffix-array

legacy-plan:
	node scripts/archive-legacy.mjs plan

legacy-apply:
	node scripts/archive-legacy.mjs apply

go-format: go-format-heavy-light go-format-centroid-nearest go-format-stoer-wagner go-format-edmonds-matching go-format-implicit-treap go-format-cuckoo go-format-cuckoo-filter go-format-xor-filter go-format-hyperloglog go-format-count-min go-format-count-sketch go-format-misra-gries go-format-kll go-format-space-saving go-format-binary-xor-trie go-format-min-max-heap go-format-radix-sort go-format-selection go-format-search go-format-hashmap-bench go-format-rank-select go-format-pairing-heap go-format-fibonacci-heap go-format-jump-consistent-hash go-format-fm-index go-format-ntt go-format-formal-power-series go-format-linear-recurrence go-format-berlekamp-massey go-format-bitwise-convolution go-format-subset-convolution go-format-polynomial-division go-format-polynomial-multipoint go-format-polynomial-interpolation go-format-arborescence go-format-primality go-format-euler-tour-tree go-format-smawk go-format-fischer-heun-rmq go-format-biconnected go-format-dag-shortest-paths go-format-boyer-moore go-format-kmp go-format-manacher go-format-eertree go-format-suffix-tree go-format-convex-hull go-format-closest-pair go-format-van-emde-boas go-format-x-fast-trie go-format-y-fast-trie go-format-ordered-sets go-format-boruvka go-format-priority-queues go-format-treap go-format-zip-tree go-format-suffix-array go-format-contraction-hierarchy go-format-bidirectional-dijkstra go-format-landmark-astar
	node scripts/format-go.mjs bitmap collections/disjoint_sparse_table.go collections/fenwick.go collections/lazy_segment_tree.go collections/persistent_segment_tree.go collections/radix_heap.go collections/segment_tree.go collections/wavelet_matrix.go graph/bellman_ford.go graph/dinic.go graph/eulerian_trail.go graph/hopcroft_karp.go graph/johnson.go graph/kruskal.go graph/lca.go graph/link_cut_tree.go graph/min_cost_max_flow.go graph/offline_dynamic_connectivity.go graph/push_relabel.go graph/rollback_disjoint_set.go graph/strongly_connected_components.go graph/topological_sort.go graph/two_sat.go graph/undirected_low_link.go graph/weighted_edge.go hashmap optimization/li_chao_tree.go spatial stringindex/aho_corasick.go stringindex/suffix_array.go stringindex/suffix_automaton.go

go-format-boruvka:
	node scripts/format-go.mjs graph/kruskal.go graph/boruvka.go graph/boruvka_test.go graph/prim.go graph/prim_test.go graph/mst_bench_test.go

go-format-heavy-light:
	node scripts/format-go.mjs graph/heavy_light.go graph/heavy_light_test.go

go-bench-mst:
	node scripts/project.mjs go-bench-mst

goose-bench-mst:
	node scripts/project.mjs goose-bench-mst

go-format-centroid-nearest:
	node scripts/format-go.mjs graph/centroid_nearest.go graph/centroid_nearest_test.go

go-format-stoer-wagner:
	node scripts/format-go.mjs graph/stoer_wagner.go graph/stoer_wagner_test.go

go-format-edmonds-matching:
	node scripts/format-go.mjs graph/edmonds_matching.go graph/edmonds_matching_test.go

go-format-implicit-treap:
	node scripts/format-go.mjs collections/implicit_treap.go collections/implicit_treap_test.go

go-format-gomory-hu:
	node scripts/format-go.mjs graph/dinic.go graph/gomory_hu.go graph/gomory_hu_test.go

go-format-segment-tree-beats:
	node scripts/format-go.mjs collections/segment_tree_beats.go collections/segment_tree_beats_test.go

go-format-order-statistics:
	node scripts/format-go.mjs trees/avl.go trees/avl_test.go

go-format-treap:
	node scripts/format-go.mjs trees/treap.go trees/treap_test.go trees/ordered_map_bench_test.go

go-format-zip-tree:
	node scripts/format-go.mjs trees/zip.go trees/zip_test.go trees/ordered_map_bench_test.go

go-format-selection:
	node scripts/format-go.mjs algorithms/sort.go algorithms/selection_test.go algorithms/selection_bench_test.go

go-test-selection:
	node scripts/project.mjs go-test-selection

go-bench-selection:
	node scripts/project.mjs go-bench-selection

goose-test-selection:
	node scripts/project.mjs goose-run goose/algorithms/selection.goose

goose-bench-selection:
	node scripts/project.mjs goose-bench-selection

go-test-treap:
	node scripts/project.mjs go-test-treap

go-test-zip-tree:
	node scripts/project.mjs go-test-zip-tree

go-bench-ordered-maps:
	node scripts/project.mjs go-bench-ordered-maps

goose-bench-ordered-maps:
	node scripts/project.mjs goose-bench-ordered-maps

go-format-dominator-tree:
	node scripts/format-go.mjs graph/dominator.go graph/dominator_test.go

go-format-floyd-warshall:
	node scripts/format-go.mjs graph/floyd_warshall.go graph/floyd_warshall_test.go

go-format-hungarian:
	node scripts/format-go.mjs graph/hungarian.go graph/hungarian_test.go

go-format-astar:
	node scripts/format-go.mjs graph/astar.go graph/astar_test.go

go-format-cuckoo:
	node scripts/format-go.mjs hashmap/cuckoo.go hashmap/cuckoo_test.go

go-format-cuckoo-filter:
	node scripts/format-go.mjs bitmap/cuckoo_filter.go bitmap/cuckoo_filter_test.go

go-format-xor-filter:
	node scripts/format-go.mjs bitmap/xor_filter.go bitmap/xor_filter_test.go

go-format-hyperloglog:
	node scripts/format-go.mjs sketch/hyperloglog.go sketch/hyperloglog_test.go

go-format-count-min:
	node scripts/format-go.mjs sketch/count_min.go sketch/count_min_test.go

go-format-count-sketch:
	node scripts/format-go.mjs sketch/count_sketch.go sketch/count_sketch_test.go

go-format-misra-gries:
	node scripts/format-go.mjs sketch/misra_gries.go sketch/misra_gries_test.go

go-format-kll:
	node scripts/format-go.mjs sketch/kll.go sketch/kll_test.go

go-format-space-saving:
	node scripts/format-go.mjs sketch/space_saving.go sketch/space_saving_test.go

go-format-binary-xor-trie:
	node scripts/format-go.mjs collections/binary_xor_trie.go collections/binary_xor_trie_test.go

go-format-min-max-heap:
	node scripts/format-go.mjs collections/min_max_heap.go collections/min_max_heap_test.go

go-format-radix-sort:
	node scripts/format-go.mjs algorithms/sort.go algorithms/sort_test.go algorithms/tim_sort.go algorithms/sort_bench_test.go

go-format-search:
	node scripts/format-go.mjs algorithms/search.go algorithms/search_bench_test.go

go-format-hashmap-bench:
	node scripts/format-go.mjs hashmap/hashmap_bench_test.go

go-format-rank-select:
	node scripts/format-go.mjs bitmap/rank_select.go bitmap/rank_select_test.go

go-format-pairing-heap:
	node scripts/format-go.mjs collections/pairing_heap.go collections/pairing_heap_test.go

go-format-jump-consistent-hash:
	node scripts/format-go.mjs hashmap/jump_consistent_hash.go hashmap/jump_consistent_hash_test.go

go-format-fm-index:
	node scripts/format-go.mjs stringindex/fm_index.go stringindex/fm_index_test.go

go-format-ntt:
	node scripts/format-go.mjs algorithms/ntt.go algorithms/ntt_test.go

go-format-formal-power-series:
	node scripts/format-go.mjs algorithms/formal_power_series.go algorithms/formal_power_series_test.go

go-format-linear-recurrence:
	node scripts/format-go.mjs algorithms/linear_recurrence.go algorithms/linear_recurrence_test.go

go-format-berlekamp-massey:
	node scripts/format-go.mjs algorithms/berlekamp_massey.go algorithms/berlekamp_massey_test.go

go-format-bitwise-convolution:
	node scripts/format-go.mjs algorithms/bitwise_convolution.go algorithms/bitwise_convolution_test.go algorithms/bitwise_convolution_bench_test.go

go-format-subset-convolution:
	node scripts/format-go.mjs algorithms/subset_convolution.go algorithms/subset_convolution_test.go

go-format-polynomial-division:
	node scripts/format-go.mjs algorithms/polynomial_division.go algorithms/polynomial_division_test.go

go-format-polynomial-multipoint:
	node scripts/format-go.mjs algorithms/polynomial_multipoint.go algorithms/polynomial_multipoint_test.go

go-format-polynomial-interpolation:
	node scripts/format-go.mjs algorithms/polynomial_interpolation.go algorithms/polynomial_interpolation_test.go

go-format-arborescence:
	node scripts/format-go.mjs graph/arborescence.go graph/arborescence_test.go

go-format-primality:
	node scripts/format-go.mjs algorithms/primality.go algorithms/primality_test.go

go-format-euler-tour-tree:
	node scripts/format-go.mjs graph/euler_tour_tree.go graph/euler_tour_tree_test.go

go-format-smawk:
	node scripts/format-go.mjs optimization/smawk.go optimization/smawk_test.go

go-format-fischer-heun-rmq:
	node scripts/format-go.mjs collections/fischer_heun_rmq.go collections/fischer_heun_rmq_test.go

go-format-biconnected:
	node scripts/format-go.mjs graph/biconnected.go graph/biconnected_test.go

go-format-dag-shortest-paths:
	node scripts/format-go.mjs graph/dag_shortest_paths.go graph/dag_shortest_paths_test.go

go-format-boyer-moore:
	node scripts/format-go.mjs stringindex/boyer_moore.go stringindex/boyer_moore_test.go

go-format-kmp:
	node scripts/format-go.mjs stringindex/kmp.go stringindex/kmp_test.go

go-format-manacher:
	node scripts/format-go.mjs stringindex/manacher.go stringindex/manacher_test.go

go-format-eertree:
	node scripts/format-go.mjs stringindex/eertree.go stringindex/eertree_test.go

go-format-suffix-tree:
	node scripts/format-go.mjs stringindex/suffix_tree.go stringindex/suffix_tree_test.go

go-format-convex-hull:
	node scripts/format-go.mjs spatial/convex_hull.go spatial/convex_hull_test.go

go-format-closest-pair:
	node scripts/format-go.mjs spatial/closest_pair.go spatial/closest_pair_test.go

go-format-fibonacci-heap:
	node scripts/format-go.mjs collections/fibonacci_heap.go collections/fibonacci_heap_test.go

go-format-van-emde-boas:
	node scripts/format-go.mjs collections/van_emde_boas.go collections/van_emde_boas_test.go

go-format-x-fast-trie:
	node scripts/format-go.mjs collections/x_fast_trie.go collections/x_fast_trie_test.go

go-test:
	node scripts/project.mjs go-test

go-bench-sort:
	node scripts/project.mjs go-bench-sort

goose-bench-sort:
	node scripts/project.mjs goose-bench-sort

go-bench-search:
	node scripts/project.mjs go-bench-search

goose-bench-search:
	node scripts/project.mjs goose-bench-search

go-bench-hashmaps:
	node scripts/project.mjs go-bench-hashmaps

goose-bench-hashmaps:
	node scripts/project.mjs goose-bench-hashmaps

go-bench-ordered-sets:
	node scripts/project.mjs go-bench-ordered-sets

.PHONY: goose-bench-ordered-sets
.PHONY: go-format-wavelet-matrix go-test-wavelet-matrix go-bench-wavelet-matrix goose-test-wavelet-matrix goose-bench-wavelet-matrix
.PHONY: go-format-static-rmq go-test-static-rmq go-bench-static-rmq goose-test-static-rmq goose-bench-static-rmq
goose-bench-ordered-sets:
	node scripts/project.mjs goose-bench-ordered-sets

go-format-wavelet-matrix:
	node scripts/format-go.mjs collections/wavelet_matrix_bench_test.go

go-test-wavelet-matrix:
	node scripts/project.mjs go-test-wavelet-matrix

go-bench-wavelet-matrix:
	node scripts/project.mjs go-bench-wavelet-matrix

goose-test-wavelet-matrix:
	node scripts/project.mjs goose-run goose/collections/wavelet_matrix.goose

goose-bench-wavelet-matrix:
	node scripts/project.mjs goose-bench-wavelet-matrix

go-format-static-rmq:
	node scripts/format-go.mjs collections/static_rmq_bench_test.go

go-test-static-rmq:
	node scripts/project.mjs go-test-static-rmq

go-bench-static-rmq:
	node scripts/project.mjs go-bench-static-rmq

goose-test-static-rmq:
	node scripts/project.mjs goose-run goose/collections/fischer_heun_rmq.goose
	node scripts/project.mjs goose-run goose/collections/disjoint_sparse_table.goose
	node scripts/project.mjs goose-run goose/collections/segment_tree.goose

goose-bench-static-rmq:
	node scripts/project.mjs goose-bench-static-rmq

go-version:
	node scripts/project.mjs go-version

go-vet:
	node scripts/project.mjs go-vet

goose-test:
	node scripts/project.mjs goose-test

goose-test-van-emde-boas:
	node scripts/project.mjs goose-run goose/collections/van_emde_boas.goose

goose-test-x-fast-trie:
	node scripts/project.mjs goose-run goose/collections/x_fast_trie.goose

goose-test-y-fast-trie:
	node scripts/project.mjs goose-run goose/collections/y_fast_trie.goose

goose-test-treap:
	node scripts/project.mjs goose-run goose/trees/treap.goose

goose-test-zip-tree:
	node scripts/project.mjs goose-run goose/trees/zip.goose

go-format-y-fast-trie:
	node scripts/format-go.mjs collections/y_fast_trie.go collections/y_fast_trie_test.go

go-format-ordered-sets:
	node scripts/format-go.mjs collections/y_fast_trie.go collections/y_fast_trie_test.go collections/ordered_set_bench_test.go
