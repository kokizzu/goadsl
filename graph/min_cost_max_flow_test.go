package graph

import (
	"errors"
	"math"
	"math/rand"
	"testing"
)

func TestMinCostMaxFlowUsesReverseResidualEdges(t *testing.T) {
	edges := []CostFlowEdge{
		{From: 0, To: 1, Capacity: 1, Cost: 0},
		{From: 0, To: 2, Capacity: 1, Cost: 0},
		{From: 1, To: 2, Capacity: 1, Cost: 0},
		{From: 1, To: 3, Capacity: 1, Cost: 1},
		{From: 2, To: 3, Capacity: 1, Cost: 0},
	}
	flow, cost, err := MinCostMaxFlow(4, edges, 0, 3, 2)
	if err != nil || flow != 2 || cost != 1 {
		t.Fatalf("MinCostMaxFlow() = %d, %d, %v; want 2, 1, nil", flow, cost, err)
	}
}

func TestMinCostMaxFlowNegativeEdgesAndLimits(t *testing.T) {
	edges := []CostFlowEdge{
		{From: 0, To: 1, Capacity: 3, Cost: -2},
		{From: 1, To: 2, Capacity: 3, Cost: 4},
		{From: 0, To: 2, Capacity: 2, Cost: 3},
	}
	flow, cost, err := MinCostMaxFlow(3, edges, 0, 2, 4)
	if err != nil || flow != 4 || cost != 9 {
		t.Fatalf("MinCostMaxFlow() = %d, %d, %v; want 4, 9, nil", flow, cost, err)
	}
	flow, cost, err = MinCostMaxFlow(3, edges, 0, 2, 1)
	if err != nil || flow != 1 || cost != 2 {
		t.Fatalf("limited MinCostMaxFlow() = %d, %d, %v; want 1, 2, nil", flow, cost, err)
	}
	flow, cost, err = MinCostMaxFlow(3, edges, 2, 0, 10)
	if err != nil || flow != 0 || cost != 0 {
		t.Fatalf("unreachable MinCostMaxFlow() = %d, %d, %v; want 0, 0, nil", flow, cost, err)
	}
	flow, cost, err = MinCostMaxFlow(3, edges, 0, 0, 10)
	if err != nil || flow != 0 || cost != 0 {
		t.Fatalf("same-terminal MinCostMaxFlow() = %d, %d, %v; want 0, 0, nil", flow, cost, err)
	}
	flow, cost, err = MinCostMaxFlow(2, []CostFlowEdge{{From: 0, To: 1, Capacity: 1, Cost: -5}}, 0, 1, 1)
	if err != nil || flow != 1 || cost != -5 {
		t.Fatalf("negative-cost flow = %d, %d, %v; want 1, -5, nil", flow, cost, err)
	}
	flow, cost, err = MinCostMaxFlow(2, []CostFlowEdge{{From: 0, To: 1, Capacity: math.MaxInt64, Cost: 0}}, 0, 1, math.MaxInt64)
	if err != nil || flow != math.MaxInt64 || cost != 0 {
		t.Fatalf("maximum-capacity flow = %d, %d, %v; want MaxInt64, 0, nil", flow, cost, err)
	}
}

func TestMinCostMaxFlowAgainstExhaustiveTinyDAGs(t *testing.T) {
	rng := rand.New(rand.NewSource(19840604))
	for trial := 0; trial < 200; trial++ {
		vertices := 3 + rng.Intn(3)
		edges := make([]CostFlowEdge, 0, 7)
		for count := rng.Intn(7); count > 0; count-- {
			from := rng.Intn(vertices - 1)
			to := from + 1 + rng.Intn(vertices-from-1)
			edges = append(edges, CostFlowEdge{From: from, To: to, Capacity: int64(rng.Intn(3)), Cost: int64(rng.Intn(10) - 4)})
		}
		limit := int64(rng.Intn(6))
		wantFlow, wantCost := bruteMinCostFlow(vertices, edges, 0, vertices-1, limit)
		gotFlow, gotCost, err := MinCostMaxFlow(vertices, edges, 0, vertices-1, limit)
		if err != nil || gotFlow != wantFlow || gotCost != wantCost {
			t.Fatalf("trial %d: MinCostMaxFlow() = %d, %d, %v; want %d, %d; edges=%+v limit=%d", trial, gotFlow, gotCost, err, wantFlow, wantCost, edges, limit)
		}
	}
}

