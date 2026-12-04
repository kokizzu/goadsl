.PHONY: go-format-polynomial-convolution go-test-polynomial-convolution go-bench-polynomial-convolution goose-test-polynomial-convolution goose-bench-polynomial-convolution

go-format: go-format-polynomial-convolution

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
