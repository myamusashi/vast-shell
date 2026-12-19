package qmlformat

import (
	"slices"
	"strings"
	"unicode"
)

// NameColumnSeparator is the minimum single space between a prefix/subject and its name/operator.
const NameColumnSeparator = 1

// ByteEdit replaces source[Start:End] with Replacement.
type ByteEdit struct {
	Start       int
	End         int
	Replacement string
}

// ApplyEdits applies a set of non-overlapping ByteEdits to source.
// Overlapping edits after sorting by Start are skipped.
func ApplyEdits(source string, edits []ByteEdit) string {
	if len(edits) == 0 {
		return source
	}

	sorted := slices.Clone(edits)
	slices.SortStableFunc(sorted, func(a, b ByteEdit) int {
		if a.Start != b.Start {
			if a.Start < b.Start {
				return -1
			}
			return 1
		}
		return 0
	})

	var b strings.Builder
	b.Grow(len(source))
	copiedUntil := 0
	for _, edit := range sorted {
		if edit.Start < copiedUntil {
			continue
		}
		b.WriteString(source[copiedUntil:edit.Start])
		b.WriteString(edit.Replacement)
		copiedUntil = edit.End
	}
	b.WriteString(source[copiedUntil:])
	return b.String()
}

// DetectNewline returns "\r\n" if source contains CRLF, otherwise "\n".
func DetectNewline(source string) string {
	if strings.Contains(source, "\r\n") {
		return "\r\n"
	}
	return "\n"
}

func isAllWhitespace(s string) bool {
	for _, r := range s {
		if !unicode.IsSpace(r) {
			return false
		}
	}
	return true
}

func lineStartOf(source string, offset int) int {
	if offset > len(source) {
		offset = len(source)
	}
	idx := strings.LastIndexByte(source[:offset], '\n')
	if idx < 0 {
		return 0
	}
	return idx + 1
}

func nextLineStartOf(source string, offset int) int {
	if offset >= len(source) {
		return len(source)
	}
	idx := strings.IndexByte(source[offset:], '\n')
	if idx < 0 {
		return len(source)
	}
	return offset + idx + 1
}

func startsItsLine(source string, startByte int) bool {
	ls := lineStartOf(source, startByte)
	return isAllWhitespace(source[ls:startByte])
}

func lineIsBlank(source string, lineStart int) bool {
	if lineStart >= len(source) {
		return true
	}
	idx := strings.IndexByte(source[lineStart:], '\n')
	if idx < 0 {
		return true
	}
	return isAllWhitespace(source[lineStart : lineStart+idx])
}

func previousLineIsBlank(source string, lineStart int) bool {
	if lineStart == 0 {
		return true
	}
	prevEnd := strings.LastIndexByte(source[:lineStart], '\n')
	if prevEnd < 0 {
		return true
	}
	prevStart := lineStartOf(source, prevEnd)
	return isAllWhitespace(source[prevStart:prevEnd])
}