func bruteMinCostFlow(vertexCount int, edges []CostFlowEdge, source, sink int, limit int64) (bestFlow, bestCost int64) {
	bestFlow, bestCost = -1, math.MaxInt64
	net := make([]int64, vertexCount)
	var visit func(int, int64)
	visit = func(edgeIndex int, totalCost int64) {
		if edgeIndex == len(edges) {
			flow := net[source]
			if flow < 0 || flow > limit || net[sink] != -flow {
				return
			}
			for vertex := 0; vertex < vertexCount; vertex++ {
				if vertex != source && vertex != sink && net[vertex] != 0 {
					return
				}
			}
			if flow > bestFlow || flow == bestFlow && totalCost < bestCost {
				bestFlow, bestCost = flow, totalCost
			}
			return
		}
		edge := edges[edgeIndex]
		for amount := int64(0); amount <= edge.Capacity; amount++ {
			net[edge.From] += amount
			net[edge.To] -= amount
			visit(edgeIndex+1, totalCost+amount*edge.Cost)
			net[edge.From] -= amount
			net[edge.To] += amount
		}
	}
	visit(0, 0)
	return bestFlow, bestCost
}

func TestMinCostMaxFlowRejectsInvalidAndOverflowingInput(t *testing.T) {
	negativeCycle := []CostFlowEdge{{From: 0, To: 1, Capacity: 1, Cost: -2}, {From: 1, To: 0, Capacity: 1, Cost: 1}}
	if _, _, err := MinCostMaxFlow(3, negativeCycle, 0, 2, 1); !errors.Is(err, ErrNegativeCostCycle) {
		t.Fatalf("negative cycle error = %v", err)
	}
	disconnectedNegativeCycle := []CostFlowEdge{{From: 1, To: 2, Capacity: 1, Cost: -2}, {From: 2, To: 1, Capacity: 1, Cost: 1}}
	if _, _, err := MinCostMaxFlow(4, disconnectedNegativeCycle, 0, 3, 1); !errors.Is(err, ErrNegativeCostCycle) {
		t.Fatalf("disconnected negative cycle error = %v", err)
	}
	negativeSelfLoop := []CostFlowEdge{{From: 0, To: 0, Capacity: 1, Cost: -1}}
	if _, _, err := MinCostMaxFlow(2, negativeSelfLoop, 0, 1, 1); !errors.Is(err, ErrNegativeCostCycle) {
		t.Fatalf("negative self-loop error = %v", err)
	}
	if _, _, err := MinCostMaxFlow(2, []CostFlowEdge{{From: 0, To: 1, Capacity: -1}}, 0, 1, 1); !errors.Is(err, ErrInvalidCapacity) {
		t.Fatalf("negative capacity error = %v", err)
	}
	if _, _, err := MinCostMaxFlow(2, []CostFlowEdge{{From: 0, To: 1, Capacity: 1, Cost: math.MinInt64}}, 0, 1, 1); !errors.Is(err, ErrCostFlowOverflow) {
		t.Fatalf("minimum-int edge cost error = %v", err)
	}
	if _, _, err := MinCostMaxFlow(2, []CostFlowEdge{{From: 0, To: 1, Capacity: 2, Cost: math.MaxInt64}}, 0, 1, 2); !errors.Is(err, ErrCostFlowOverflow) {
		t.Fatalf("cost multiplication overflow error = %v", err)
	}
	if _, _, err := MinCostMaxFlow(2, nil, 0, 1, -1); !errors.Is(err, ErrInvalidFlowLimit) {
		t.Fatalf("negative limit error = %v", err)
	}
}
