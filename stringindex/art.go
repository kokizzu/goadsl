package stringindex

import "strings"

type artNode[V any] interface{ isARTNode() }

type artLeaf[V any] struct {
	key   string
	value V
}

type artHeader[V any] struct {
	prefix   string
	terminal *artLeaf[V]
	count    int
}

type artInner[V any] interface {
	artNode[V]
	headerPtr() *artHeader[V]
	child(byte) artNode[V]
	putChild(byte, artNode[V]) artInner[V]
	removeChild(byte) artInner[V]
	eachChild(func(byte, artNode[V]))
}

type artNode4[V any] struct {
	header   artHeader[V]
	keys     [4]byte
	children [4]artNode[V]
}

type artNode16[V any] struct {
	header   artHeader[V]
	keys     [16]byte
	children [16]artNode[V]
}

type artNode48[V any] struct {
	header   artHeader[V]
	index    [256]uint8
	children [48]artNode[V]
}

type artNode256[V any] struct {
	header   artHeader[V]
	children [256]artNode[V]
}

func (*artLeaf[V]) isARTNode()   {}
func (*artNode4[V]) isARTNode()  {}
func (*artNode16[V]) isARTNode() {}
func (*artNode48[V]) isARTNode() {}
func (*artNode256[V]) isARTNode() {}

// ART is an Adaptive Radix Tree for arbitrary byte strings. Compressed paths
// keep shared key prefixes compact, while inner nodes grow through 4, 16, 48,
// and 256 child representations. Prefix, range, and entry results use
// byte-lexicographic order.
type ART[V any] struct {
	root artNode[V]
	size int
}

// Len returns the number of stored keys.
func (tree *ART[V]) Len() int { return tree.size }

// Set inserts or replaces a key and reports whether an existing key changed.
func (tree *ART[V]) Set(key string, value V) (replaced bool) {
	if tree.root == nil {
		tree.root = &artLeaf[V]{key: strings.Clone(key), value: value}
		tree.size++
		return false
	}
	tree.root, replaced = artInsert(tree.root, key, value, 0)
	if !replaced {
		tree.size++
	}
	return replaced
}

// Get returns the value for key and whether key is present.
func (tree *ART[V]) Get(key string) (V, bool) {
	var node = tree.root
	depth := 0
	for node != nil {
		if leaf, ok := node.(*artLeaf[V]); ok {
			if leaf.key == key {
				return leaf.value, true
			}
			break
		}
		inner := node.(artInner[V])
		prefix := inner.headerPtr().prefix
		if !artPrefixMatches(key, depth, prefix) {
			break
		}
		depth += len(prefix)
		if depth == len(key) {
			if terminal := inner.headerPtr().terminal; terminal != nil {
				return terminal.value, true
			}
			break
		}
		node = inner.child(key[depth])
		depth++
	}
	var zero V
	return zero, false
}

// Delete removes key and reports whether it existed.
func (tree *ART[V]) Delete(key string) bool {
	root, removed := artDelete[V](tree.root, key, 0)
	if !removed {
		return false
	}
	tree.root = root
	tree.size--
	return true
}

// Prefix returns all keys beginning with prefix in byte-lexicographic order.
func (tree *ART[V]) Prefix(prefix string) []Entry[V] {
	node, ok := artPrefixSubtree[V](tree.root, prefix, 0)
	if !ok {
		return nil
	}
	entries := make([]Entry[V], 0)
	artCollectEntries(node, &entries)
	return entries
}

// PrefixCount counts keys below prefix without allocating entry results.
func (tree *ART[V]) PrefixCount(prefix string) int {
	node, ok := artPrefixSubtree[V](tree.root, prefix, 0)
	if !ok {
		return 0
	}
	return artCount[V](node)
}

// Range returns entries in the half-open byte-lexicographic interval
// [lower, upper). Compressed prefixes that cannot intersect the interval are
// pruned during traversal.
func (tree *ART[V]) Range(lower, upper string) []Entry[V] {
	if tree.root == nil || lower >= upper {
		return nil
	}
	entries := make([]Entry[V], 0)
	artCollectRange(tree.root, "", lower, upper, &entries)
	return entries
}

// Entries returns all stored entries in byte-lexicographic order.
func (tree *ART[V]) Entries() []Entry[V] {
	entries := make([]Entry[V], 0, tree.size)
	artCollectEntries(tree.root, &entries)
	return entries
}

