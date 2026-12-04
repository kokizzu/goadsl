.PHONY: go-test-max-flow go-bench-max-flow goose-test-max-flow goose-bench-max-flow
.PHONY: go-format-max-flow-bench go-test-scc go-bench-scc goose-test-scc goose-bench-scc go-format-scc

go-format: go-format-max-flow-bench
go-format: go-format-scc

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

go-format-scc:
	node scripts/format-go.mjs graph/kosaraju.go graph/kosaraju_test.go graph/gabow.go graph/gabow_test.go graph/scc_bench_test.go

go-test-scc:
	node scripts/project.mjs go-test-scc

go-bench-scc:
	node scripts/project.mjs go-bench-scc

goose-test-scc:
	node scripts/project.mjs goose-run goose/graph/kosaraju_scc.goose
	node scripts/project.mjs goose-run goose/graph/gabow_scc.goose

goose-bench-scc:
	node scripts/project.mjs goose-bench-scc
