package graph

import "errors"

// ErrInvalidSATVariableCount is returned when the variable count is negative
// or cannot be represented as two literal vertices per variable.
var ErrInvalidSATVariableCount = errors.New("graph: invalid 2-SAT variable count")

// ErrInvalidSATLiteral is returned when a clause contains literal zero or
// refers to a variable outside the formula.
var ErrInvalidSATLiteral = errors.New("graph: invalid 2-SAT literal")

// SATClause is a disjunction of two signed, one-based variable IDs. A positive
// ID is the variable; a negative ID is its negation. Repeating a literal
// encodes a unit clause, such as {A: 2, B: 2} for variable 2.
type SATClause struct {
	A int
	B int
}

// Solve2SAT returns one satisfying assignment for a formula of two-literal
// clauses. The returned assignment is indexed by zero-based variable number.
// A satisfiable result has a non-nil assignment; an unsatisfiable result has
// no assignment and no error. Invalid variable counts and literals are errors.
// The implication graph and assignment are built in O(V+C) time and space,
// where V is the variable count and C is the clause count.
func Solve2SAT(variableCount int, clauses []SATClause) (assignment []bool, satisfiable bool, err error) {
	if variableCount < 0 || variableCount > int(^uint(0)>>1)/2 {
		return nil, false, ErrInvalidSATVariableCount
	}
	for _, clause := range clauses {
		if clause.A == 0 || clause.A > variableCount || clause.A < -variableCount ||
			clause.B == 0 || clause.B > variableCount || clause.B < -variableCount {
			return nil, false, ErrInvalidSATLiteral
		}
	}

	adjacency := make([][]int, 2*variableCount)
	for _, clause := range clauses {
		a := satLiteralNode(clause.A)
		b := satLiteralNode(clause.B)
		adjacency[a^1] = append(adjacency[a^1], b)
		adjacency[b^1] = append(adjacency[b^1], a)
	}
	componentIDs, _, err := StronglyConnectedComponents(adjacency)
	if err != nil {
		return nil, false, err
	}

	assignment = make([]bool, variableCount)
	for variable := 0; variable < variableCount; variable++ {
		positive, negative := 2*variable, 2*variable+1
		if componentIDs[positive] == componentIDs[negative] {
			return nil, false, nil
		}
		// Tarjan emits sink components first; choose the literal whose
		// component appears earlier as true.
		assignment[variable] = componentIDs[positive] < componentIDs[negative]
	}
	return assignment, true, nil
}

func satLiteralNode(literal int) int {
	variable := literal
	if variable < 0 {
		variable = -variable
	}
	node := 2 * (variable - 1)
	if literal < 0 {
		node++
	}
	return node
}
