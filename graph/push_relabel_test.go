package graph

import (
	"errors"
	"math"
	"math/rand"
	"testing"
)

func TestPushRelabelMaximumFlow(t *testing.T) {
	edges := []FlowEdge{
		{From: 0, To: 1, Capacity: 16}, {From: 0, To: 2, Capacity: 13},
		{From: 1, To: 2, Capacity: 10}, {From: 2, To: 1, Capacity: 4},
		{From: 1, To: 3, Capacity: 12}, {From: 3, To: 2, Capacity: 9},
		{From: 2, To: 4, Capacity: 14}, {From: 4, To: 3, Capacity: 7},
		{From: 3, To: 5, Capacity: 20}, {From: 4, To: 5, Capacity: 4},
	}
	if flow, err := PushRelabel(6, edges, 0, 5); err != nil || flow != 23 {
		t.Fatalf("max flow = %d, %v; want 23", flow, err)
	}

	parallel := []FlowEdge{
		{From: 0, To: 1, Capacity: 4}, {From: 0, To: 1, Capacity: 3},
		{From: 1, To: 0, Capacity: 5}, {From: 1, To: 2, Capacity: 10},
		{From: 1, To: 1, Capacity: 99}, {From: 0, To: 2, Capacity: 0},
	}
	if flow, err := PushRelabel(3, parallel, 0, 2); err != nil || flow != 7 {
		t.Fatalf("parallel/antiparallel max flow = %d, %v; want 7", flow, err)
	}
	if flow, err := PushRelabel(3, parallel, 1, 1); err != nil || flow != 0 {
		t.Fatalf("source=sink flow = %d, %v; want 0", flow, err)
	}
}

func TestPushRelabelValidationAndOverflow(t *testing.T) {
	if flow, err := PushRelabel(2, nil, -1, 1); !errors.Is(err, ErrInvalidSource) || flow != 0 {
		t.Fatalf("invalid source = %d, %v", flow, err)
	}
	if flow, err := PushRelabel(2, nil, 0, 2); !errors.Is(err, ErrInvalidSink) || flow != 0 {
		t.Fatalf("invalid sink = %d, %v", flow, err)
	}
	if flow, err := PushRelabel(2, []FlowEdge{{From: 0, To: 2, Capacity: 1}}, 0, 1); !errors.Is(err, ErrInvalidEdge) || flow != 0 {
		t.Fatalf("invalid endpoint = %d, %v", flow, err)
	}
	if flow, err := PushRelabel(2, []FlowEdge{{From: 0, To: 1, Capacity: -1}}, 0, 1); !errors.Is(err, ErrInvalidCapacity) || flow != 0 {
		t.Fatalf("negative capacity = %d, %v", flow, err)
	}
	tooMuch := []FlowEdge{{From: 0, To: 1, Capacity: math.MaxInt64}, {From: 0, To: 1, Capacity: 1}}
	if flow, err := PushRelabel(2, tooMuch, 0, 1); !errors.Is(err, ErrFlowOverflow) || flow != 0 {
		t.Fatalf("overflow result = %d, %v", flow, err)
	}

	// The preflow at vertex 1 exceeds int64, but only one unit can reach the
	// sink. Excess accounting must allow the other units to return to source.
	temporaryExcess := []FlowEdge{
		{From: 0, To: 1, Capacity: math.MaxInt64},
		{From: 0, To: 1, Capacity: math.MaxInt64},
		{From: 1, To: 2, Capacity: 1},
	}
	if flow, err := PushRelabel(3, temporaryExcess, 0, 2); err != nil || flow != 1 {
		t.Fatalf("large temporary excess flow = %d, %v; want 1", flow, err)
	}
}

func TestPushRelabelAgainstMinimumCut(t *testing.T) {
	rng := rand.New(rand.NewSource(19880610))
	for trial := 0; trial < 500; trial++ {
		vertexCount := rng.Intn(6) + 2
		edges := make([]FlowEdge, 0, vertexCount*2)
		for from := 0; from < vertexCount; from++ {
			for to := 0; to < vertexCount; to++ {
				if rng.Intn(4) == 0 {
					edges = append(edges, FlowEdge{From: from, To: to, Capacity: int64(rng.Intn(10))})
					if rng.Intn(8) == 0 {
						edges = append(edges, FlowEdge{From: from, To: to, Capacity: int64(rng.Intn(10))})
					}
				}
			}
		}

		want := brutePushRelabelMinimumCut(vertexCount, edges)
		got, err := PushRelabel(vertexCount, edges, 0, vertexCount-1)
		if err != nil || got != want {
			t.Fatalf("trial %d: flow = %d, %v; min cut = %d; edges=%v", trial, got, err, want, edges)
		}
		dinic, err := Dinic(vertexCount, edges, 0, vertexCount-1)
		if err != nil || got != dinic {
			t.Fatalf("trial %d: push-relabel = %d; Dinic = %d, %v; edges=%v", trial, got, dinic, err, edges)
		}
	}
}

func brutePushRelabelMinimumCut(vertexCount int, edges []FlowEdge) int64 {
	minimum := int64(math.MaxInt64)
	for subset := 0; subset < 1<<vertexCount; subset++ {
		if subset&1 == 0 || subset&(1<<(vertexCount-1)) != 0 {
			continue
		}
		var capacity int64
		for _, edge := range edges {
			if subset&(1<<edge.From) != 0 && subset&(1<<edge.To) == 0 {
				capacity += edge.Capacity
			}
		}
		if capacity < minimum {
			minimum = capacity
		}
	}
	return minimum
}
