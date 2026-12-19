package qmlformat

import (
	"slices"
	"strings"

	"github.com/myamusashi/vast-shell/vastctl/internal/qmlformat/parser"
)

const (
	memberGroupRequired  = 0
	memberGroupReadonly  = 1
	memberGroupProperty  = 2
	memberGroupSignal    = 3
	memberGroupFunction  = 4
	memberGroupRemaining = 5
)

type memberItem struct {
	node  parser.Node
	start int
	end   int
}

// OrderMembers rewrites every QML object body into six ordered groups separated by one
// blank line, preserving standalone comments and excluded bindings in place while
// keeping single-line trailing comments attached to their member.
func OrderMembers(source string, file *parser.File, excludedBindings []string) []ByteEdit {
	newline := DetectNewline(source)
	bodies := parser.CollectObjectBodies(file)

	var edits []ByteEdit
	for _, body := range bodies {
		segments := memberSegmentsOf(body, source, excludedBindings)
		for _, seg := range segments {
			if edit, ok := memberSegmentEdit(seg, source, newline); ok {
				edits = append(edits, edit)
			}
		}
	}
	return edits
}

func memberSegmentsOf(body *parser.ObjectBody, source string, excludedBindings []string) [][]memberItem {
	var segments [][]memberItem
	var current []memberItem

	flush := func() {
		if len(current) == 0 {
			return
		}
		segments = append(segments, current)
		current = nil
	}

	children := body.Children
	for i := 0; i < len(children); i++ {
		child := children[i]
		if _, isComment := child.(*parser.Comment); isComment {
			flush()
			continue
		}
		if isExcludedBinding(child, excludedBindings) {
			flush()
			continue
		}

		sp := child.Span()
		end := sp.End

		// Attach single-line trailing comments on the same line to this member so they
		// travel together instead of splitting the ordering segment.
		for i+1 < len(children) {
			nextComment, ok := children[i+1].(*parser.Comment)
			if !ok || nextComment.IsMultiline {
				break
			}
			if nextComment.Start < end || strings.ContainsRune(source[end:nextComment.Start], '\n') {
				break
			}
			end = nextComment.End
			i++
		}

		current = append(current, memberItem{
			node:  child,
			start: sp.Start,
			end:   end,
		})
	}
	flush()
	return segments
}

func isExcludedBinding(node parser.Node, excludedBindings []string) bool {
	if len(excludedBindings) == 0 {
		return false
	}
	binding, ok := node.(*parser.Binding)
	if !ok {
		return false
	}
	return slices.Contains(excludedBindings, binding.Name)
}

type groupedMember struct {
	group    int
	name     string
	text     string
	indent   string
	position int
}

func memberSegmentEdit(segment []memberItem, source, newline string) (ByteEdit, bool) {
	if len(segment) < 2 {
		return ByteEdit{}, false
	}

	entries := make([]groupedMember, 0, len(segment))
	for pos, item := range segment {
		entries = append(entries, groupedMember{
			group:    memberGroupOf(item.node),
			name:     memberNameOf(item.node),
			indent:   memberIndentationOf(source, item.start),
			text:     source[item.start:item.end],
			position: pos,
		})
	}

	slices.SortStableFunc(entries, func(a, b groupedMember) int {
		if a.group != b.group {
			if a.group < b.group {
				return -1
			}
			return 1
		}
		if isSortedMemberGroup(a.group) {
			if c := strings.Compare(strings.ToLower(a.name), strings.ToLower(b.name)); c != 0 {
				return c
			}
		}
		if a.position < b.position {
			return -1
		}
		if a.position > b.position {
			return 1
		}
		return 0
	})

	start := segment[0].start
	end := segment[len(segment)-1].end
	replacement := renderMembers(entries, newline)
	if source[start:end] == replacement {
		return ByteEdit{}, false
	}

	return ByteEdit{
		Start:       start,
		End:         end,
		Replacement: replacement,
	}, true
}

func isSortedMemberGroup(group int) bool {
	return group == memberGroupReadonly ||
		group == memberGroupProperty ||
		group == memberGroupSignal ||
		group == memberGroupFunction
}

func renderMembers(entries []groupedMember, newline string) string {
	var b strings.Builder
	prevGroup := -1
	for _, entry := range entries {
		if b.Len() > 0 {
			b.WriteString(newline)
			if prevGroup != entry.group {
				b.WriteString(newline)
			}
			b.WriteString(entry.indent)
		}
		b.WriteString(entry.text)
		prevGroup = entry.group
	}
	return b.String()
}

func memberIndentationOf(source string, start int) string {
	ls := lineStartOf(source, start)
	indent := source[ls:start]
	if isAllWhitespace(indent) {
		return indent
	}
	return ""
}

func memberGroupOf(node parser.Node) int {
	switch v := node.(type) {
	case *parser.PropertyDecl:
		if slices.Contains(v.Modifiers, "required") {
			return memberGroupRequired
		}
		if slices.Contains(v.Modifiers, "readonly") {
			return memberGroupReadonly
		}
		return memberGroupProperty
	case *parser.SignalDecl:
		return memberGroupSignal
	case *parser.FunctionDecl:
		return memberGroupFunction
	default:
		return memberGroupRemaining
	}
}

func memberNameOf(node parser.Node) string {
	switch v := node.(type) {
	case *parser.PropertyDecl:
		return v.Name
	case *parser.SignalDecl:
		return v.Name
	case *parser.FunctionDecl:
		return v.Name
	case *parser.Binding:
		return v.Name
	default:
		return ""
	}
}
