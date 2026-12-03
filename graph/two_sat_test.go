package graph

import (
	"errors"
	"math/rand"
	"testing"
)

func TestSolve2SATAssignments(t *testing.T) {
	clauses := []SATClause{{A: 1, B: 2}, {A: -1, B: 2}}
	assignment, satisfiable, err := Solve2SAT(2, clauses)
	if err != nil || !satisfiable || len(assignment) != 2 || !assignment[1] {
		t.Fatalf("Solve2SAT() = %v, %v, %v; want a satisfying assignment with variable 2 true", assignment, satisfiable, err)
	}
	for _, clause := range clauses {
		if !satClauseSatisfied(clause, assignment) {
			t.Fatalf("assignment %v does not satisfy %+v", assignment, clause)
		}
	}

	assignment, satisfiable, err = Solve2SAT(1, []SATClause{{A: 1, B: 1}, {A: -1, B: -1}})
	if err != nil || satisfiable || assignment != nil {
		t.Fatalf("contradictory unit clauses = %v, %v, %v; want nil, false, nil", assignment, satisfiable, err)
	}
	assignment, satisfiable, err = Solve2SAT(0, nil)
	if err != nil || !satisfiable || assignment == nil || len(assignment) != 0 {
		t.Fatalf("empty formula = %#v, %v, %v; want an empty satisfying assignment", assignment, satisfiable, err)
	}
	assignment, satisfiable, err = Solve2SAT(3, nil)
	if err != nil || !satisfiable || len(assignment) != 3 {
		t.Fatalf("unconstrained formula = %v, %v, %v", assignment, satisfiable, err)
	}
}

func TestSolve2SATAgainstExhaustiveAssignments(t *testing.T) {
	rng := rand.New(rand.NewSource(19790315))
	for trial := 0; trial < 500; trial++ {
		variableCount := 1 + rng.Intn(6)
		clauses := make([]SATClause, rng.Intn(15))
		for index := range clauses {
			literal := func() int {
				variable := rng.Intn(variableCount) + 1
				if rng.Intn(2) == 0 {
					return -variable
				}
				return variable
			}
			clauses[index] = SATClause{A: literal(), B: literal()}
		}

		wantSatisfiable := brute2SATSatisfiable(variableCount, clauses)
		gotAssignment, gotSatisfiable, err := Solve2SAT(variableCount, clauses)
		if err != nil || gotSatisfiable != wantSatisfiable {
			t.Fatalf("trial %d: Solve2SAT() = %v, %v, %v; brute satisfiable=%v; clauses=%v", trial, gotAssignment, gotSatisfiable, err, wantSatisfiable, clauses)
		}
		if !gotSatisfiable {
			if gotAssignment != nil {
				t.Fatalf("trial %d: unsatisfiable formula returned assignment %v", trial, gotAssignment)
			}
			continue
		}
		if len(gotAssignment) != variableCount || !satisfies2SAT(clauses, gotAssignment) {
			t.Fatalf("trial %d: invalid assignment %v for clauses %v", trial, gotAssignment, clauses)
		}
	}
}

func TestSolve2SATValidation(t *testing.T) {
	if assignment, satisfiable, err := Solve2SAT(-1, nil); !errors.Is(err, ErrInvalidSATVariableCount) || assignment != nil || satisfiable {
		t.Fatalf("negative variable count = %v, %v, %v", assignment, satisfiable, err)
	}
	if assignment, satisfiable, err := Solve2SAT(int(^uint(0)>>1), nil); !errors.Is(err, ErrInvalidSATVariableCount) || assignment != nil || satisfiable {
		t.Fatalf("unrepresentable variable count = %v, %v, %v", assignment, satisfiable, err)
	}
	for _, clause := range []SATClause{{A: 0, B: 1}, {A: -2, B: 1}, {A: 1, B: 2}, {A: -int(^uint(0)>>1) - 1, B: 1}} {
		if assignment, satisfiable, err := Solve2SAT(1, []SATClause{clause}); !errors.Is(err, ErrInvalidSATLiteral) || assignment != nil || satisfiable {
			t.Fatalf("invalid clause %+v = %v, %v, %v", clause, assignment, satisfiable, err)
		}
	}
}

func satClauseSatisfied(clause SATClause, assignment []bool) bool {
	return satLiteralSatisfied(clause.A, assignment) || satLiteralSatisfied(clause.B, assignment)
}

func satLiteralSatisfied(literal int, assignment []bool) bool {
	value := assignment[absSATLiteral(literal)-1]
	if literal < 0 {
		return !value
	}
	return value
}

func absSATLiteral(literal int) int {
	if literal < 0 {
		return -literal
	}
	return literal
}

func satisfies2SAT(clauses []SATClause, assignment []bool) bool {
	for _, clause := range clauses {
		if !satClauseSatisfied(clause, assignment) {
			return false
		}
	}
	return true
}

func brute2SATSatisfiable(variableCount int, clauses []SATClause) bool {
	for mask := 0; mask < 1<<variableCount; mask++ {
		assignment := make([]bool, variableCount)
		for variable := range assignment {
			assignment[variable] = mask&(1<<variable) != 0
		}
		if satisfies2SAT(clauses, assignment) {
			return true
		}
	}
	return false
}
