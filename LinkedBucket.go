package main

import (
	"fmt"
	"math/rand"
)

type Any interface{}

type Node struct {
	Data     int
	NextLink *Node
}

func (n *Node) GetData() int {
	return n.Data
}

func (n *Node) SetData(data int) {
	n.Data = data
}

func (n *Node) GetNext() *Node {
	return n.NextLink
}

func (n *Node) SetNext(next *Node) {
	n.NextLink = next
}

func (n *Node) HasNext() bool {
	if n.NextLink == nil {
		return false
	}
	return true
}

type Hash struct {
	bucket []*Linked
	size   int
}

func NewHash(size int) *Hash {
	return &Hash{make([]*Linked, size), size}
}

func (h *Hash) Pinpoint(n int) int {
	n %= h.size
	return n
}

func (h *Hash) Insert(n int) {
	in := h.Pinpoint(n)
	if h.bucket[in] == nil {
		h.bucket[in] = NewLinked()
	}
	h.bucket[in].Push(&Node{n, nil})
}

type Linked struct {
	Top   *Node
	count int
}

func NewLinked() *Linked {
	return &Linked{}
}

func (s *Linked) Count() int {
	return s.count
}

func (s *Linked) Push(masuk *Node) int {
	s.count++
	if s.Top == nil {
		s.Top = masuk
		return 0
	}
	current := s.Top
	for current.GetNext() != nil {
		current = current.GetNext()
	}
	current.SetNext(masuk)
	return s.count
}

func (s *Linked) Pop(n int) {
	if s.Top != nil {
		s.count--
		current := s.Top
		var prev *Node
		for current.GetNext() != nil && current.Data != n{
			prev = current
			current = current.GetNext()
		}
		if prev == nil {
			s.Top = nil
		} else {
			prev.SetNext(nil)
		}
		//fmt.Println(current.Data)
	}
}

func (h *Hash) Remove(n int) {
	in := h.Pinpoint(n)
	fmt.Println("Data dibucket ke",in)
	h.bucket[in].Pop(n)
}

func (h *Hash) Print() {
	for i := 0; i < h.size; i++ {
		if h.bucket[i] != nil {
			fmt.Printf("Bucket %d: ", i)
			h.bucket[i].Print()
		}
	}
}

func (s *Linked) Print() {
	n := s.count
	if s.Top == nil {
		fmt.Println("KOSONG")
		return
	}
	current := s.Top
	pos := 0
	for current != nil && pos < n {
		fmt.Printf("%#v ", current.Data)
		current = current.GetNext()
		pos++
	}
	fmt.Println()
}

func (h *Hash) Find(n int) (cek bool, hop int) {
	in := h.Pinpoint(n)
	cek, hop = false, 0
	if h.bucket[in] == nil {
		return
	}
	current := h.bucket[in].Top
	for current != nil {
		hop++
		if current.Data == n {
			cek = true
			return
		}
		current = current.GetNext()
	}
	return
}

func main() {
	fmt.Println("Ukuran bucket: 10")
	s := NewHash(10)
	fmt.Println()
	fmt.Println("Masukkan 20 integer acak:")
	for i := 0; i < 15; i++ {
		a := rand.Intn(100)
		fmt.Print(a)
		s.Insert(a)
		if i==14 { fmt.Println()
		} else { fmt.Print(" ") }
	}
	s.Print()
	fmt.Println()
	fmt.Println("Cari 5 integer acak:")
	for i := 0; i < 5; i++ {
		a := rand.Intn(100)
		fmt.Println("Yang dicari:", a)
		found, hop := s.Find(a)
		if found == true {
			fmt.Println("Found!", "Hop:", hop)
		} else {
			fmt.Println("Not Found!")
		}
		fmt.Println()
	}

	s.Print()
	fmt.Println()

	fmt.Println()
	fmt.Println("Hapus 5 integer acak:")
	for i := 0; i < 5; i++ {
		a := rand.Intn(100)
		fmt.Println("Yang akan dihapus:", a)
		found, hop := s.Find(a)
		if found == true {
		        fmt.Println("Found!","Hop:",hop)
			s.Remove(a)
			s.Print()
		} else {
			fmt.Println("Data not exist yet")
		}
		fmt.Println()
	}
}
