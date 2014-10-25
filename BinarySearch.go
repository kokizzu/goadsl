package main

import "fmt"
import "math/rand"
import "time"
import "sort"

// Random Int : O(1)
func random(min, max int) int {
	rand.Seed(time.Now().UTC().UnixNano())
	return min + rand.Intn(max + 1 - min)
}

// Binary Search : O(log n)
func BinarySearch(arr []int, search int) {
	var first, last, mid int
	first = 0
	last = len(arr) - 1
	mid = (first+last)/2
	for first <= last {
		if search > arr[mid] {
			first = mid + 1
		} else if search < arr[mid] {
			last = mid - 1
		} else if search == arr[mid] {
			fmt.Println(search, "ada di urutan ke", mid+1)
			return
		}
		mid = (first+last)/2
	}
	fmt.Println(search, "tidak ditemukan")
}

func main(){
	var n int
	n = random(10, 30)
	fmt.Println("Jumlah Elemen :", n)
	arr := make([]int, n)
	for i:=0; i<n; i++ {
		arr[i] = random(1, 20)
	}
	sort.Ints(arr)
	fmt.Println("Elemen :", arr)
	var search int
	search = random(1, 20)
	fmt.Println("Nilai yang ingin dicari :", search)
	BinarySearch(arr, search)
}