func artInsert[V any](node artNode[V], key string, value V, depth int) (artNode[V], bool) {
	if leaf, ok := node.(*artLeaf[V]); ok {
		if leaf.key == key {
			leaf.value = value
			return leaf, true
		}
		common := artCommonPrefix(key, depth, leaf.key, depth)
		parent := &artNode4[V]{header: artHeader[V]{prefix: strings.Clone(key[depth : depth+common])}}
		oldAt, newAt := depth+common, depth+common
		if oldAt == len(leaf.key) {
			parent.header.terminal = leaf
		} else {
			parent = artNode4Put(parent, leaf.key[oldAt], leaf)
		}
		newLeaf := &artLeaf[V]{key: strings.Clone(key), value: value}
		if newAt == len(key) {
			parent.header.terminal = newLeaf
		} else {
			parent = artNode4Put(parent, key[newAt], newLeaf)
		}
		return parent, false
	}

	inner := node.(artInner[V])
	header := inner.headerPtr()
	common := artCommonPrefix(key, depth, header.prefix, 0)
	if common < len(header.prefix) {
		parent := &artNode4[V]{header: artHeader[V]{prefix: strings.Clone(header.prefix[:common])}}
		oldEdge := header.prefix[common]
		header.prefix = strings.Clone(header.prefix[common+1:])
		parent = artNode4Put(parent, oldEdge, inner)
		newAt := depth + common
		newLeaf := &artLeaf[V]{key: strings.Clone(key), value: value}
		if newAt == len(key) {
			parent.header.terminal = newLeaf
		} else {
			parent = artNode4Put(parent, key[newAt], newLeaf)
		}
		return parent, false
	}

	depth += len(header.prefix)
	if depth == len(key) {
		if header.terminal != nil {
			header.terminal.value = value
			return inner, true
		}
		header.terminal = &artLeaf[V]{key: strings.Clone(key), value: value}
		return inner, false
	}
	edge := key[depth]
	child := inner.child(edge)
	if child == nil {
		inner = inner.putChild(edge, &artLeaf[V]{key: strings.Clone(key), value: value})
		return inner, false
	}
	child, replaced := artInsert(child, key, value, depth+1)
	inner = inner.putChild(edge, child)
	return inner, replaced
}

func artNode4Put[V any](node *artNode4[V], edge byte, child artNode[V]) *artNode4[V] {
	return node.putChild(edge, child).(*artNode4[V])
}

func artDelete[V any](node artNode[V], key string, depth int) (artNode[V], bool) {
	if node == nil {
		return nil, false
	}
	if leaf, ok := node.(*artLeaf[V]); ok {
		if leaf.key != key {
			return node, false
		}
		var zero V
		leaf.value = zero
		return nil, true
	}
	inner := node.(artInner[V])
	header := inner.headerPtr()
	if !artPrefixMatches(key, depth, header.prefix) {
		return node, false
	}
	depth += len(header.prefix)
	if depth == len(key) {
		if header.terminal == nil {
			return node, false
		}
		var zero V
		header.terminal.value = zero
		header.terminal = nil
	} else {
		edge := key[depth]
		child := inner.child(edge)
		if child == nil {
			return node, false
		}
		updated, removed := artDelete[V](child, key, depth+1)
		if !removed {
			return node, false
		}
		if updated == nil {
			inner = inner.removeChild(edge)
		} else {
			inner = inner.putChild(edge, updated)
		}
	}

	header = inner.headerPtr()
	if header.count == 0 {
		if header.terminal != nil {
			return header.terminal, true
		}
		return nil, true
	}
	if header.count == 1 && header.terminal == nil {
		var onlyEdge byte
		var onlyChild artNode[V]
		inner.eachChild(func(edge byte, child artNode[V]) {
			onlyEdge, onlyChild = edge, child
		})
		if childInner, ok := onlyChild.(artInner[V]); ok {
			childHeader := childInner.headerPtr()
			childHeader.prefix = strings.Clone(header.prefix + string([]byte{onlyEdge}) + childHeader.prefix)
			return childInner, true
		}
		return onlyChild, true
	}
	return inner, true
}

func artPrefixSubtree[V any](node artNode[V], prefix string, depth int) (artNode[V], bool) {
	if node == nil {
		return nil, false
	}
	if leaf, ok := node.(*artLeaf[V]); ok {
		return node, strings.HasPrefix(leaf.key, prefix)
	}
	inner := node.(artInner[V])
	remaining := len(prefix) - depth
	matched := artCommonPrefix(prefix, depth, inner.headerPtr().prefix, 0)
	limit := remaining
	if len(inner.headerPtr().prefix) < limit {
		limit = len(inner.headerPtr().prefix)
	}
	if matched < limit {
		return nil, false
	}
	if remaining <= len(inner.headerPtr().prefix) {
		return node, true
	}
	depth += len(inner.headerPtr().prefix)
	if depth == len(prefix) {
		return node, true
	}
	child := inner.child(prefix[depth])
	return artPrefixSubtree[V](child, prefix, depth+1)
}

