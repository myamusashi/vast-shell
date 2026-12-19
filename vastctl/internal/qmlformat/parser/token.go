package parser

import "sort"

// TokenKind classifies a lexical token in QML/JavaScript source.
type TokenKind uint8

const (
	TokEOF TokenKind = iota
	TokComment
	TokIdent
	TokNumber
	TokString
	TokRegex
	TokTemplateNoSub  // `...`
	TokTemplateHead   // `...${
	TokTemplateMiddle // }...${
	TokTemplateTail   // }...`

	// Delimiters and punctuation
	TokLBrace    // {
	TokRBrace    // }
	TokLParen    // (
	TokRParen    // )
	TokLBracket  // [
	TokRBracket  // ]
	TokDot       // .
	TokEllipsis  // ...
	TokComma     // ,
	TokColon     // :
	TokSemicolon // ;
	TokQuestion  // ?
	TokOptChain  // ?.
	TokNullish   // ??
	TokArrow     // =>

	// Operators
	TokAssign       // =
	TokCompoundAsgn // += -= *= /= %= **= <<= >>= >>>= &= |= ^= &&= ||= ??=
	TokEq           // == === != !==
	TokLt           // <
	TokGt           // >
	TokRel          // <= >=
	TokShift        // << >> >>>
	TokPlus         // +
	TokMinus        // -
	TokStar         // *
	TokSlash        // /
	TokPercent      // %
	TokStarStar     // **
	TokAmp          // &
	TokPipe         // |
	TokCaret        // ^
	TokAmpAmp       // &&
	TokPipePipe     // ||
	TokBang         // !
	TokTilde        // ~
	TokIncDec       // ++ --
	TokAt           // @
)

// Span holds half-open byte offsets [Start, End) into the source string.
type Span struct {
	Start int
	End   int
}

// Token is a single lexical token with its exact source byte span.
type Token struct {
	Kind        TokenKind
	Start       int
	End         int
	IsMultiline bool
}

// Text returns the token's raw slice from source.
func (t Token) Text(source string) string {
	if t.Start < 0 || t.End > len(source) || t.Start > t.End {
		return ""
	}
	return source[t.Start:t.End]
}

// LineStarts returns the starting byte offset of every line in source.
func LineStarts(source string) []int {
	starts := []int{0}
	for i := 0; i < len(source); i++ {
		if source[i] == '\n' {
			starts = append(starts, i+1)
		}
	}
	return starts
}

// LineIndexOf returns the 0-based line number containing byteOffset.
func LineIndexOf(byteOffset int, starts []int) int {
	idx := sort.SearchInts(starts, byteOffset)
	if idx < len(starts) && starts[idx] == byteOffset {
		return idx
	}
	if idx == 0 {
		return 0
	}
	return idx - 1
}

// PositionOf returns 0-based (line, columnByte) for byteOffset.
func PositionOf(byteOffset int, starts []int) (int, int) {
	line := LineIndexOf(byteOffset, starts)
	return line, byteOffset - starts[line]
}
