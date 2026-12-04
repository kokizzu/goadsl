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
