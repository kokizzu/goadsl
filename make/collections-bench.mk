.PHONY: go-format-priority-queues go-bench-priority-queues goose-bench-priority-queues

go-format-priority-queues:
	node scripts/format-go.mjs collections/d_ary_heap.go collections/d_ary_heap_test.go collections/priority_queue_bench_test.go

go-bench-priority-queues:
	node scripts/project.mjs go-bench-priority-queues

goose-bench-priority-queues:
	node scripts/project.mjs goose-bench-priority-queues

.PHONY: go-bench-ordered-sets go-bench-static-rmq go-bench-wavelet-matrix go-format-binary-xor-trie go-format-fibonacci-heap go-format-fischer-heun-rmq go-format-min-max-heap go-format-ordered-sets go-format-pairing-heap go-format-rank-select go-format-segment-tree-beats go-format-static-rmq go-format-van-emde-boas go-format-wavelet-matrix go-format-x-fast-trie go-format-y-fast-trie go-test-static-rmq go-test-wavelet-matrix goose-bench-ordered-sets goose-bench-static-rmq goose-bench-wavelet-matrix goose-test-static-rmq goose-test-van-emde-boas goose-test-wavelet-matrix goose-test-x-fast-trie goose-test-y-fast-trie

.PHONY: go-format-elias-fano go-test-elias-fano goose-test-elias-fano

go-format-elias-fano:
	node scripts/format-go.mjs collections/elias_fano.go collections/elias_fano_test.go

go-test-elias-fano:
	node scripts/project.mjs go-test-elias-fano

goose-test-elias-fano:
	node scripts/project.mjs goose-run goose/collections/elias_fano.goose

go-format-segment-tree-beats:
	node scripts/format-go.mjs collections/segment_tree_beats.go collections/segment_tree_beats_test.go

go-format-binary-xor-trie:
	node scripts/format-go.mjs collections/binary_xor_trie.go collections/binary_xor_trie_test.go

go-format-min-max-heap:
	node scripts/format-go.mjs collections/min_max_heap.go collections/min_max_heap_test.go

go-format-rank-select:
	node scripts/format-go.mjs bitmap/rank_select.go bitmap/rank_select_test.go

go-format-pairing-heap:
	node scripts/format-go.mjs collections/pairing_heap.go collections/pairing_heap_test.go

go-format-fischer-heun-rmq:
	node scripts/format-go.mjs collections/fischer_heun_rmq.go collections/fischer_heun_rmq_test.go

go-format-fibonacci-heap:
	node scripts/format-go.mjs collections/fibonacci_heap.go collections/fibonacci_heap_test.go

go-format-van-emde-boas:
	node scripts/format-go.mjs collections/van_emde_boas.go collections/van_emde_boas_test.go

go-format-x-fast-trie:
	node scripts/format-go.mjs collections/x_fast_trie.go collections/x_fast_trie_test.go

go-bench-ordered-sets:
	node scripts/project.mjs go-bench-ordered-sets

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

goose-test-van-emde-boas:
	node scripts/project.mjs goose-run goose/collections/van_emde_boas.goose

goose-test-x-fast-trie:
	node scripts/project.mjs goose-run goose/collections/x_fast_trie.goose

goose-test-y-fast-trie:
	node scripts/project.mjs goose-run goose/collections/y_fast_trie.goose

go-format-y-fast-trie:
	node scripts/format-go.mjs collections/y_fast_trie.go collections/y_fast_trie_test.go

go-format-ordered-sets:
	node scripts/format-go.mjs collections/y_fast_trie.go collections/y_fast_trie_test.go collections/ordered_set_bench_test.go
