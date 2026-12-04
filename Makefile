.DEFAULT_GOAL := verify

include make/repo.mk
include make/project.mk
include make/graph-bench.mk
include make/collections-bench.mk
include make/stringindex-bench.mk
include make/algorithms-bench.mk

.PHONY: verify
verify: go-test go-vet goose-test
