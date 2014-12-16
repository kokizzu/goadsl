package main

import (
	"fmt"
)

type avlNode struct {
	Key            int
	Height         int
	Lchild, Rchild *avlNode
}

func leftRotate(root *avlNode) *avlNode {
	node := root.Rchild
	root.Rchild = node.Lchild
	node.Lchild = root

	root.Height = max(height(root.Lchild), height(root.Rchild)) + 1
	node.Height = max(height(node.Rchild), height(node.Lchild)) + 1
	return node
}

func leftRigthRotate(root *avlNode) *avlNode {
	root.Lchild = leftRotate(root.Lchild)
	root = rightRotate(root)
	return  root
}

func rightRotate(root *avlNode) *avlNode {
	node := root.Lchild
	root.Lchild = node.Rchild
	node.Rchild = root
	root.Height = max(height(root.Lchild), height(root.Rchild)) + 1
	node.Height = max(height(node.Lchild), height(node.Rchild)) + 1
	return node
}

func rightLeftRotate(root *avlNode) *avlNode {
	root.Rchild = rightRotate(root.Rchild)
	root = leftRotate(root)
	return  root
}

func height(root *avlNode) int {
	if root != nil {
		return root.Height
	}
	return -1
}

func max(a, b int) int {
	if a > b {
		return a
	}
	return b
}

func insert(root *avlNode, key int) *avlNode {
	if root == nil {
		root = &avlNode{key, 0, nil, nil}
		root.Height = max(height(root.Lchild), height(root.Rchild)) + 1
		return root
	} 

	if key < root.Key {
		root.Lchild = insert(root.Lchild, key)
		if height(root.Lchild)-height(root.Rchild) == 2 {
			if key < root.Lchild.Key {
				root = rightRotate(root)
			} else {
				root = leftRigthRotate(root)
			}
		}
	} 

	if key > root.Key {
		root.Rchild = insert(root.Rchild, key)
		if height(root.Rchild)-height(root.Lchild) == 2 {
			if key > root.Rchild.Key {
				root = leftRotate(root)
			} else {
				root = rightLeftRotate(root)
			}
		}
	}

	root.Height = max(height(root.Lchild), height(root.Rchild)) + 1
	return root
}

func Search(b *avlNode, data int) bool {
    if b == nil { return false }
    current := b
    for {
        if data < current.Key {
            if current.Lchild != nil {
                current = current.Lchild
            } else {
                break
            }
        } else if data > current.Key {
            if current.Rchild != nil {
                current = current.Rchild
            } else {
                break
            }
        } else {
            return true
        }
    }
    return false
}

func SearchMin(current *avlNode) int {
    if current.Lchild != nil { return SearchMin(current.Lchild) }
    return current.Key
}

func Delete(b *avlNode, data int) {
    if b == nil { return }
    if b.Key == data {
        auxroot := &avlNode{0, 0, b,nil}
        delete(b,auxroot,data)
        b = auxroot.Lchild
    } else {
        delete(b,nil,data)
    }
}

func delete(current, parent *avlNode, data int) {
    if data < current.Key {
        if current.Lchild == nil { return }
        delete(current.Lchild,current,data)
    } else if data > current.Key {
        if current.Rchild == nil { return }
        delete(current.Rchild,current,data)
    } else {
        if current.Lchild != nil && current.Rchild !=nil {
            current.Key = SearchMin(current.Rchild)
            delete(current.Rchild,current,current.Key)
        } else if parent.Lchild == current {
            if current.Lchild != nil {
                parent.Lchild = current.Lchild
            } else {
            	parent.Lchild = current.Rchild
            }
        } else if parent.Rchild == current {
            if current.Rchild != nil {
            	parent.Rchild = current.Rchild
            } else {
            	parent.Rchild = current.Lchild
            }
        }
    }
}


func Preorder(b *avlNode) {
    if b == nil { return }
    preorder(b)
    fmt.Println()
}

func preorder(current *avlNode) {
    fmt.Print(current.Key," ")
    if current.Lchild != nil { preorder(current.Lchild) }
    if current.Rchild != nil { preorder(current.Rchild) }
}

func Inorder(b *avlNode) {
    if b == nil { return }
    inorder(b)
    fmt.Println()
}

func inorder(current *avlNode) {
    if current.Lchild != nil { inorder(current.Lchild) }
    fmt.Print(current.Key," ")
    if current.Rchild != nil { inorder(current.Rchild) }
}

func BFSPrinting(b *avlNode) {
    if b == nil { return }
    q := make([]*avlNode,0,0)
    q = append(q,b)
    for len(q) != 0 {
        front := q[0]
        q = q[1:]
        fmt.Print(front.Key," ")
        if front.Lchild != nil { q = append(q,front.Lchild) }
        if front.Rchild != nil { q = append(q,front.Rchild) }
    }
    fmt.Println()
}

func main() {
	var root *avlNode
	keys := []int{2, 6, 1, 3, 5, 7, 16, 15, 14, 13, 12, 11, 8, 9, 10}
	for _, key := range keys {
		root = insert(root, key)
	}
	
	fmt.Print("Insert : 2 6 1 3 5 7 16 15 14 13 12 11 8 9 10")
	fmt.Print("Preorder: ")
    Preorder(root)
    fmt.Print("Inorder: ")
    Inorder(root)
    fmt.Print("BFS: ")
    BFSPrinting(root)

	fmt.Println()
    fmt.Println("Delete 1, 3, 5, 7")
    Delete(root, 1)
    Delete(root, 3)
    Delete(root, 5)
    Delete(root, 7)

    fmt.Println()
    fmt.Print("Preorder: ")
    Preorder(root)
    fmt.Print("Inorder: ")
    Inorder(root)
    fmt.Print("BFS: ")
    BFSPrinting(root)

    fmt.Println()
    for i := 1; i <= 20; i++ {
        fmt.Printf("Searching for %d: ",i)
        if Search(root, i) { fmt.Println("Found") } else { fmt.Println("Not found") }
    }

}
