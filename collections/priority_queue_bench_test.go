package collections

import (
	"slices"
	"testing"
)

const priorityQueueBenchmarkN = 16_384

type priorityQueueRun func(input, output []int64)

type priorityQueueBenchmarkCase struct {
	name string
	run  priorityQueueRun
}

func priorityQueueLess(left, right int64) bool { return left < right }

func priorityQueueInput() []int64 {
	values := make([]int64, priorityQueueBenchmarkN)
	state := uint64(20261205)
	for index := range values {
		state += 0x9e3779b97f4a7c15
		value := state
		value = (value ^ (value >> 30)) * 0xbf58476d1ce4e5b9
		value = (value ^ (value >> 27)) * 0x94d049bb133111eb
		values[index] = int64((value ^ (value >> 31)) & 0x7fffffffffffffff)
	}
	return values
}

func priorityQueueCases() []priorityQueueBenchmarkCase {
	return []priorityQueueBenchmarkCase{
		{name: "Binary-heap", run: runBinaryPriorityQueue},
		{name: "4-ary-heap", run: runFourAryPriorityQueue},
		{name: "Min-max-heap", run: runMinMaxPriorityQueue},
		{name: "Pairing-heap", run: runPairingPriorityQueue},
		{name: "Fibonacci-heap", run: runFibonacciPriorityQueue},
	}
}

func runFourAryPriorityQueue(input, output []int64) {
	heap, err := NewDAryHeap(4, priorityQueueLess)
	if err != nil {
		panic(err)
	}
	for _, value := range input {
		heap.Push(value)
	}
	for index := range output {
		value, ok := heap.Pop()
		if !ok {
			panic("4-ary heap became empty before it was drained")
		}
		output[index] = value
	}
	if !heap.Empty() {
		panic("4-ary heap contained values after it was drained")
	}
}

func runBinaryPriorityQueue(input, output []int64) {
	heap := NewHeap(priorityQueueLess)
	for _, value := range input {
		heap.Push(value)
	}
	for index := range output {
		value, ok := heap.Pop()
		if !ok {
			panic("binary heap became empty before it was drained")
		}
		output[index] = value
	}
	if !heap.Empty() {
		panic("binary heap contained values after it was drained")
	}
}

func runMinMaxPriorityQueue(input, output []int64) {
	heap, err := NewMinMaxHeap(priorityQueueLess)
	if err != nil {
		panic(err)
	}
	for _, value := range input {
		if !heap.Push(value) {
			panic("min-max heap rejected an input")
		}
	}
	for index := range output {
		value, ok := heap.PopMin()
		if !ok {
			panic("min-max heap became empty before it was drained")
		}
		output[index] = value
	}
	if heap.Len() != 0 {
		panic("min-max heap contained values after it was drained")
	}
}

func runPairingPriorityQueue(input, output []int64) {
	heap := NewPairingHeap(priorityQueueLess)
	for _, value := range input {
		heap.Push(value)
	}
	for index := range output {
		value, ok := heap.Pop()
		if !ok {
			panic("pairing heap became empty before it was drained")
		}
		output[index] = value
	}
	if !heap.Empty() {
		panic("pairing heap contained values after it was drained")
	}
}

func runFibonacciPriorityQueue(input, output []int64) {
	heap := NewFibonacciHeap(priorityQueueLess)
	for _, value := range input {
		heap.Push(value)
	}
	for index := range output {
		value, ok := heap.Pop()
		if !ok {
			panic("Fibonacci heap became empty before it was drained")
		}
		output[index] = value
	}
	if !heap.Empty() {
		panic("Fibonacci heap contained values after it was drained")
	}
}

func priorityQueueExpected(input []int64) []int64 {
	expected := slices.Clone(input)
	slices.Sort(expected)
	return expected
}

func verifyPriorityQueueOutput(output, expected []int64) bool {
	if len(output) != len(expected) {
		return false
	}
	for index, value := range expected {
		if output[index] != value {
			return false
		}
	}
	return true
}

func TestPriorityQueueImplementationsAgree(t *testing.T) {
	input := priorityQueueInput()
	expected := priorityQueueExpected(input)
	output := make([]int64, len(input))
	for _, testCase := range priorityQueueCases() {
		t.Run(testCase.name, func(t *testing.T) {
			testCase.run(input, output)
			if !verifyPriorityQueueOutput(output, expected) {
				t.Fatal("insert-and-drain output differs from sorted input")
			}
		})
	}
}

func BenchmarkPriorityQueueComparison(b *testing.B) {
	input := priorityQueueInput()
	expected := priorityQueueExpected(input)
	for _, testCase := range priorityQueueCases() {
		b.Run(testCase.name, func(b *testing.B) {
			output := make([]int64, len(input))
			b.ReportAllocs()
			b.ResetTimer()
			for range b.N {
				testCase.run(input, output)
			}
			b.StopTimer()
			if !verifyPriorityQueueOutput(output, expected) {
				b.Fatal("insert-and-drain output differs from sorted input")
			}
		})
	}
}
