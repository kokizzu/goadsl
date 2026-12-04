.PHONY: go-format-pattern-search go-test-pattern-search go-bench-pattern-search goose-test-pattern-search goose-bench-pattern-search
.PHONY: go-format-multi-pattern-search go-test-multi-pattern-search go-bench-multi-pattern-search goose-test-multi-pattern-search goose-bench-multi-pattern-search

go-format: go-format-pattern-search

go-format-pattern-search:
	node scripts/format-go.mjs stringindex/pattern_search_bench_test.go

go-test-pattern-search:
	node scripts/project.mjs go-test-pattern-search

go-bench-pattern-search:
	node scripts/project.mjs go-bench-pattern-search

goose-test-pattern-search:
	node scripts/project.mjs goose-run goose/stringindex/kmp.goose
	node scripts/project.mjs goose-run goose/stringindex/boyer_moore.goose

goose-bench-pattern-search:
	node scripts/project.mjs goose-bench-pattern-search

go-format: go-format-multi-pattern-search

go-format-multi-pattern-search:
	node scripts/format-go.mjs stringindex/multi_pattern_search_bench_test.go

go-test-multi-pattern-search:
	node scripts/project.mjs go-test-multi-pattern-search

go-bench-multi-pattern-search:
	node scripts/project.mjs go-bench-multi-pattern-search

goose-test-multi-pattern-search:
	node scripts/project.mjs goose-run goose/stringindex/aho_corasick.goose

goose-bench-multi-pattern-search:
	node scripts/project.mjs goose-bench-multi-pattern-search

.PHONY: go-bench-suffix-array go-format-boyer-moore go-format-eertree go-format-fm-index go-format-kmp go-format-manacher go-format-suffix-array go-format-suffix-tree go-test-suffix-array goose-bench-suffix-array goose-test-suffix-array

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

go-format-fm-index:
	node scripts/format-go.mjs stringindex/fm_index.go stringindex/fm_index_test.go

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
