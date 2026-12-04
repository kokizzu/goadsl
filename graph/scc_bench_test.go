package graph

import "testing"

var sccBenchmarkChecksum int

type sccBenchmarkWorkload struct {
	name          string
	adjacency     [][]int
	expectedIDs   []int
	expectedCount int
}

func sccBenchmarkFixtures() []sccBenchmarkWorkload {
	const vertexCount = 8192
	workloads := make([]sccBenchmarkWorkload, 0, 2)
	for mode := 0; mode < 2; mode++ {
		adjacency := make([][]int, vertexCount)
		expectedIDs := make([]int, vertexCount)
		groupSize := 8
		groupCount := vertexCount / groupSize
		name := "Many_components"
		if mode == 1 {
			groupSize = vertexCount
			groupCount = 1
			name = "One_large_component"
		}
		for vertex := 0; vertex < vertexCount; vertex++ {
			expectedIDs[vertex] = vertex / groupSize
			if mode == 0 {
				group := vertex / groupSize
				offset := vertex % groupSize
				base := group * groupSize
				adjacency[vertex] = append(adjacency[vertex], base+(offset+1)%groupSize, base+(offset+5)%groupSize)
				if group+1 < groupCount {
					nextBase := base + groupSize
					adjacency[vertex] = append(adjacency[vertex], nextBase+offset, nextBase+(offset+3)%groupSize)
				}
			} else {
				adjacency[vertex] = []int{
					(vertex + 1) % vertexCount,
					(vertex + 17) % vertexCount,
					(vertex + 101) % vertexCount,
					(vertex + 367) % vertexCount,
				}
			}
		}
		workloads = append(workloads, sccBenchmarkWorkload{
			name: name, adjacency: adjacency, expectedIDs: expectedIDs, expectedCount: groupCount,
		})
	}
	return workloads
}

func BenchmarkSCCComparison(b *testing.B) {
	for _, workload := range sccBenchmarkFixtures() {
		tarjanIDs, tarjanComponents, err := StronglyConnectedComponents(workload.adjacency)
		if err != nil || !validSCCPartition(tarjanIDs, tarjanComponents, workload.expectedIDs) || len(tarjanComponents) != workload.expectedCount {
			b.Fatalf("%s Tarjan partition invalid: components=%d, err=%v", workload.name, len(tarjanComponents), err)
		}
		kosarajuIDs, kosarajuComponents, err := KosarajuStronglyConnectedComponents(workload.adjacency)
		if err != nil || !validSCCPartition(kosarajuIDs, kosarajuComponents, workload.expectedIDs) || len(kosarajuComponents) != workload.expectedCount {
			b.Fatalf("%s Kosaraju partition invalid: components=%d, err=%v", workload.name, len(kosarajuComponents), err)
		}
		gabowIDs, gabowComponents, err := GabowStronglyConnectedComponents(workload.adjacency)
		if err != nil || !validSCCPartition(gabowIDs, gabowComponents, workload.expectedIDs) || len(gabowComponents) != workload.expectedCount {
			b.Fatalf("%s Gabow partition invalid: components=%d, err=%v", workload.name, len(gabowComponents), err)
		}

		b.Run(workload.name+"/Tarjan", func(b *testing.B) {
			b.ReportAllocs()
			b.ResetTimer()
			var ids []int
			var components [][]int
			var err error
			for iteration := 0; iteration < b.N; iteration++ {
				ids, components, err = StronglyConnectedComponents(workload.adjacency)
			}
			b.StopTimer()
			if err != nil || !validSCCPartition(ids, components, workload.expectedIDs) {
				b.Fatalf("Tarjan result invalid: components=%d, err=%v", len(components), err)
			}
			sccBenchmarkChecksum = len(components)
		})
		b.Run(workload.name+"/Kosaraju", func(b *testing.B) {
			b.ReportAllocs()
			b.ResetTimer()
			var ids []int
			var components [][]int
			var err error
			for iteration := 0; iteration < b.N; iteration++ {
				ids, components, err = KosarajuStronglyConnectedComponents(workload.adjacency)
			}
			b.StopTimer()
			if err != nil || !validSCCPartition(ids, components, workload.expectedIDs) {
				b.Fatalf("Kosaraju result invalid: components=%d, err=%v", len(components), err)
			}
			sccBenchmarkChecksum = len(components)
		})
		b.Run(workload.name+"/Gabow", func(b *testing.B) {
			b.ReportAllocs()
			b.ResetTimer()
			var ids []int
			var components [][]int
			var err error
			for iteration := 0; iteration < b.N; iteration++ {
				ids, components, err = GabowStronglyConnectedComponents(workload.adjacency)
			}
			b.StopTimer()
			if err != nil || !validSCCPartition(ids, components, workload.expectedIDs) {
				b.Fatalf("Gabow result invalid: components=%d, err=%v", len(components), err)
			}
			sccBenchmarkChecksum = len(components)
		})
	}
}
