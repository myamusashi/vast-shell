package qmlformat

import (
	"strings"
	"unicode"
	"unicode/utf8"

	"github.com/myamusashi/vast-shell/vastctl/internal/qmlformat/parser"
)

// AssignmentLine describes a single alignable `=` operator inside a JS block or enum body.
type AssignmentLine struct {
	LineIndex         int
	OperatorStartByte int
	SubjectWidth      int
}

func (a AssignmentLine) isCandidate(maxCol *int) bool {
	if maxCol == nil {
		return true
	}
	return a.SubjectWidth <= *maxCol
}

// CollectAssignmentEdits aligns consecutive `=` operators inside JS statement blocks and
// QML enum bodies.
func CollectAssignmentEdits(source string, file *parser.File, maxCol *int) []ByteEdit {
	starts := parser.LineStarts(source)
	blocks := parser.CollectStatementBlocks(file)
	enumBodies := parser.CollectEnumBodies(file)

	var edits []ByteEdit
	for _, blk := range blocks {
		for _, group := range assignmentGroups(blk, source, starts) {
			edits = append(edits, assignmentGroupEdits(group, source, maxCol)...)
		}
	}
	for _, body := range enumBodies {
		for _, group := range enumAssignmentGroups(body, source, starts) {
			edits = append(edits, assignmentGroupEdits(group, source, maxCol)...)
		}
	}
	return edits
}

func assignmentGroups(blk *parser.StatementBlock, source string, starts []int) [][]AssignmentLine {
	var groups [][]AssignmentLine
	var current []AssignmentLine

	flush := func() {
		if len(current) > 1 {
			groups = append(groups, current)
		}
		current = nil
	}

	for _, stmt := range blk.Statements {
		if _, isComment := stmt.(*parser.Comment); isComment {
			continue
		}
		if line, ok := statementAssignmentLine(stmt, source, starts); ok {
			current = append(current, line)
		} else {
			flush()
		}
	}
	flush()
	return groups
}

func statementAssignmentLine(stmt parser.Node, source string, starts []int) (AssignmentLine, bool) {
	var stmtStart, opStart int
	switch v := stmt.(type) {
	case *parser.ExprStmt:
		if !v.IsPlainAssign {
			return AssignmentLine{}, false
		}
		stmtStart = v.Start
		opStart = v.EqStart
	case *parser.VarDeclStmt:
		if !v.HasInit {
			return AssignmentLine{}, false
		}
		stmtStart = v.Start
		opStart = v.EqStart
	default:
		return AssignmentLine{}, false
	}

	if stmtStart < 0 || opStart <= stmtStart || opStart > len(source) {
		return AssignmentLine{}, false
	}

	lineIdx := parser.LineIndexOf(stmtStart, starts)
	ls := starts[lineIdx]
	if !isAllWhitespace(source[ls:stmtStart]) {
		return AssignmentLine{}, false
	}

	// Operator must be on the same line as the start of the statement.
	if parser.LineIndexOf(opStart, starts) != lineIdx {
		return AssignmentLine{}, false
	}

	subject := strings.TrimRightFunc(source[stmtStart:opStart], unicode.IsSpace)
	return AssignmentLine{
		LineIndex:         lineIdx,
		OperatorStartByte: opStart,
		SubjectWidth:      utf8.RuneCountInString(subject),
	}, true
}

func enumAssignmentGroups(body *parser.EnumBody, source string, starts []int) [][]AssignmentLine {
	var groups [][]AssignmentLine
	var current []AssignmentLine

	flush := func() {
		if len(current) > 1 {
			groups = append(groups, current)
		}
		current = nil
	}

	for _, entry := range body.Entries {
		if _, isComment := entry.(*parser.Comment); isComment {
			continue
		}
		if line, ok := enumEntryAssignmentLine(entry, source, starts); ok {
			current = append(current, line)
		} else {
			flush()
		}
	}
	flush()
	return groups
}

func enumEntryAssignmentLine(node parser.Node, source string, starts []int) (AssignmentLine, bool) {
	entry, ok := node.(*parser.EnumEntry)
	if !ok || !entry.HasValue {
		return AssignmentLine{}, false
	}
	if entry.Start < 0 || entry.EqStart <= entry.Start || entry.EqStart > len(source) {
		return AssignmentLine{}, false
	}

	lineIdx := parser.LineIndexOf(entry.Start, starts)
	ls := starts[lineIdx]
	if !isAllWhitespace(source[ls:entry.Start]) {
		return AssignmentLine{}, false
	}

	subject := strings.TrimRightFunc(source[entry.Start:entry.EqStart], unicode.IsSpace)
	return AssignmentLine{
		LineIndex:         lineIdx,
		OperatorStartByte: entry.EqStart,
		SubjectWidth:      utf8.RuneCountInString(subject),
	}, true
}

func assignmentGroupEdits(group []AssignmentLine, source string, maxCol *int) []ByteEdit {
	widest := 0
	found := false
	for _, item := range group {
		if !item.isCandidate(maxCol) {
			continue
		}
		if !found || item.SubjectWidth > widest {
			widest = item.SubjectWidth
			found = true
		}
	}
	if !found {
		return nil
	}

	colWidth := widest + NameColumnSeparator
	edits := make([]ByteEdit, 0, len(group))
	for _, item := range group {
		pad := NameColumnSeparator
		if item.isCandidate(maxCol) {
			pad = max(colWidth-item.SubjectWidth, NameColumnSeparator)
		}
		edits = append(edits, ByteEdit{
			Start:       asciiWhitespaceStart(source, item.OperatorStartByte),
			End:         item.OperatorStartByte,
			Replacement: strings.Repeat(" ", pad),
		})
	}
	return edits
}

func asciiWhitespaceStart(source string, opStart int) int {
	start := opStart
	for start > 0 {
		ch := source[start-1]
		if ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r' || ch == '\f' || ch == '\v' {
			start--
			continue
		}
		break
	}
	return start
}
