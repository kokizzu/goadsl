package stringindex

import "errors"

// ErrAhoEmptyPattern is returned when a pattern set contains an empty string.
var ErrAhoEmptyPattern = errors.New("stringindex: Aho-Corasick patterns must not be empty")

// AhoPattern associates a byte string with a caller-defined value.
type AhoPattern[V any] struct {
	Text  string
	Value V
}

// AhoMatch is one occurrence returned by AhoCorasick.FindAll. Start is
// inclusive and End is exclusive; both are byte offsets in the input text.
type AhoMatch[V any] struct {
	PatternID int
	Pattern   string
	Value     V
	Start     int
	End       int
}

type ahoNode struct {
	next       map[byte]int
	fail       int
	outputs    []int
	outputLink int
}

// AhoCorasick finds all occurrences of a fixed set of byte-string patterns.
// The automaton supports overlapping matches and preserves duplicate patterns
// as separate input IDs. Build it once, then reuse it for any number of scans.
type AhoCorasick[V any] struct {
	patterns []AhoPattern[V]
	nodes    []ahoNode
}

// NewAhoCorasick builds an automaton for patterns. Empty patterns are rejected
// because they would match at every boundary in the input.
func NewAhoCorasick[V any](patterns []AhoPattern[V]) (*AhoCorasick[V], error) {
	for _, pattern := range patterns {
		if pattern.Text == "" {
			return nil, ErrAhoEmptyPattern
		}
	}

	automaton := &AhoCorasick[V]{
		patterns: append([]AhoPattern[V](nil), patterns...),
		nodes:    []ahoNode{{outputLink: -1}},
	}
	for patternID, pattern := range automaton.patterns {
		state := 0
		for i := 0; i < len(pattern.Text); i++ {
			b := pattern.Text[i]
			next, ok := automaton.nodes[state].next[b]
			if !ok {
				next = len(automaton.nodes)
				automaton.nodes = append(automaton.nodes, ahoNode{outputLink: -1})
				if automaton.nodes[state].next == nil {
					automaton.nodes[state].next = make(map[byte]int)
				}
				automaton.nodes[state].next[b] = next
			}
			state = next
		}
		automaton.nodes[state].outputs = append(automaton.nodes[state].outputs, patternID)
	}

	queue := make([]int, 0, len(automaton.nodes))
	for _, child := range automaton.nodes[0].next {
		automaton.nodes[child].fail = 0
		automaton.nodes[child].outputLink = -1
		queue = append(queue, child)
	}
	for head := 0; head < len(queue); head++ {
		state := queue[head]
		for b, child := range automaton.nodes[state].next {
			fallback := automaton.nodes[state].fail
			next, ok := automaton.nodes[fallback].next[b]
			for fallback != 0 && !ok {
				fallback = automaton.nodes[fallback].fail
				next, ok = automaton.nodes[fallback].next[b]
			}
			if ok {
				automaton.nodes[child].fail = next
			} else {
				automaton.nodes[child].fail = 0
			}

			failure := automaton.nodes[child].fail
			if len(automaton.nodes[failure].outputs) != 0 {
				automaton.nodes[child].outputLink = failure
			} else {
				automaton.nodes[child].outputLink = automaton.nodes[failure].outputLink
			}
			queue = append(queue, child)
		}
	}
	return automaton, nil
}

// FindAll returns every pattern occurrence in text. Matches are ordered by
// ending position; matches ending together are ordered longest first, with
// duplicate patterns in their input order. Work is O(len(text) + matches)
// after construction, with byte transitions and failure links.
func (automaton *AhoCorasick[V]) FindAll(text string) []AhoMatch[V] {
	if automaton == nil || len(automaton.nodes) == 0 || len(text) == 0 {
		return nil
	}

	matches := make([]AhoMatch[V], 0)
	state := 0
	for position := 0; position < len(text); position++ {
		b := text[position]
		next, ok := automaton.nodes[state].next[b]
		for state != 0 && !ok {
			state = automaton.nodes[state].fail
			next, ok = automaton.nodes[state].next[b]
		}
		if ok {
			state = next
		}

		for outputState := state; outputState >= 0; outputState = automaton.nodes[outputState].outputLink {
			for _, patternID := range automaton.nodes[outputState].outputs {
				pattern := automaton.patterns[patternID]
				end := position + 1
				matches = append(matches, AhoMatch[V]{
					PatternID: patternID,
					Pattern:   pattern.Text,
					Value:     pattern.Value,
					Start:     end - len(pattern.Text),
					End:       end,
				})
			}
		}
	}
	return matches
}
