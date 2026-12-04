.PHONY: go-format-smawk

go-format-smawk:
	node scripts/format-go.mjs optimization/smawk.go optimization/smawk_test.go
