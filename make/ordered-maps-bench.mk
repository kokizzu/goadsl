.PHONY: go-bench-ordered-maps go-format-implicit-treap go-format-order-statistics go-format-treap go-format-zip-tree go-test-treap go-test-zip-tree goose-bench-ordered-maps goose-test-treap goose-test-zip-tree

go-format-implicit-treap:
	node scripts/format-go.mjs collections/implicit_treap.go collections/implicit_treap_test.go

go-format-order-statistics:
	node scripts/format-go.mjs trees/avl.go trees/avl_test.go

go-format-treap:
	node scripts/format-go.mjs trees/treap.go trees/treap_test.go trees/ordered_map_bench_test.go

go-format-zip-tree:
	node scripts/format-go.mjs trees/zip.go trees/zip_test.go trees/ordered_map_bench_test.go

go-test-treap:
	node scripts/project.mjs go-test-treap

go-test-zip-tree:
	node scripts/project.mjs go-test-zip-tree

go-bench-ordered-maps:
	node scripts/project.mjs go-bench-ordered-maps

goose-bench-ordered-maps:
	node scripts/project.mjs goose-bench-ordered-maps

goose-test-treap:
	node scripts/project.mjs goose-run goose/trees/treap.goose

goose-test-zip-tree:
	node scripts/project.mjs goose-run goose/trees/zip.goose
