package stringindex

import (
	"errors"
)

// SuffixAutomaton indexes all byte substrings of a text. Its transition lists
// are sparse, so storage is linear in text length for the fixed byte alphabet.
type SuffixAutomaton struct {
	text        []byte
	states      []suffixAutomatonState
	transitions []suffixAutomatonTransition
}

type suffixAutomatonState struct {
	length          int
	link            int
	firstPosition   int
	firstTransition int
}

type suffixAutomatonTransition struct {
	symbol byte
	target int
	next   int
}

var ErrSuffixAutomatonCountOverflow = errors.New("stringindex: distinct substring count exceeds uint64")

// NewSuffixAutomaton copies text and builds its suffix automaton online.
// A text of n bytes has at most 2n states and 3n transitions. Transition lookup
// scans a state's sparse byte edges, taking at most 256 comparisons.
func NewSuffixAutomaton(text []byte) *SuffixAutomaton {
	stateCapacity := len(text)
	if stateCapacity <= int(^uint(0)>>1)/2 {
		stateCapacity *= 2
	}
	index := &SuffixAutomaton{
		text:   append([]byte(nil), text...),
		states: make([]suffixAutomatonState, 1, stateCapacity+1),
	}
	index.states[0] = suffixAutomatonState{link: -1, firstPosition: -1, firstTransition: -1}
	last := 0
	for position, symbol := range index.text {
		last = index.extend(last, symbol, position)
	}
	return index
}

// Len returns the number of indexed bytes.
func (index *SuffixAutomaton) Len() int {
	if index == nil {
		return 0
	}
	return len(index.text)
}

// Contains reports whether pattern occurs as a contiguous byte substring. The
// empty pattern is contained in every non-nil automaton.
func (index *SuffixAutomaton) Contains(pattern []byte) bool {
	if index == nil {
		return false
	}
	state := 0
	for _, symbol := range pattern {
		state = index.transition(state, symbol)
		if state < 0 {
			return false
		}
	}
	return true
}

// DistinctSubstrings returns the number of distinct non-empty byte substrings.
// It reports ErrSuffixAutomatonCountOverflow if the result cannot fit uint64.
func (index *SuffixAutomaton) DistinctSubstrings() (uint64, error) {
	if index == nil {
		return 0, nil
	}
	var total uint64
	for state := 1; state < len(index.states); state++ {
		contribution := uint64(index.states[state].length - index.states[index.states[state].link].length)
		if contribution > ^uint64(0)-total {
			return 0, ErrSuffixAutomatonCountOverflow
		}
		total += contribution
	}
	return total, nil
}

// LongestCommonSubstring returns the length and byte offsets of one longest
// common substring in the indexed text and query. If there is no non-empty
// common substring, both offsets are -1 and the length is zero.
func (index *SuffixAutomaton) LongestCommonSubstring(query []byte) (length, textStart, queryStart int) {
	if index == nil {
		return 0, -1, -1
	}
	state, matched := 0, 0
	bestLength, bestTextStart, bestQueryStart := 0, -1, -1
	for position, symbol := range query {
		next := index.transition(state, symbol)
		for state != 0 && next < 0 {
			state = index.states[state].link
			matched = index.states[state].length
			next = index.transition(state, symbol)
		}
		if next < 0 {
			state = 0
			matched = 0
			continue
		}
		state = next
		matched++
		if matched > bestLength {
			bestLength = matched
			bestTextStart = index.states[state].firstPosition - matched + 1
			bestQueryStart = position - matched + 1
		}
	}
	return bestLength, bestTextStart, bestQueryStart
}

func (index *SuffixAutomaton) extend(last int, symbol byte, position int) int {
	current := len(index.states)
	index.states = append(index.states, suffixAutomatonState{
		length:          index.states[last].length + 1,
		link:            0,
		firstPosition:   position,
		firstTransition: -1,
	})
	p := last
	for p >= 0 && index.transition(p, symbol) < 0 {
		index.setTransition(p, symbol, current)
		p = index.states[p].link
	}
	if p < 0 {
		index.states[current].link = 0
		return current
	}
	q := index.transition(p, symbol)
	if index.states[p].length+1 == index.states[q].length {
		index.states[current].link = q
		return current
	}
	clone := len(index.states)
	index.states = append(index.states, suffixAutomatonState{
		length:          index.states[p].length + 1,
		link:            index.states[q].link,
		firstPosition:   index.states[q].firstPosition,
		firstTransition: -1,
	})
	for edge := index.states[q].firstTransition; edge >= 0; {
		transition := index.transitions[edge]
		index.setTransition(clone, transition.symbol, transition.target)
		edge = transition.next
	}
	for p >= 0 && index.transition(p, symbol) == q {
		index.setTransition(p, symbol, clone)
		p = index.states[p].link
	}
	index.states[q].link = clone
	index.states[current].link = clone
	return current
}

func (index *SuffixAutomaton) transition(state int, symbol byte) int {
	for edge := index.states[state].firstTransition; edge >= 0; edge = index.transitions[edge].next {
		if index.transitions[edge].symbol == symbol {
			return index.transitions[edge].target
		}
	}
	return -1
}

func (index *SuffixAutomaton) setTransition(state int, symbol byte, target int) {
	for edge := index.states[state].firstTransition; edge >= 0; edge = index.transitions[edge].next {
		if index.transitions[edge].symbol == symbol {
			index.transitions[edge].target = target
			return
		}
	}
	index.transitions = append(index.transitions, suffixAutomatonTransition{
		symbol: symbol,
		target: target,
		next:   index.states[state].firstTransition,
	})
	index.states[state].firstTransition = len(index.transitions) - 1
}
