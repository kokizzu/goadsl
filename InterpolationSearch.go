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

// Interpolation Search : O(log log n)
func InterpolationSearch(arr []int, search int) int {
	var low, high, mid int
	low = 0
	high = len(arr)-1
	for low <= high {
		mid = low + (high - low) * ((search - arr[low]) / (arr[high] - arr[low]))
		if search == arr[mid] {
			return mid+1
		} else if search < arr[mid] {
			high = mid - 1
		} else {
			low = mid + 1
		}
	}
	return -1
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
	pos := InterpolationSearch(arr, search)
	if pos == -1 {
		fmt.Println(search, "tidak ditemukan")
	} else {
		fmt.Println(search, "ada di urutan ke", pos)
	}
}
