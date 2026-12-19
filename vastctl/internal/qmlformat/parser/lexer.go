package parser

import (
	"strings"
	"unicode"
	"unicode/utf8"
)

type lexer struct {
	source string
	pos    int
	tokens []Token

	// templateBraceDepths tracks brace nesting inside `${...}` template expressions.
	// Each entry records the braceDepth at which `${` was opened.
	braceDepth          int
	templateBraceDepths []int

	// lastSig stores the last non-comment token emitted, used to disambiguate
	// regex literals from division operators.
	hasLastSig bool
	lastSig    Token
}

func tokenize(source string) []Token {
	l := &lexer{
		source: source,
		tokens: make([]Token, 0, len(source)/4+8),
	}
	l.run()
	l.tokens = append(l.tokens, Token{Kind: TokEOF, Start: len(source), End: len(source)})
	return l.tokens
}

func (l *lexer) run() {
	n := len(l.source)
	for l.pos < n {
		l.skipWhitespace()
		if l.pos >= n {
			break
		}

		ch := l.source[l.pos]

		// Comments
		if ch == '/' && l.pos+1 < n {
			next := l.source[l.pos+1]
			if next == '/' {
				l.scanLineComment()
				continue
			}
			if next == '*' {
				l.scanBlockComment()
				continue
			}
		}

		// Closing brace may resume a template literal.
		if ch == '}' && len(l.templateBraceDepths) > 0 && l.braceDepth == l.templateBraceDepths[len(l.templateBraceDepths)-1] {
			l.templateBraceDepths = l.templateBraceDepths[:len(l.templateBraceDepths)-1]
			l.scanTemplateContinuation()
			continue
		}

		// Strings
		if ch == '"' || ch == '\'' {
			l.scanString(ch)
			continue
		}

		// Template literal start
		if ch == '`' {
			l.scanTemplateStart()
			continue
		}

		// Regex literal vs division
		if ch == '/' && l.canStartRegex() {
			if l.tryScanRegex() {
				continue
			}
		}

		// Numbers
		if isASCIIDigit(ch) || (ch == '.' && l.pos+1 < n && isASCIIDigit(l.source[l.pos+1])) {
			l.scanNumber()
			continue
		}

		// Identifiers (ASCII or Unicode)
		if isIdentStartByte(ch) || ch >= utf8.RuneSelf {
			if l.scanIdent() {
				continue
			}
		}

		l.scanPunctOrOp()
	}
}

func (l *lexer) emit(tok Token) {
	l.tokens = append(l.tokens, tok)
	if tok.Kind != TokComment {
		l.lastSig = tok
		l.hasLastSig = true
	}
}

func (l *lexer) skipWhitespace() {
	for l.pos < len(l.source) {
		ch := l.source[l.pos]
		if ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r' || ch == '\f' || ch == '\v' {
			l.pos++
			continue
		}
		if ch >= utf8.RuneSelf {
			r, size := utf8.DecodeRuneInString(l.source[l.pos:])
			if unicode.IsSpace(r) {
				l.pos += size
				continue
			}
		}
		break
	}
}

func (l *lexer) scanLineComment() {
	start := l.pos
	l.pos += 2
	for l.pos < len(l.source) && l.source[l.pos] != '\n' && l.source[l.pos] != '\r' {
		l.pos++
	}
	l.emit(Token{Kind: TokComment, Start: start, End: l.pos})
}

func (l *lexer) scanBlockComment() {
	start := l.pos
	l.pos += 2
	multiline := false
	for l.pos < len(l.source) {
		if l.source[l.pos] == '\n' {
			multiline = true
		}
		if l.source[l.pos] == '*' && l.pos+1 < len(l.source) && l.source[l.pos+1] == '/' {
			l.pos += 2
			break
		}
		l.pos++
	}
	l.emit(Token{Kind: TokComment, Start: start, End: l.pos, IsMultiline: multiline})
}

func (l *lexer) scanString(quote byte) {
	start := l.pos
	l.pos++
	multiline := false
	for l.pos < len(l.source) {
		ch := l.source[l.pos]
		if ch == '\\' && l.pos+1 < len(l.source) {
			if l.source[l.pos+1] == '\n' {
				multiline = true
			}
			l.pos += 2
			continue
		}
		if ch == '\n' {
			multiline = true
		}
		l.pos++
		if ch == quote {
			break
		}
	}
	l.emit(Token{Kind: TokString, Start: start, End: l.pos, IsMultiline: multiline})
}

func (l *lexer) scanTemplateStart() {
	start := l.pos
	l.pos++ // consume opening `
	l.scanTemplateBody(start, true)
}

func (l *lexer) scanTemplateContinuation() {
	start := l.pos
	l.pos++ // consume closing }
	l.scanTemplateBody(start, false)
}