func artCollectEntries[V any](node artNode[V], entries *[]Entry[V]) {
	if node == nil {
		return
	}
	if leaf, ok := node.(*artLeaf[V]); ok {
		*entries = append(*entries, Entry[V]{Key: leaf.key, Value: leaf.value})
		return
	}
	inner := node.(artInner[V])
	if terminal := inner.headerPtr().terminal; terminal != nil {
		*entries = append(*entries, Entry[V]{Key: terminal.key, Value: terminal.value})
	}
	inner.eachChild(func(_ byte, child artNode[V]) { artCollectEntries(child, entries) })
}

func artCollectRange[V any](node artNode[V], path, lower, upper string, entries *[]Entry[V]) {
	if node == nil || !artRangeMayContain(path, lower, upper) {
		return
	}
	if leaf, ok := node.(*artLeaf[V]); ok {
		if leaf.key >= lower && leaf.key < upper {
			*entries = append(*entries, Entry[V]{Key: leaf.key, Value: leaf.value})
		}
		return
	}
	inner := node.(artInner[V])
	path += inner.headerPtr().prefix
	if !artRangeMayContain(path, lower, upper) {
		return
	}
	if terminal := inner.headerPtr().terminal; terminal != nil && terminal.key >= lower && terminal.key < upper {
		*entries = append(*entries, Entry[V]{Key: terminal.key, Value: terminal.value})
	}
	inner.eachChild(func(edge byte, child artNode[V]) {
		artCollectRange(child, path+string([]byte{edge}), lower, upper, entries)
	})
}

func artRangeMayContain(prefix, lower, upper string) bool {
	if prefix >= upper {
		return false
	}
	return prefix >= lower || strings.HasPrefix(lower, prefix)
}

func artCount[V any](node artNode[V]) int {
	if node == nil {
		return 0
	}
	if _, ok := node.(*artLeaf[V]); ok {
		return 1
	}
	inner := node.(artInner[V])
	count := 0
	if inner.headerPtr().terminal != nil {
		count++
	}
	inner.eachChild(func(_ byte, child artNode[V]) { count += artCount[V](child) })
	return count
}

func artPrefixMatches(key string, depth int, prefix string) bool {
	return len(key)-depth >= len(prefix) && key[depth:depth+len(prefix)] == prefix
}

func artCommonPrefix(a string, aStart int, b string, bStart int) int {
	limit := len(a) - aStart
	if other := len(b) - bStart; other < limit {
		limit = other
	}
	i := 0
	for i < limit && a[aStart+i] == b[bStart+i] {
		i++
	}
	return i
}

func artFreshHeader[V any](source artHeader[V]) artHeader[V] {
	return artHeader[V]{prefix: source.prefix, terminal: source.terminal}
}

func (node *artNode4[V]) headerPtr() *artHeader[V] { return &node.header }
func (node *artNode16[V]) headerPtr() *artHeader[V] { return &node.header }
func (node *artNode48[V]) headerPtr() *artHeader[V] { return &node.header }
func (node *artNode256[V]) headerPtr() *artHeader[V] { return &node.header }

func (node *artNode4[V]) child(edge byte) artNode[V] {
	for i := 0; i < node.header.count; i++ {
		if node.keys[i] == edge {
			return node.children[i]
		}
	}
	return nil
}

func (node *artNode4[V]) putChild(edge byte, child artNode[V]) artInner[V] {
	for i := 0; i < node.header.count; i++ {
		if node.keys[i] == edge {
			node.children[i] = child
			return node
		}
	}
	if node.header.count == len(node.keys) {
		larger := &artNode16[V]{header: artFreshHeader(node.header)}
		node.eachChild(func(key byte, value artNode[V]) { larger = larger.putChild(key, value).(*artNode16[V]) })
		return larger.putChild(edge, child)
	}
	index := 0
	for index < node.header.count && node.keys[index] < edge {
		index++
	}
	for i := node.header.count; i > index; i-- {
		node.keys[i] = node.keys[i-1]
		node.children[i] = node.children[i-1]
	}
	node.keys[index], node.children[index] = edge, child
	node.header.count++
	return node
}

func (node *artNode4[V]) removeChild(edge byte) artInner[V] {
	for index := 0; index < node.header.count; index++ {
		if node.keys[index] != edge {
			continue
		}
		for i := index; i < node.header.count-1; i++ {
			node.keys[i], node.children[i] = node.keys[i+1], node.children[i+1]
		}
		node.header.count--
		node.children[node.header.count] = nil
		return node
	}
	return node
}

