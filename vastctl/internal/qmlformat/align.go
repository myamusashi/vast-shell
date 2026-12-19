package qmlformat

import (
	"context"
	"fmt"
	"os"
	"strings"
	"unicode"
	"unicode/utf8"

	"github.com/myamusashi/vast-shell/vastctl/internal/qmlformat/parser"
)

const maxOrderingPasses = 16

// MemberLine describes a single alignable QML object member (property, signal, or function).
type MemberLine struct {
	LineIndex     int
	PrefixEndByte int
	NameStartByte int
	Prefix        string
}

// PrefixWidth returns the display character count (in runes) of the prefix.
func (m MemberLine) PrefixWidth() int {
	return utf8.RuneCountInString(m.Prefix)
}

// FormattedFile holds the formatted contents of a file and whether it differed from disk.
type FormattedFile struct {
	Path     string
	Contents string
	Changed  bool
}

// FormatSource runs qmlformat on source and then applies AlignText with cfg.
func FormatSource(ctx context.Context, source string, forwardedArgs []string, cfg Config) (string, error) {
	formatted, err := RunQmlformat(ctx, source, forwardedArgs)
	if err != nil {
		return "", err
	}
	return AlignText(formatted, cfg), nil
}

// FormatFile reads path from disk, formats it via FormatSource, and returns the result.
func FormatFile(ctx context.Context, path string, forwardedArgs []string, cfg Config) (FormattedFile, error) {
	raw, err := os.ReadFile(path)
	if err != nil {
		return FormattedFile{}, fmt.Errorf("could not access `%s`: %w", path, err)
	}
	source := string(raw)
	contents, err := FormatSource(ctx, source, forwardedArgs, cfg)
	if err != nil {
		return FormattedFile{}, err
	}
	return FormattedFile{
		Path:     path,
		Contents: contents,
		Changed:  contents != source,
	}, nil
}

// AlignText applies ordering, spacing, member name-column alignment, and assignment/enum
// alignment to already-formatted QML source.
func AlignText(source string, cfg Config) string {
	reordered := orderingRounds(source, cfg)
	spaced, file := spacingRounds(reordered, cfg)
	if file == nil {
		file = parser.Parse(spaced)
	}

	edits := memberAlignmentEdits(spaced, file, cfg)
	if cfg.AlignAssignments {
		edits = append(edits, CollectAssignmentEdits(spaced, file, cfg.MaximumNameColumn)...)
	}

	return ApplyEdits(spaced, edits)
}

func orderingRounds(source string, cfg Config) string {
	if !cfg.NormalizeMembers && !cfg.SortImports {
		return source
	}
	current := source
	for range maxOrderingPasses {
		file := parser.Parse(current)
		var edits []ByteEdit
		if cfg.NormalizeMembers {
			edits = append(edits, OrderMembers(current, file, cfg.ExcludedBindings)...)
		}
		if cfg.SortImports {
			edits = append(edits, ReorderImports(current, file)...)
		}
		next := ApplyEdits(current, edits)
		if next == current {
			break
		}
		current = next
	}
	return current
}

func spacingRounds(source string, cfg Config) (string, *parser.File) {
	current := source
	for range maxOrderingPasses {
		file := parser.Parse(current)
		var edits []ByteEdit
		if cfg.FunctionsSpacing {
			edits = SpaceMembers(current, file)
		} else {
			edits = SpaceComponents(current, file)
		}
		next := ApplyEdits(current, edits)
		if next == current {
			return current, file
		}
		current = next
	}
	return current, nil
}

func memberAlignmentEdits(source string, file *parser.File, cfg Config) []ByteEdit {
	bodies := parser.CollectObjectBodies(file)
	starts := parser.LineStarts(source)

	var edits []ByteEdit
	for _, body := range bodies {
		members := ScanBody(body, source, starts)
		edits = append(edits, AlignedBody(members, cfg.MaximumNameColumn)...)
	}
	return edits
}

// ScanBody extracts alignable member lines (property, signal, function) from body.
func ScanBody(body *parser.ObjectBody, source string, starts []int) []MemberLine {
	var members []MemberLine
	for _, child := range body.Children {
		member, ok := scanMember(child, source)
		if !ok {
			continue
		}
		member.LineIndex = parser.LineIndexOf(member.NameStartByte, starts)
		members = append(members, member)
	}
	return members
}

func scanMember(node parser.Node, source string) (MemberLine, bool) {
	switch v := node.(type) {
	case *parser.PropertyDecl:
		if v.HasError {
			return MemberLine{}, false
		}
		return scanPrefixedName(v.Start, v.NameStart, source)
	case *parser.SignalDecl:
		if v.HasError {
			return MemberLine{}, false
		}
		return scanPrefixedName(v.Start, v.NameStart, source)
	case *parser.FunctionDecl:
		if v.HasError {
			return MemberLine{}, false
		}
		return scanPrefixedName(v.Start, v.NameStart, source)
	default:
		return MemberLine{}, false
	}
}

func scanPrefixedName(nodeStart, nameStart int, source string) (MemberLine, bool) {
	if nodeStart < 0 || nameStart <= nodeStart || nameStart > len(source) {
		return MemberLine{}, false
	}
	rawPrefix := source[nodeStart:nameStart]
	prefix := strings.TrimRightFunc(rawPrefix, unicode.IsSpace)
	if prefix == "" || strings.ContainsRune(prefix, '\n') {
		return MemberLine{}, false
	}
	return MemberLine{
		PrefixEndByte: nodeStart + len(prefix),
		NameStartByte: nameStart,
		Prefix:        prefix,
	}, true
}

// AlignedBody computes the whitespace replacement edits to align members to a shared column.
func AlignedBody(members []MemberLine, maxCol *int) []ByteEdit {
	if len(members) == 0 {
		return nil
	}

	widest, ok := widestPrefixWidth(members, maxCol)
	if !ok {
		return nil
	}
	colWidth := widest + NameColumnSeparator

	edits := make([]ByteEdit, 0, len(members))
	for _, member := range members {
		pad := NameColumnSeparator
		if isMemberCandidate(member, maxCol) {
			pad = max(colWidth-member.PrefixWidth(), NameColumnSeparator)
		}
		edits = append(edits, ByteEdit{
			Start:       member.PrefixEndByte,
			End:         member.NameStartByte,
			Replacement: strings.Repeat(" ", pad),
		})
	}
	return edits
}

func widestPrefixWidth(members []MemberLine, maxCol *int) (int, bool) {
	widest := 0
	found := false
	for _, m := range members {
		if !isMemberCandidate(m, maxCol) {
			continue
		}
		w := m.PrefixWidth()
		if !found || w > widest {
			widest = w
			found = true
		}
	}
	return widest, found
}

func isMemberCandidate(m MemberLine, maxCol *int) bool {
	if maxCol == nil {
		return true
	}
	return m.PrefixWidth() <= *maxCol
}
