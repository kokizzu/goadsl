.PHONY: go-test-max-flow go-bench-max-flow goose-test-max-flow goose-bench-max-flow
.PHONY: go-format-max-flow-bench go-test-scc go-bench-scc goose-test-scc goose-bench-scc go-format-scc
.PHONY: go-format-apsp go-test-apsp go-bench-apsp goose-test-apsp goose-bench-apsp

go-format: go-format-max-flow-bench
go-format: go-format-scc
go-format: go-format-apsp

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

go-format-apsp:
	node scripts/format-go.mjs graph/apsp_bench_test.go

go-test-apsp:
	node scripts/project.mjs go-test-apsp

go-bench-apsp:
	node scripts/project.mjs go-bench-apsp

goose-test-apsp:
	node scripts/project.mjs goose-run goose/graph/floyd_warshall.goose
	node scripts/project.mjs goose-run goose/graph/johnson.goose

goose-bench-apsp:
	node scripts/project.mjs goose-bench-apsp

.PHONY: go-bench-bidirectional-dijkstra go-bench-contraction-hierarchy go-bench-landmark-astar go-bench-mst go-bench-suurballe go-bench-yen-k-shortest go-format-arborescence go-format-astar go-format-biconnected go-format-bidirectional-dijkstra go-format-boruvka go-format-centroid-nearest go-format-contraction-hierarchy go-format-dag-shortest-paths go-format-dominator-tree go-format-edmonds-matching go-format-euler-tour-tree go-format-floyd-warshall go-format-gomory-hu go-format-heavy-light go-format-hungarian go-format-landmark-astar go-format-stoer-wagner go-format-suurballe go-format-yen-k-shortest go-test-bidirectional-dijkstra go-test-contraction-hierarchy go-test-landmark-astar go-test-suurballe go-test-yen-k-shortest goose-bench-bidirectional-dijkstra goose-bench-contraction-hierarchy goose-bench-landmark-astar goose-bench-mst goose-bench-suurballe goose-bench-yen-k-shortest goose-test-bidirectional-dijkstra goose-test-contraction-hierarchy goose-test-landmark-astar goose-test-suurballe goose-test-yen-k-shortest

go-format-yen-k-shortest:
	node scripts/format-go.mjs graph/yen_k_shortest.go graph/yen_k_shortest_test.go graph/yen_k_shortest_bench_test.go

go-test-yen-k-shortest:
	node scripts/project.mjs go-test-yen-k-shortest

go-bench-yen-k-shortest:
	node scripts/project.mjs go-bench-yen-k-shortest

goose-test-yen-k-shortest:
	node scripts/project.mjs goose-run goose/graph/yen_k_shortest.goose

goose-bench-yen-k-shortest:
	node scripts/project.mjs goose-bench-yen-k-shortest

go-format-suurballe:
	node scripts/format-go.mjs graph/suurballe.go graph/suurballe_test.go graph/suurballe_bench_test.go

go-test-suurballe:
	node scripts/project.mjs go-test-suurballe

go-bench-suurballe:
	node scripts/project.mjs go-bench-suurballe

goose-test-suurballe:
	node scripts/project.mjs goose-run goose/graph/suurballe.goose

goose-bench-suurballe:
	node scripts/project.mjs goose-bench-suurballe

go-format-landmark-astar:
	node scripts/format-go.mjs graph/landmark_astar.go graph/landmark_astar_test.go graph/contraction_hierarchy_bench_test.go

go-test-landmark-astar:
	node scripts/project.mjs go-test-landmark-astar

go-bench-landmark-astar:
	node scripts/project.mjs go-bench-landmark-astar

goose-test-landmark-astar:
	node scripts/project.mjs goose-run goose/graph/landmark_astar.goose

goose-bench-landmark-astar:
	node scripts/project.mjs goose-bench-landmark-astar

go-format-bidirectional-dijkstra:
	node scripts/format-go.mjs graph/bidirectional_dijkstra.go graph/bidirectional_dijkstra_test.go graph/contraction_hierarchy_bench_test.go

go-test-bidirectional-dijkstra:
	node scripts/project.mjs go-test-bidirectional-dijkstra

go-bench-bidirectional-dijkstra:
	node scripts/project.mjs go-bench-bidirectional-dijkstra

goose-test-bidirectional-dijkstra:
	node scripts/project.mjs goose-run goose/graph/bidirectional_dijkstra.goose

goose-bench-bidirectional-dijkstra:
	node scripts/project.mjs goose-bench-bidirectional-dijkstra

go-format-contraction-hierarchy:
	node scripts/format-go.mjs graph/contraction_hierarchy.go graph/contraction_hierarchy_test.go graph/contraction_hierarchy_bench_test.go

go-test-contraction-hierarchy:
	node scripts/project.mjs go-test-contraction-hierarchy

go-bench-contraction-hierarchy:
	node scripts/project.mjs go-bench-contraction-hierarchy

goose-test-contraction-hierarchy:
	node scripts/project.mjs goose-run goose/graph/contraction_hierarchy.goose

goose-bench-contraction-hierarchy:
	node scripts/project.mjs goose-bench-contraction-hierarchy

go-format-boruvka:
	node scripts/format-go.mjs graph/kruskal.go graph/boruvka.go graph/boruvka_test.go graph/prim.go graph/prim_test.go graph/mst_bench_test.go

go-format-heavy-light:
	node scripts/format-go.mjs graph/heavy_light.go graph/heavy_light_test.go

go-bench-mst:
	node scripts/project.mjs go-bench-mst

goose-bench-mst:
	node scripts/project.mjs goose-bench-mst

go-format-centroid-nearest:
	node scripts/format-go.mjs graph/centroid_nearest.go graph/centroid_nearest_test.go

go-format-stoer-wagner:
	node scripts/format-go.mjs graph/stoer_wagner.go graph/stoer_wagner_test.go

go-format-edmonds-matching:
	node scripts/format-go.mjs graph/edmonds_matching.go graph/edmonds_matching_test.go

go-format-gomory-hu:
	node scripts/format-go.mjs graph/dinic.go graph/gomory_hu.go graph/gomory_hu_test.go

go-format-dominator-tree:
	node scripts/format-go.mjs graph/dominator.go graph/dominator_test.go

go-format-floyd-warshall:
	node scripts/format-go.mjs graph/floyd_warshall.go graph/floyd_warshall_test.go

go-format-hungarian:
	node scripts/format-go.mjs graph/hungarian.go graph/hungarian_test.go

go-format-astar:
	node scripts/format-go.mjs graph/astar.go graph/astar_test.go

go-format-arborescence:
	node scripts/format-go.mjs graph/arborescence.go graph/arborescence_test.go

go-format-euler-tour-tree:
	node scripts/format-go.mjs graph/euler_tour_tree.go graph/euler_tour_tree_test.go

go-format-biconnected:
	node scripts/format-go.mjs graph/biconnected.go graph/biconnected_test.go

go-format-dag-shortest-paths:
	node scripts/format-go.mjs graph/dag_shortest_paths.go graph/dag_shortest_paths_test.go
