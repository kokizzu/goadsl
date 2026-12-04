.PHONY: go-format-polynomial-convolution go-test-polynomial-convolution go-bench-polynomial-convolution goose-test-polynomial-convolution goose-bench-polynomial-convolution go-format-bitwise-convolution go-test-bitwise-convolution go-bench-bitwise-convolution goose-test-bitwise-convolution goose-bench-bitwise-convolution
.PHONY: go-format-sort go-test-in-place-merge-sort go-bench-in-place-merge-sort go-bench-in-place-merge-sort-focused go-bench-in-place-merge-sort-samples go-bench-in-place-merge-sort-large go-bench-in-place-merge-sort-pure goose-test-in-place-merge-sort goose-bench-in-place-merge-sort go-bench-sort goose-bench-sort

go-format: go-format-sort

go-format-sort:
	node scripts/format-go.mjs algorithms/sort.go algorithms/sort_test.go algorithms/in_place_merge_sort_bench_test.go

go-test-in-place-merge-sort:
	node scripts/project.mjs go-test-in-place-merge-sort

go-bench-in-place-merge-sort:
	node scripts/project.mjs go-bench-in-place-merge-sort

go-bench-in-place-merge-sort-focused:
	node scripts/project.mjs go-bench-in-place-merge-sort-focused

go-bench-in-place-merge-sort-samples:
	node scripts/project.mjs go-bench-in-place-merge-sort-samples

go-bench-in-place-merge-sort-large:
	node scripts/project.mjs go-bench-in-place-merge-sort-large

go-bench-in-place-merge-sort-pure:
	node scripts/project.mjs go-bench-in-place-merge-sort-pure

goose-test-in-place-merge-sort:
	node scripts/project.mjs goose-test-in-place-merge-sort

goose-bench-in-place-merge-sort:
	node scripts/project.mjs goose-bench-in-place-merge-sort

go-bench-sort:
	node scripts/project.mjs go-bench-sort

goose-bench-sort:
	node scripts/project.mjs goose-bench-sort

go-format: go-format-polynomial-convolution go-format-bitwise-convolution

go-format-polynomial-convolution:
	node scripts/format-go.mjs algorithms/ntt_convolution_bench_test.go

go-test-polynomial-convolution:
	node scripts/project.mjs go-test-polynomial-convolution

go-bench-polynomial-convolution:
	node scripts/project.mjs go-bench-polynomial-convolution

goose-test-polynomial-convolution:
	node scripts/project.mjs goose-run goose/algorithms/ntt.goose

goose-bench-polynomial-convolution:
	node scripts/project.mjs goose-bench-polynomial-convolution

go-test-bitwise-convolution:
	node scripts/project.mjs go-test-bitwise-convolution

go-bench-bitwise-convolution:
	node scripts/project.mjs go-bench-bitwise-convolution

goose-test-bitwise-convolution:
	node scripts/project.mjs goose-test-bitwise-convolution

goose-bench-bitwise-convolution:
	node scripts/project.mjs goose-bench-bitwise-convolution

.PHONY: go-bench-search go-bench-selection go-format-berlekamp-massey go-format-formal-power-series go-format-linear-recurrence go-format-ntt go-format-polynomial-division go-format-polynomial-multipoint go-format-primality go-format-radix-sort go-format-search go-format-selection go-format-subset-convolution go-test-selection goose-bench-search goose-bench-selection goose-test-selection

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

go-format-radix-sort:
	node scripts/format-go.mjs algorithms/sort.go algorithms/sort_test.go algorithms/tim_sort.go algorithms/sort_bench_test.go

go-format-search:
	node scripts/format-go.mjs algorithms/search.go algorithms/search_bench_test.go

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

go-format-primality:
	node scripts/format-go.mjs algorithms/primality.go algorithms/primality_test.go

go-bench-search:
	node scripts/project.mjs go-bench-search

goose-bench-search:
	node scripts/project.mjs goose-bench-search
