package main

import "fmt"
import "math/rand"
import "time"
import "sort"
import "math"

// Random Int : O(1)
func random(min, max int) int {
	rand.Seed(time.Now().UTC().UnixNano())
	return min + rand.Intn(max + 1 - min)
}

// Return the smaller of a or b : O(1) 
func min(a, b int) int {
	if a < b {
		return a
	} else {
		return b
	}
}

// Jump Search : O(√n)
func JumpSearch(arr []int, search int) int {
	var a, b, n int
	n = len(arr)
	a = 0
	b = int(math.Floor(math.Sqrt(float64(n))))
	for arr[min(b, n)-1] < search {
		a = b
		b = b + int(math.Floor(math.Sqrt(float64(n))))
		if a >= n {
			return -1
		}
	}
	for arr[a] < search {
		a = a + 1
		if a == min(b, n) {
			return -1
		}
	}
	if arr[a] == search {
		return a+1
	} else {
		return -1
	}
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
	pos := JumpSearch(arr, search)
	if pos == -1 {
		fmt.Println(search, "tidak ditemukan")
	} else {
		fmt.Println(search, "ada di urutan ke", pos)
	}
}
