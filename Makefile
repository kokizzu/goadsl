.DEFAULT_GOAL := verify

include make/repo.mk
include make/project.mk
include make/graph-bench.mk
include make/collections-bench.mk
include make/stringindex-bench.mk
include make/algorithms-bench.mk
include make/ordered-maps-bench.mk
include make/hash-sketch-bench.mk
include make/spatial-bench.mk
include make/optimization-bench.mk

.PHONY: verify
verify: go-test go-vet goose-test
