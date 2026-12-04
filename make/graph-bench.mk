.PHONY: go-test-max-flow go-bench-max-flow goose-test-max-flow goose-bench-max-flow
.PHONY: go-format-max-flow-bench

go-format: go-format-max-flow-bench

go-format-max-flow-bench:
	node scripts/format-go.mjs graph/max_flow_bench_test.go

go-test-max-flow:
	node scripts/project.mjs go-test-max-flow

go-bench-max-flow:
	node scripts/project.mjs go-bench-max-flow

goose-test-max-flow:
	node scripts/project.mjs goose-run goose/graph/dinic.goose
	node scripts/project.mjs goose-run goose/graph/push_relabel.goose

goose-bench-max-flow:
	node scripts/project.mjs goose-bench-max-flow
