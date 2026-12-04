.PHONY: go-bench-hashmaps go-format-count-min go-format-count-sketch go-format-cuckoo go-format-cuckoo-filter go-format-hashmap-bench go-format-hyperloglog go-format-jump-consistent-hash go-format-kll go-format-misra-gries go-format-space-saving go-format-xor-filter goose-bench-hashmaps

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

go-format-hashmap-bench:
	node scripts/format-go.mjs hashmap/hashmap_bench_test.go

go-format-jump-consistent-hash:
	node scripts/format-go.mjs hashmap/jump_consistent_hash.go hashmap/jump_consistent_hash_test.go

go-bench-hashmaps:
	node scripts/project.mjs go-bench-hashmaps

goose-bench-hashmaps:
	node scripts/project.mjs goose-bench-hashmaps
