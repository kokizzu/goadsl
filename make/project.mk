.PHONY: go-format go-test go-version go-vet goose-test legacy-apply legacy-plan

go-format: go-format-yen-k-shortest

go-format: go-format-suurballe

go-format: go-format-wavelet-matrix

go-format: go-format-static-rmq

legacy-plan:
	node scripts/archive-legacy.mjs plan

legacy-apply:
	node scripts/archive-legacy.mjs apply

go-format: go-format-heavy-light go-format-centroid-nearest go-format-stoer-wagner go-format-edmonds-matching go-format-implicit-treap go-format-cuckoo go-format-cuckoo-filter go-format-xor-filter go-format-hyperloglog go-format-count-min go-format-count-sketch go-format-misra-gries go-format-kll go-format-space-saving go-format-binary-xor-trie go-format-min-max-heap go-format-radix-sort go-format-selection go-format-search go-format-hashmap-bench go-format-rank-select go-format-pairing-heap go-format-fibonacci-heap go-format-jump-consistent-hash go-format-fm-index go-format-ntt go-format-formal-power-series go-format-linear-recurrence go-format-berlekamp-massey go-format-bitwise-convolution go-format-subset-convolution go-format-polynomial-division go-format-polynomial-multipoint go-format-polynomial-interpolation go-format-arborescence go-format-primality go-format-euler-tour-tree go-format-smawk go-format-fischer-heun-rmq go-format-biconnected go-format-dag-shortest-paths go-format-boyer-moore go-format-kmp go-format-manacher go-format-eertree go-format-suffix-tree go-format-convex-hull go-format-closest-pair go-format-van-emde-boas go-format-x-fast-trie go-format-y-fast-trie go-format-ordered-sets go-format-boruvka go-format-priority-queues go-format-treap go-format-zip-tree go-format-suffix-array go-format-contraction-hierarchy go-format-bidirectional-dijkstra go-format-landmark-astar
	node scripts/format-go.mjs bitmap collections/disjoint_sparse_table.go collections/fenwick.go collections/lazy_segment_tree.go collections/persistent_segment_tree.go collections/radix_heap.go collections/segment_tree.go collections/wavelet_matrix.go graph/bellman_ford.go graph/dinic.go graph/eulerian_trail.go graph/hopcroft_karp.go graph/johnson.go graph/kruskal.go graph/lca.go graph/link_cut_tree.go graph/min_cost_max_flow.go graph/offline_dynamic_connectivity.go graph/push_relabel.go graph/rollback_disjoint_set.go graph/strongly_connected_components.go graph/topological_sort.go graph/two_sat.go graph/undirected_low_link.go graph/weighted_edge.go hashmap optimization/li_chao_tree.go spatial stringindex/aho_corasick.go stringindex/suffix_array.go stringindex/suffix_automaton.go

go-test:
	node scripts/project.mjs go-test

go-version:
	node scripts/project.mjs go-version

go-vet:
	node scripts/project.mjs go-vet

goose-test:
	node scripts/project.mjs goose-test