func (l *lexer) scanTemplateBody(start int, isStart bool) {
	multiline := false
	for l.pos < len(l.source) {
		ch := l.source[l.pos]
		if ch == '\\' && l.pos+1 < len(l.source) {
			if l.source[l.pos+1] == '\n' {
				multiline = true
			}
			l.pos += 2
			continue
		}
		if ch == '\n' {
			multiline = true
		}
		if ch == '`' {
			l.pos++
			kind := TokTemplateTail
			if isStart {
				kind = TokTemplateNoSub
			}
			l.emit(Token{Kind: kind, Start: start, End: l.pos, IsMultiline: multiline})
			return
		}
		if ch == '$' && l.pos+1 < len(l.source) && l.source[l.pos+1] == '{' {
			l.pos += 2
			kind := TokTemplateMiddle
			if isStart {
				kind = TokTemplateHead
			}
			l.templateBraceDepths = append(l.templateBraceDepths, l.braceDepth)
			l.emit(Token{Kind: kind, Start: start, End: l.pos, IsMultiline: multiline})
			return
		}
		l.pos++
	}
	kind := TokTemplateTail
	if isStart {
		kind = TokTemplateNoSub
	}
	l.emit(Token{Kind: kind, Start: start, End: l.pos, IsMultiline: multiline})
}

func (l *lexer) canStartRegex() bool {
	if !l.hasLastSig {
		return true
	}
	switch l.lastSig.Kind {
	case TokLParen, TokLBracket, TokLBrace, TokComma, TokSemicolon, TokColon,
		TokQuestion, TokAssign, TokCompoundAsgn, TokEq, TokLt, TokGt, TokRel,
		TokShift, TokPlus, TokMinus, TokStar, TokSlash, TokPercent, TokStarStar,
		TokAmp, TokPipe, TokCaret, TokAmpAmp, TokPipePipe, TokNullish,
		TokBang, TokTilde, TokArrow, TokTemplateHead, TokTemplateMiddle:
		return true
	case TokIdent:
		switch l.lastSig.Text(l.source) {
		case "return", "case", "throw", "typeof", "void", "delete",
			"in", "instanceof", "new", "of", "else", "do", "yield", "await":
			return true
		}
	case TokRBrace:
		return true
	}
	return false
}

func (l *lexer) tryScanRegex() bool {
	start := l.pos
	i := l.pos + 1
	inClass := false
	for i < len(l.source) {
		ch := l.source[i]
		if ch == '\n' || ch == '\r' {
			return false
		}
		if ch == '\\' {
			i += 2
			if i > len(l.source) {
				return false
			}
			continue
		}
		if ch == '[' {
			inClass = true
			i++
			continue
		}
		if ch == ']' && inClass {
			inClass = false
			i++
			continue
		}
		if ch == '/' && !inClass {
			i++
			for i < len(l.source) && isIdentPartByte(l.source[i]) {
				i++
			}
			l.pos = i
			l.emit(Token{Kind: TokRegex, Start: start, End: l.pos})
			return true
		}
		i++
	}
	return false
}

func (l *lexer) scanNumber() {
	start := l.pos
	n := len(l.source)
	if l.source[l.pos] == '0' && l.pos+1 < n {
		next := l.source[l.pos+1]
		if next == 'x' || next == 'X' || next == 'b' || next == 'B' || next == 'o' || next == 'O' {
			l.pos += 2
			for l.pos < n && (isHexDigit(l.source[l.pos]) || l.source[l.pos] == '_') {
				l.pos++
			}
			if l.pos < n && l.source[l.pos] == 'n' {
				l.pos++
			}
			l.emit(Token{Kind: TokNumber, Start: start, End: l.pos})
			return
		}
	}
	for l.pos < n && (isASCIIDigit(l.source[l.pos]) || l.source[l.pos] == '_') {
		l.pos++
	}
	if l.pos < n && l.source[l.pos] == '.' {
		l.pos++
		for l.pos < n && (isASCIIDigit(l.source[l.pos]) || l.source[l.pos] == '_') {
			l.pos++
		}
	}
	if l.pos < n && (l.source[l.pos] == 'e' || l.source[l.pos] == 'E') {
		l.pos++
		if l.pos < n && (l.source[l.pos] == '+' || l.source[l.pos] == '-') {
			l.pos++
		}
		for l.pos < n && (isASCIIDigit(l.source[l.pos]) || l.source[l.pos] == '_') {
			l.pos++
		}
	}
	if l.pos < n && l.source[l.pos] == 'n' {
		l.pos++
	}
	l.emit(Token{Kind: TokNumber, Start: start, End: l.pos})
}

func (l *lexer) scanIdent() bool {
	start := l.pos
	r, size := utf8.DecodeRuneInString(l.source[l.pos:])
	if r != '_' && r != '$' && !unicode.IsLetter(r) {
		return false
	}
	l.pos += size
	for l.pos < len(l.source) {
		ch := l.source[l.pos]
		if ch < utf8.RuneSelf {
			if isIdentPartByte(ch) {
				l.pos++
				continue
			}
			break
		}
		r, size := utf8.DecodeRuneInString(l.source[l.pos:])
		if unicode.IsLetter(r) || unicode.IsDigit(r) || r == '_' || r == '$' {
			l.pos += size
			continue
		}
		break
	}
	l.emit(Token{Kind: TokIdent, Start: start, End: l.pos})
	return true
}

