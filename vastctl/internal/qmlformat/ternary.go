package qmlformat

import (
	"fmt"
	"slices"
	"strings"
	"unicode/utf8"

	"github.com/myamusashi/vast-shell/vastctl/internal/qmlformat/parser"
)

// Suggestion describes a long ternary expression with a suggested rewrite.
type Suggestion struct {
	Line    int
	Column  int
	Length  int
	Message string
	Code    string
}

type ternaryBranch struct {
	condition string
	whenTrue  string
	whenFalse string
}

// CollectTernarySuggestions finds outermost ternary expressions exceeding maxLine columns.
func CollectTernarySuggestions(source string, file *parser.File, maxLine int) []Suggestion {
	starts := parser.LineStarts(source)
	ternaries := parser.CollectTernaries(file)

	var suggestions []Suggestion
	for _, t := range ternaries {
		if s, ok := suggestionForTernary(t, source, starts, maxLine); ok {
			suggestions = append(suggestions, s)
		}
	}

	slices.SortStableFunc(suggestions, func(a, b Suggestion) int {
		if a.Line != b.Line {
			if a.Line < b.Line {
				return -1
			}
			return 1
		}
		if a.Column < b.Column {
			return -1
		}
		if a.Column > b.Column {
			return 1
		}
		return 0
	})
	return suggestions
}

func suggestionForTernary(t *parser.TernaryExpr, source string, starts []int, maxLine int) (Suggestion, bool) {
	length := firstLineRuneLength(source, t.Start)
	if length <= maxLine {
		return Suggestion{}, false
	}

	branches := flattenTernary(t, source)
	if len(branches) == 0 {
		return Suggestion{}, false
	}

	row, col := parser.PositionOf(t.Start, starts)
	branchSuffix := "es"
	if len(branches) == 1 {
		branchSuffix = ""
	}

	advice := "extract a helper function; a binding has to stay an expression"
	code := ""
	if t.InStatementBlock {
		advice = "an if/else chain reads better here"
		code = statementShape(branches)
	} else {
		code = helperShape(branches, helperNameForOwner(t.OwnerName))
	}

	return Suggestion{
		Line:    row + 1,
		Column:  col + 1,
		Length:  length,
		Message: fmt.Sprintf("long ternary (%d columns, %d branch%s); %s", length, len(branches), branchSuffix, advice),
		Code:    code,
	}, true
}

func flattenTernary(t *parser.TernaryExpr, source string) []ternaryBranch {
	var branches []ternaryBranch
	cur := t
	for cur != nil {
		if cur.CondSpan.Start < 0 || cur.CondSpan.End > len(source) ||
			cur.TrueSpan.Start < 0 || cur.TrueSpan.End > len(source) ||
			cur.FalseSpan.Start < 0 || cur.FalseSpan.End > len(source) {
			break
		}
		cond := strings.TrimSpace(source[cur.CondSpan.Start:cur.CondSpan.End])
		whenTrue := strings.TrimSpace(source[cur.TrueSpan.Start:cur.TrueSpan.End])
		whenFalse := strings.TrimSpace(source[cur.FalseSpan.Start:cur.FalseSpan.End])
		branches = append(branches, ternaryBranch{
			condition: cond,
			whenTrue:  whenTrue,
			whenFalse: whenFalse,
		})
		cur = cur.FalseBranch
	}
	return branches
}

func statementShape(branches []ternaryBranch) string {
	lines := make([]string, 0, len(branches)*2+2)
	for i, b := range branches {
		if i == 0 {
			lines = append(lines, fmt.Sprintf("if (%s)", b.condition))
		} else {
			lines = append(lines, fmt.Sprintf("else if (%s)", b.condition))
		}
		lines = append(lines, fmt.Sprintf("    return %s;", b.whenTrue))
		if i+1 == len(branches) {
			lines = append(lines, "else")
			lines = append(lines, fmt.Sprintf("    return %s;", b.whenFalse))
		}
	}
	return strings.Join(lines, "\n")
}

func helperShape(branches []ternaryBranch, name string) string {
	body := "    " + strings.ReplaceAll(statementShape(branches), "\n", "\n    ")
	return fmt.Sprintf("function %s() {\n%s\n}", name, body)
}

func helperNameForOwner(ownerName string) string {
	if ownerName == "" || strings.ContainsRune(ownerName, '.') {
		return "computeText"
	}
	return ownerName + "Text"
}

func firstLineRuneLength(source string, start int) int {
	if start < 0 || start >= len(source) {
		return 0
	}
	end := len(source)
	if idx := strings.IndexByte(source[start:], '\n'); idx >= 0 {
		end = start + idx
	}
	return utf8.RuneCountInString(source[start:end])
}
