package graph

import "testing"

var maxFlowBenchmarkChecksum int64

func maxFlowBenchmarkFixture(layers, width int) (int, []FlowEdge, int64) {
	vertexCount := layers*width + 2
	sink := vertexCount - 1
	edges := make([]FlowEdge, 0, (layers-1)*width*width+2*width)
	var sourceCapacity, sinkCapacity int64
	for vertex := 0; vertex < width; vertex++ {
		capacity := int64(1 + (vertex*37+17)%100)
		edges = append(edges, FlowEdge{From: 0, To: 1 + vertex, Capacity: capacity})
		sourceCapacity += capacity
	}
	internalCapacity := int64(100*width + 1)
	for layer := 0; layer+1 < layers; layer++ {
		fromBase := 1 + layer*width
		toBase := fromBase + width
		for from := 0; from < width; from++ {
			for to := 0; to < width; to++ {
				edges = append(edges, FlowEdge{
					From: fromBase + from, To: toBase + to, Capacity: internalCapacity,
				})
			}
		}
	}
	lastBase := 1 + (layers-1)*width
	for vertex := 0; vertex < width; vertex++ {
		capacity := int64(1 + (vertex*53+29)%100)
		edges = append(edges, FlowEdge{From: lastBase + vertex, To: sink, Capacity: capacity})
		sinkCapacity += capacity
	}
	if sinkCapacity < sourceCapacity {
		return vertexCount, edges, sinkCapacity
	}
	return vertexCount, edges, sourceCapacity
}

func BenchmarkMaxFlowComparison(b *testing.B) {
	workloads := []struct {
		name   string
		layers int
		width  int
	}{
		{name: "Dense_layered_8x32", layers: 8, width: 32},
		{name: "Sparse_layered_64x8", layers: 64, width: 8},
	}
	for _, workload := range workloads {
		vertexCount, edges, want := maxFlowBenchmarkFixture(workload.layers, workload.width)
		sink := vertexCount - 1
		flow, sourceSide, err := dinicWithCut(vertexCount, edges, 0, sink)
		if err != nil || flow != want {
			b.Fatalf("%s Dinic flow = %d, %v; want %d", workload.name, flow, err, want)
		}
		var cutCapacity int64
		for _, edge := range edges {
			if sourceSide[edge.From] && !sourceSide[edge.To] {
				cutCapacity += edge.Capacity
			}
		}
		if cutCapacity != flow {
			b.Fatalf("%s cut capacity = %d; flow = %d", workload.name, cutCapacity, flow)
		}
		pushRelabelFlow, err := PushRelabel(vertexCount, edges, 0, sink)
		if err != nil || pushRelabelFlow != want {
			b.Fatalf("%s push-relabel flow = %d, %v; want %d", workload.name, pushRelabelFlow, err, want)
		}

		b.Run(workload.name+"/Dinic", func(b *testing.B) {
			b.ReportAllocs()
			b.ResetTimer()
			var result int64
			var err error
			for iteration := 0; iteration < b.N; iteration++ {
				result, err = Dinic(vertexCount, edges, 0, sink)
			}
			b.StopTimer()
			if err != nil || result != want {
				b.Fatalf("flow = %d, %v; want %d", result, err, want)
			}
			maxFlowBenchmarkChecksum = result
		})
		b.Run(workload.name+"/Highest_label_push_relabel", func(b *testing.B) {
			b.ReportAllocs()
			b.ResetTimer()
			var result int64
			var err error
			for iteration := 0; iteration < b.N; iteration++ {
				result, err = PushRelabel(vertexCount, edges, 0, sink)
			}
			b.StopTimer()
			if err != nil || result != want {
				b.Fatalf("flow = %d, %v; want %d", result, err, want)
			}
			maxFlowBenchmarkChecksum = result
		})
	}
}