func (l *lexer) scanPunctOrOp() {
	start := l.pos
	rem := l.source[l.pos:]

	// 4-char operators
	if strings.HasPrefix(rem, ">>>=") {
		l.pos += 4
		l.emit(Token{Kind: TokCompoundAsgn, Start: start, End: l.pos})
		return
	}

	// 3-char operators
	if len(rem) >= 3 {
		switch rem[:3] {
		case "===", "!==":
			l.pos += 3
			l.emit(Token{Kind: TokEq, Start: start, End: l.pos})
			return
		case ">>>":
			l.pos += 3
			l.emit(Token{Kind: TokShift, Start: start, End: l.pos})
			return
		case "...", "<<<":
			if rem[:3] == "..." {
				l.pos += 3
				l.emit(Token{Kind: TokEllipsis, Start: start, End: l.pos})
				return
			}
		case "**=", "<<=", ">>=", "&&=", "||=", "??=":
			l.pos += 3
			l.emit(Token{Kind: TokCompoundAsgn, Start: start, End: l.pos})
			return
		}
	}

	// 2-char operators
	if len(rem) >= 2 {
		switch rem[:2] {
		case "==":
			l.pos += 2
			l.emit(Token{Kind: TokEq, Start: start, End: l.pos})
			return
		case "!=":
			l.pos += 2
			l.emit(Token{Kind: TokEq, Start: start, End: l.pos})
			return
		case "<=", ">=":
			l.pos += 2
			l.emit(Token{Kind: TokRel, Start: start, End: l.pos})
			return
		case "<<", ">>":
			l.pos += 2
			l.emit(Token{Kind: TokShift, Start: start, End: l.pos})
			return
		case "=>":
			l.pos += 2
			l.emit(Token{Kind: TokArrow, Start: start, End: l.pos})
			return
		case "&&":
			l.pos += 2
			l.emit(Token{Kind: TokAmpAmp, Start: start, End: l.pos})
			return
		case "||":
			l.pos += 2
			l.emit(Token{Kind: TokPipePipe, Start: start, End: l.pos})
			return
		case "??":
			l.pos += 2
			l.emit(Token{Kind: TokNullish, Start: start, End: l.pos})
			return
		case "?.":
			// Only optional chaining if NOT followed by an ASCII digit (avoid `a ?.5 : 1`).
			if len(rem) < 3 || !isASCIIDigit(rem[2]) {
				l.pos += 2
				l.emit(Token{Kind: TokOptChain, Start: start, End: l.pos})
				return
			}
		case "++", "--":
			l.pos += 2
			l.emit(Token{Kind: TokIncDec, Start: start, End: l.pos})
			return
		case "**":
			l.pos += 2
			l.emit(Token{Kind: TokStarStar, Start: start, End: l.pos})
			return
		case "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=":
			l.pos += 2
			l.emit(Token{Kind: TokCompoundAsgn, Start: start, End: l.pos})
			return
		}
	}

	// 1-char punctuation/operators
	ch := rem[0]
	l.pos++
	var kind TokenKind
	switch ch {
	case '{':
		l.braceDepth++
		kind = TokLBrace
	case '}':
		if l.braceDepth > 0 {
			l.braceDepth--
		}
		kind = TokRBrace
	case '(':
		kind = TokLParen
	case ')':
		kind = TokRParen
	case '[':
		kind = TokLBracket
	case ']':
		kind = TokRBracket
	case '.':
		kind = TokDot
	case ',':
		kind = TokComma
	case ':':
		kind = TokColon
	case ';':
		kind = TokSemicolon
	case '?':
		kind = TokQuestion
	case '=':
		kind = TokAssign
	case '<':
		kind = TokLt
	case '>':
		kind = TokGt
	case '+':
		kind = TokPlus
	case '-':
		kind = TokMinus
	case '*':
		kind = TokStar
	case '/':
		kind = TokSlash
	case '%':
		kind = TokPercent
	case '&':
		kind = TokAmp
	case '|':
		kind = TokPipe
	case '^':
		kind = TokCaret
	case '!':
		kind = TokBang
	case '~':
		kind = TokTilde
	case '@':
		kind = TokAt
	default:
		// Skip unrecognized UTF-8 rune cleanly.
		if ch >= utf8.RuneSelf {
			_, size := utf8.DecodeRuneInString(rem)
			l.pos = start + size
		}
		return
	}
	l.emit(Token{Kind: kind, Start: start, End: l.pos})
}

func isASCIIDigit(b byte) bool {
	return b >= '0' && b <= '9'
}

func isHexDigit(b byte) bool {
	return isASCIIDigit(b) || (b >= 'a' && b <= 'f') || (b >= 'A' && b <= 'F')
}

func isIdentStartByte(b byte) bool {
	return (b >= 'a' && b <= 'z') || (b >= 'A' && b <= 'Z') || b == '_' || b == '$'
}

func isIdentPartByte(b byte) bool {
	return isIdentStartByte(b) || isASCIIDigit(b)
}
