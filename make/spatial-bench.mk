.PHONY: go-format-closest-pair go-format-convex-hull

go-format-convex-hull:
	node scripts/format-go.mjs spatial/convex_hull.go spatial/convex_hull_test.go

go-format-closest-pair:
	node scripts/format-go.mjs spatial/closest_pair.go spatial/closest_pair_test.go