func (node *artNode4[V]) eachChild(visit func(byte, artNode[V])) {
	for i := 0; i < node.header.count; i++ {
		visit(node.keys[i], node.children[i])
	}
}

func (node *artNode16[V]) child(edge byte) artNode[V] {
	for i := 0; i < node.header.count; i++ {
		if node.keys[i] == edge {
			return node.children[i]
		}
	}
	return nil
}

func (node *artNode16[V]) putChild(edge byte, child artNode[V]) artInner[V] {
	for i := 0; i < node.header.count; i++ {
		if node.keys[i] == edge {
			node.children[i] = child
			return node
		}
	}
	if node.header.count == len(node.keys) {
		larger := &artNode48[V]{header: artFreshHeader(node.header)}
		node.eachChild(func(key byte, value artNode[V]) { larger = larger.putChild(key, value).(*artNode48[V]) })
		return larger.putChild(edge, child)
	}
	index := 0
	for index < node.header.count && node.keys[index] < edge {
		index++
	}
	for i := node.header.count; i > index; i-- {
		node.keys[i] = node.keys[i-1]
		node.children[i] = node.children[i-1]
	}
	node.keys[index], node.children[index] = edge, child
	node.header.count++
	return node
}

func (node *artNode16[V]) removeChild(edge byte) artInner[V] {
	for index := 0; index < node.header.count; index++ {
		if node.keys[index] != edge {
			continue
		}
		for i := index; i < node.header.count-1; i++ {
			node.keys[i], node.children[i] = node.keys[i+1], node.children[i+1]
		}
		node.header.count--
		node.children[node.header.count] = nil
		if node.header.count <= 4 {
			smaller := &artNode4[V]{header: artFreshHeader(node.header)}
			node.eachChild(func(key byte, value artNode[V]) { smaller = smaller.putChild(key, value).(*artNode4[V]) })
			return smaller
		}
		return node
	}
	return node
}

func (node *artNode16[V]) eachChild(visit func(byte, artNode[V])) {
	for i := 0; i < node.header.count; i++ {
		visit(node.keys[i], node.children[i])
	}
}

func (node *artNode48[V]) child(edge byte) artNode[V] {
	index := node.index[edge]
	if index == 0 {
		return nil
	}
	return node.children[index-1]
}

func (node *artNode48[V]) putChild(edge byte, child artNode[V]) artInner[V] {
	if index := node.index[edge]; index != 0 {
		node.children[index-1] = child
		return node
	}
	if node.header.count == len(node.children) {
		larger := &artNode256[V]{header: artFreshHeader(node.header)}
		node.eachChild(func(key byte, value artNode[V]) { larger = larger.putChild(key, value).(*artNode256[V]) })
		return larger.putChild(edge, child)
	}
	node.children[node.header.count] = child
	node.index[edge] = uint8(node.header.count + 1)
	node.header.count++
	return node
}

func (node *artNode48[V]) removeChild(edge byte) artInner[V] {
	index := node.index[edge]
	if index == 0 {
		return node
	}
	slot := int(index - 1)
	node.index[edge] = 0
	for key := range node.index {
		if node.index[key] > uint8(slot+1) {
			node.index[key]--
		}
	}
	for i := slot; i < node.header.count-1; i++ {
		node.children[i] = node.children[i+1]
	}
	node.header.count--
	node.children[node.header.count] = nil
	if node.header.count <= 16 {
		smaller := &artNode16[V]{header: artFreshHeader(node.header)}
		node.eachChild(func(key byte, value artNode[V]) { smaller = smaller.putChild(key, value).(*artNode16[V]) })
		return smaller
	}
	return node
}

func (node *artNode48[V]) eachChild(visit func(byte, artNode[V])) {
	for key, index := range node.index {
		if index != 0 {
			visit(byte(key), node.children[index-1])
		}
	}
}

func (node *artNode256[V]) child(edge byte) artNode[V] { return node.children[edge] }

func (node *artNode256[V]) putChild(edge byte, child artNode[V]) artInner[V] {
	if node.children[edge] == nil {
		node.header.count++
	}
	node.children[edge] = child
	return node
}

func (node *artNode256[V]) removeChild(edge byte) artInner[V] {
	if node.children[edge] == nil {
		return node
	}
	node.children[edge] = nil
	node.header.count--
	if node.header.count <= 48 {
		smaller := &artNode48[V]{header: artFreshHeader(node.header)}
		node.eachChild(func(key byte, value artNode[V]) { smaller = smaller.putChild(key, value).(*artNode48[V]) })
		return smaller
	}
	return node
}

func (node *artNode256[V]) eachChild(visit func(byte, artNode[V])) {
	for key, child := range node.children {
		if child != nil {
			visit(byte(key), child)
		}
	}
}
