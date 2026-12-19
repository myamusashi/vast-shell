package qmlformat

import (
	"slices"
	"strings"

	"github.com/myamusashi/vast-shell/vastctl/internal/qmlformat/parser"
)

type spacingTarget uint8

const (
	targetComponent spacingTarget = iota
	targetFunction
)

// SpaceComponents inserts one blank line above and below every child object declaration
// that starts its own line, while preserving modifier-block leading placement and comments.
func SpaceComponents(source string, file *parser.File) []ByteEdit {
	return spaceTarget(source, file, targetComponent, true)
}

// SpaceFunctions inserts one blank line above and below every function declaration
// that starts its own line, while leaving spacing around standalone comments untouched.
func SpaceFunctions(source string, file *parser.File) []ByteEdit {
	return spaceTarget(source, file, targetFunction, false)
}

// SpaceMembers applies both component and function spacing and deduplicates shared offsets.
func SpaceMembers(source string, file *parser.File) []ByteEdit {
	edits := SpaceComponents(source, file)
	edits = append(edits, SpaceFunctions(source, file)...)
	return dedupByStart(edits)
}

func spaceTarget(source string, file *parser.File, target spacingTarget, suppressInModifier bool) []ByteEdit {
	newline := DetectNewline(source)
	bodies := parser.CollectObjectBodies(file)

	var edits []ByteEdit
	for _, body := range bodies {
		suppressLeading := suppressInModifier && body.ParentKind == parser.ParentModifierBinding
		members := body.Children
		for idx, child := range members {
			if !matchesSpacingTarget(child, target) {
				continue
			}
			sp := child.Span()
			if !startsItsLine(source, sp.Start) {
				continue
			}

			isFirst := true
			for _, prev := range members[:idx] {
				c, isComment := prev.(*parser.Comment)
				if !isComment || startsItsLine(source, c.Start) {
					isFirst = false
					break
				}
			}

			addLeading := (!isFirst || !suppressLeading) && !hasCommentDirectlyAbove(members, idx, source)
			addTrailing := needsTrailingSeparator(members, idx, source)

			edits = append(edits, spacingEditsFor(sp, source, newline, addLeading, addTrailing)...)
		}
	}

	return dedupByStart(edits)
}

func matchesSpacingTarget(node parser.Node, target spacingTarget) bool {
	switch target {
	case targetComponent:
		switch node.(type) {
		case *parser.ObjectDef, *parser.GroupedBinding:
			return true
		}
		return false
	case targetFunction:
		_, ok := node.(*parser.FunctionDecl)
		return ok
	default:
		return false
	}
}

func dedupByStart(edits []ByteEdit) []ByteEdit {
	if len(edits) <= 1 {
		return edits
	}
	slices.SortStableFunc(edits, func(a, b ByteEdit) int {
		if a.Start < b.Start {
			return -1
		}
		if a.Start > b.Start {
			return 1
		}
		return 0
	})
	out := edits[:0]
	for _, edit := range edits {
		if len(out) > 0 && out[len(out)-1].Start == edit.Start {
			continue
		}
		out = append(out, edit)
	}
	return out
}

func hasCommentDirectlyAbove(members []parser.Node, memberIdx int, source string) bool {
	if memberIdx == 0 {
		return false
	}
	childStart := members[memberIdx].Span().Start
	childLineStart := lineStartOf(source, childStart)
	if childLineStart == 0 {
		return false
	}
	prevLineStart := lineStartOf(source, childLineStart-1)

	last, ok := members[memberIdx-1].(*parser.Comment)
	if !ok || !endsOnLineAbove(last.Span(), source, childStart) {
		return false
	}

	for i := memberIdx - 1; i >= 0; i-- {
		c, isComment := members[i].(*parser.Comment)
		if !isComment || c.End <= prevLineStart {
			return false
		}
		if c.Start <= prevLineStart || startsItsLine(source, c.Start) {
			return true
		}
	}
	return false
}

func needsTrailingSeparator(members []parser.Node, memberIdx int, source string) bool {
	childEnd := members[memberIdx].Span().End
	nextLineStart := nextLineStartOf(source, childEnd)

	for _, member := range members[memberIdx+1:] {
		if c, isComment := member.(*parser.Comment); isComment && !startsItsLine(source, c.Start) && c.Start < nextLineStart {
			if c.IsMultiline || strings.ContainsRune(source[c.Start:c.End], '\n') {
				return false
			}
			continue
		}
		_, isComment := member.(*parser.Comment)
		return !isComment
	}
	return false
}

func endsOnLineAbove(sp parser.Span, source string, nextStart int) bool {
	nextLineStart := lineStartOf(source, nextStart)
	if sp.End >= nextLineStart {
		return false
	}
	between := source[sp.End:nextLineStart]
	return isAllWhitespace(between) && strings.Count(between, "\n") == 1
}

func spacingEditsFor(sp parser.Span, source, newline string, addLeading, addTrailing bool) []ByteEdit {
	ls := lineStartOf(source, sp.Start)
	if !strings.ContainsRune(source[:sp.Start], '\n') {
		ls = sp.Start
	}
	nextLS := nextLineStartOf(source, sp.End)

	var edits []ByteEdit
	if addLeading && !previousLineIsBlank(source, ls) {
		edits = append(edits, ByteEdit{Start: ls, End: ls, Replacement: newline})
	}
	if addTrailing && !lineIsBlank(source, nextLS) {
		edits = append(edits, ByteEdit{Start: nextLS, End: nextLS, Replacement: newline})
	}
	return edits
}
