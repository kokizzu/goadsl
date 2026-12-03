.DEFAULT_GOAL := verify

include make/repo.mk
include make/project.mk

.PHONY: verify
verify: go-test go-vet goose-test
