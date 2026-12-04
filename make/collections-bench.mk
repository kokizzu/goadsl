.PHONY: go-format-priority-queues go-bench-priority-queues goose-bench-priority-queues

go-format-priority-queues:
	node scripts/format-go.mjs collections/d_ary_heap.go collections/d_ary_heap_test.go collections/priority_queue_bench_test.go

go-bench-priority-queues:
	node scripts/project.mjs go-bench-priority-queues

goose-bench-priority-queues:
	node scripts/project.mjs goose-bench-priority-queues
