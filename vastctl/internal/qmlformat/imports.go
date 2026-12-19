package qmlformat

import (
	"slices"
	"strings"

	"github.com/myamusashi/vast-shell/vastctl/internal/qmlformat/parser"
)

const (
	importGroupQtQuick    = 0
	importGroupQuickshell = 1
	importGroupModule     = 2
	importGroupProject    = 3
	importGroupRelative   = 4
)

// ReorderImports groups and orders top-level import segments split by comments.
func ReorderImports(source string, file *parser.File) []ByteEdit {
	var segments [][]*parser.Import
	var current []*parser.Import

	flush := func() {
		if len(current) == 0 {
			return
		}
		segments = append(segments, current)
		current = nil
	}

	for _, child := range file.Children {
		switch node := child.(type) {
		case *parser.Import:
			current = append(current, node)
		case *parser.Comment:
			flush()
		}
	}
	flush()

	newline := DetectNewline(source)
	var edits []ByteEdit
	for _, seg := range segments {
		if len(seg) <= 1 {
			continue
		}
		if edit, ok := importSegmentEdit(seg, source, newline); ok {
			edits = append(edits, edit)
		}
	}
	return edits
}

type groupedImport struct {
	group    int
	module   string
	text     string
	position int
}

func importSegmentEdit(segment []*parser.Import, source, newline string) (ByteEdit, bool) {
	entries := make([]groupedImport, 0, len(segment))
	for pos, im := range segment {
		if im.Module == "" || im.Start < 0 || im.End > len(source) {
			return ByteEdit{}, false
		}
		entries = append(entries, groupedImport{
			group:    importGroupOf(im.Module, im.IsRelative),
			module:   im.Module,
			text:     source[im.Start:im.End],
			position: pos,
		})
	}

	slices.SortStableFunc(entries, func(a, b groupedImport) int {
		if a.group != b.group {
			if a.group < b.group {
				return -1
			}
			return 1
		}
		if a.group == importGroupQtQuick || a.group == importGroupQuickshell {
			if c := strings.Compare(strings.ToLower(a.module), strings.ToLower(b.module)); c != 0 {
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

	return ByteEdit{
		Start:       segment[0].Start,
		End:         segment[len(segment)-1].End,
		Replacement: renderImports(entries, newline),
	}, true
}

func renderImports(entries []groupedImport, newline string) string {
	var b strings.Builder
	prevGroup := -1
	for _, entry := range entries {
		if b.Len() > 0 {
			if prevGroup != entry.group && (entry.group == importGroupProject || entry.group == importGroupRelative) {
				b.WriteString(newline)
			}
			b.WriteString(newline)
		}
		b.WriteString(entry.text)
		prevGroup = entry.group
	}
	return b.String()
}

func importGroupOf(module string, isRelative bool) int {
	if isRelative || strings.HasPrefix(module, `"`) {
		return importGroupRelative
	}
	if strings.HasPrefix(module, "qs.") {
		return importGroupProject
	}
	head, _, _ := strings.Cut(module, ".")
	switch head {
	case "QtQuick":
		return importGroupQtQuick
	case "Quickshell":
		return importGroupQuickshell
	default:
		return importGroupModule
	}
}
