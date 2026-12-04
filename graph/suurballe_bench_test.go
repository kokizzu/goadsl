package graph

import (
	"fmt"
	"testing"
)

const suurballeBenchmarkSide = 12

var suurballeBenchmarkCost int64

func BenchmarkSuurballeComparison(b *testing.B) {
	vertexCount := suurballeBenchmarkSide * suurballeBenchmarkSide
	weighted := make([]WeightedEdge, 0, vertexCount*4)
	flowEdges := make([]CostFlowEdge, 0, vertexCount*4)
	addUndirected := func(from, to int, weight int64) {
		weighted = append(weighted, WeightedEdge{From: from, To: to, Weight: weight}, WeightedEdge{From: to, To: from, Weight: weight})
		flowEdges = append(flowEdges,
			CostFlowEdge{From: from, To: to, Capacity: 1, Cost: weight},
			CostFlowEdge{From: to, To: from, Capacity: 1, Cost: weight},
		)
	}
	for y := 0; y < suurballeBenchmarkSide; y++ {
		for x := 0; x < suurballeBenchmarkSide; x++ {
			from := y*suurballeBenchmarkSide + x
			if x+1 < suurballeBenchmarkSide {
				to := from + 1
				addUndirected(from, to, int64(1+(from*7+to*3)%9))
			}
			if y+1 < suurballeBenchmarkSide {
				to := from + suurballeBenchmarkSide
				addUndirected(from, to, int64(1+(from*5+to*11)%13))
			}
		}
	}
	expected, err := SuurballeTwoEdgeDisjointPaths(vertexCount, weighted, 0, vertexCount-1)
	if err != nil {
		b.Fatal(err)
	}
	flow, cost, err := MinCostMaxFlow(vertexCount, flowEdges, 0, vertexCount-1, 2)
	if err != nil || flow != 2 || cost != expected.TotalWeight {
		b.Fatalf("min-cost-flow baseline = %d, %d, %v; Suurballe total = %d", flow, cost, err, expected.TotalWeight)
	}
	b.Run("Suurballe", func(b *testing.B) {
		b.ReportAllocs()
		b.ResetTimer()
		for iteration := 0; iteration < b.N; iteration++ {
			pair, err := SuurballeTwoEdgeDisjointPaths(vertexCount, weighted, 0, vertexCount-1)
			if err != nil || pair.TotalWeight != expected.TotalWeight {
				b.Fatalf("iteration %d result = %+v, %v; want total %d", iteration, pair, err, expected.TotalWeight)
			}
			suurballeBenchmarkCost = pair.TotalWeight
		}
	})
	b.Run("Min_cost_max_flow_2", func(b *testing.B) {
		b.ReportAllocs()
		b.ResetTimer()
		for iteration := 0; iteration < b.N; iteration++ {
			flow, cost, err := MinCostMaxFlow(vertexCount, flowEdges, 0, vertexCount-1, 2)
			if err != nil || flow != 2 || cost != expected.TotalWeight {
				b.Fatalf("iteration %d min-cost flow = %d, %d, %v; want flow 2 and cost %d", iteration, flow, cost, err, expected.TotalWeight)
			}
			suurballeBenchmarkCost = cost
		}
	})
}

func ExampleSuurballeTwoEdgeDisjointPaths() {
	edges := []WeightedEdge{{From: 0, To: 1, Weight: 2}, {From: 1, To: 3, Weight: 1}, {From: 0, To: 2, Weight: 1}, {From: 2, To: 3, Weight: 4}}
	pair, err := SuurballeTwoEdgeDisjointPaths(4, edges, 0, 3)
	if err != nil {
		fmt.Println(err)
		return
	}
	fmt.Println(pair.TotalWeight)
	// Output: 8
}
