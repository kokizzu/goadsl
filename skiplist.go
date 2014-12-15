package main
import(
        "fmt"
        "math/rand"
)
const Tmax = 64
type skiplist struct {
  T int
  kpl *skiplistNode
}

type skiplistNode struct {
        nilai string
        next []*skiplistNode
        prev *skiplistNode
}

func New() *skiplist {
        kpl := &skiplistNode{
                nilai: "",
                next: make([]*skiplistNode, Tmax),
        }
        return &skiplist{
                T: 0,
                kpl: kpl,
        }
}

func (s *skiplist) Set(nilai string) {
        level := 0
        for ; rand.Int31n(2) == 1; level++ {
                if level > s.T {
                        s.T = level
                        break
                }
        }
        node := &skiplistNode{
                nilai: nilai,
                next: make([]*skiplistNode, level+1),
        }
        current := s.kpl
        for i:= s.T; i>=0; i-- {
                for;current.next[i] != nil; current = current.next[i] {
                        next := current.next[i]
                        if next.nilai > nilai {
                                break
                        }
                }
                if i > level {
                        continue
                }
                node.next[i] = current.next[i]
		current.next[i] = node
		node.prev = current
	}
}

func (s *skiplist) draw() {
	rate := make(map[string]int)
	for i, node := 0, s.kpl.next[0]; node != nil; node = node.next[0] {
		rate[node.nilai] = i
		i++
	}

	for level := s.T; level >= 0; level-- {
		if s.kpl.next[level] == nil {
			continue
		}
		for i, node := 0, s.kpl.next[level]; node != nil; node = node.next[level] {
			rate := rate[node.nilai]
			for j := 0; j < rate-i; j++ {
				print("--")
			}
			print(node.nilai, "-")
			i = rate + 1
		}
		println("\n")
	}
	fmt.Println("")
}

func main() {
	// change "64" to anything else to see
	rand.Seed(8)
	sl := New()
	sl.Set("h")
	sl.Set("c")
	sl.Set("i")
	sl.Set("2")
	sl.Set("0")
	sl.Set("1")
	sl.Set("3")
	sl.Set("A")
	sl.Set("S")
	sl.Set("D")
	sl.draw()
}
