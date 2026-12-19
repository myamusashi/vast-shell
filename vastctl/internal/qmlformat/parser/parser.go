package parser

import (
	"strings"
	"unicode"
	"unicode/utf8"
)

// Parse parses QML source text into a structural File AST.
// It always returns a best-effort File (recovering from syntax errors).
func Parse(source string) *File {
	p := &qmlParser{
		source: source,
		tokens: tokenize(source),
	}
	return p.parseFile()
}

type qmlParser struct {
	source string
	tokens []Token
	pos    int
}

// exprContext collects nested QML bodies, JS statement blocks, and ternary expressions
// discovered while parsing a property/binding value or JS block.
type exprContext struct {
	inStatementBlock bool
	ownerName        string
	bodies           []*ObjectBody
	blocks           []*StatementBlock
	ternaries        []*TernaryExpr
}

func (p *qmlParser) peek() Token {
	if p.pos >= len(p.tokens) {
		return p.tokens[len(p.tokens)-1]
	}
	return p.tokens[p.pos]
}

func (p *qmlParser) advance() Token {
	tok := p.peek()
	if p.pos < len(p.tokens)-1 {
		p.pos++
	}
	return tok
}

// peekSig returns the nth (0-based) non-comment token starting at p.pos, along with its index.
func (p *qmlParser) peekSig(n int) (Token, int) {
	idx := p.pos
	seen := 0
	for idx < len(p.tokens) {
		tok := p.tokens[idx]
		if tok.Kind == TokComment {
			idx++
			continue
		}
		if seen == n {
			return tok, idx
		}
		seen++
		idx++
	}
	last := len(p.tokens) - 1
	return p.tokens[last], last
}

// skipComments advances past any comment tokens without recording them.
func (p *qmlParser) skipComments() {
	for p.peek().Kind == TokComment {
		p.pos++
	}
}

func (p *qmlParser) text(tok Token) string {
	return tok.Text(p.source)
}

func (p *qmlParser) hasNewlineBetween(prevEnd, nextStart int) bool {
	if prevEnd < 0 || nextStart <= prevEnd || nextStart > len(p.source) {
		return false
	}
	return strings.ContainsRune(p.source[prevEnd:nextStart], '\n')
}

func (p *qmlParser) parseFile() *File {
	file := &File{Source: p.source}

	for p.peek().Kind != TokEOF {
		tok := p.peek()
		switch tok.Kind {
		case TokComment:
			p.advance()
			file.Children = append(file.Children, &Comment{
				Start:       tok.Start,
				End:         tok.End,
				IsMultiline: tok.IsMultiline,
			})
		case TokSemicolon:
			p.advance()
		case TokIdent:
			kw := p.text(tok)
			switch kw {
			case "pragma":
				file.Children = append(file.Children, p.parsePragma())
			case "import":
				file.Children = append(file.Children, p.parseImport())
			case "component":
				if p.isInlineComponentStart() {
					file.Children = append(file.Children, p.parseInlineComponent())
					continue
				}
				if obj := p.tryParseObjectDef(ParentObjectDef); obj != nil {
					file.Children = append(file.Children, obj)
					continue
				}
				p.advance()
			default:
				if obj := p.tryParseObjectDef(ParentObjectDef); obj != nil {
					file.Children = append(file.Children, obj)
					continue
				}
				p.advance()
			}
		default:
			p.advance()
		}
	}

	return file
}

func (p *qmlParser) parsePragma() *Pragma {
	startTok := p.advance() // `pragma`
	end := startTok.End

	for {
		next, idx := p.peekSig(0)
		if next.Kind == TokEOF || p.hasNewlineBetween(end, next.Start) {
			break
		}
		if next.Kind == TokSemicolon {
			p.pos = idx + 1
			end = next.End
			break
		}
		p.pos = idx + 1
		end = next.End
	}
	return &Pragma{Start: startTok.Start, End: end}
}

func (p *qmlParser) parseImport() *Import {
	startTok := p.advance() // `import`
	end := startTok.End

	im := &Import{Start: startTok.Start, End: end}

	next, idx := p.peekSig(0)
	if next.Kind == TokEOF || p.hasNewlineBetween(end, next.Start) {
		return im
	}

	p.pos = idx
	if next.Kind == TokString {
		p.advance()
		im.Module = p.text(next)
		im.IsRelative = true
		end = next.End
	} else if next.Kind == TokIdent {
		modStart := next.Start
		modEnd := next.End
		p.advance()
		for {
			dot, dotIdx := p.peekSig(0)
			if dot.Kind != TokDot || p.hasNewlineBetween(modEnd, dot.Start) {
				break
			}
			part, partIdx := p.peekSig(1)
			if part.Kind != TokIdent {
				break
			}
			p.pos = partIdx + 1
			modEnd = part.End
			_ = dotIdx
		}
		im.Module = p.source[modStart:modEnd]
		end = modEnd
	}

	// Optional version and/or `as Alias` on the same line.
	for {
		tok, idx := p.peekSig(0)
		if tok.Kind == TokEOF || p.hasNewlineBetween(end, tok.Start) {
			break
		}
		if tok.Kind == TokSemicolon {
			p.pos = idx + 1
			end = tok.End
			break
		}
		if tok.Kind == TokNumber || tok.Kind == TokDot || tok.Kind == TokIdent {
			p.pos = idx + 1
			end = tok.End
			continue
		}
		break
	}

	im.End = end
	return im
}

func (p *qmlParser) isInlineComponentStart() bool {
	t0, _ := p.peekSig(0)
	if t0.Kind != TokIdent || p.text(t0) != "component" {
		return false
	}
	t1, _ := p.peekSig(1)
	t2, _ := p.peekSig(2)
	return t1.Kind == TokIdent && t2.Kind == TokColon
}

func (p *qmlParser) parseInlineComponent() *InlineComponent {
	startTok := p.advance() // `component`
	p.skipComments()
	nameTok := p.advance() // component name
	p.skipComments()
	if p.peek().Kind == TokColon {
		p.advance()
	}
	p.skipComments()

	obj := p.tryParseObjectDef(ParentInlineComponent)
	end := nameTok.End
	if obj != nil {
		end = obj.End
	}
	return &InlineComponent{
		Name:   p.text(nameTok),
		Object: obj,
		Start:  startTok.Start,
		End:    end,
	}
}

func (p *qmlParser) tryParseObjectDef(parentKind BodyParentKind) *ObjectDef {
	saved := p.pos
	t0, idx0 := p.peekSig(0)
	if t0.Kind != TokIdent {
		return nil
	}

	p.pos = idx0 + 1
	typeStart := t0.Start
	typeEnd := t0.End

	for {
		dot, _ := p.peekSig(0)
		if dot.Kind != TokDot {
			break
		}
		seg, segIdx := p.peekSig(1)
		if seg.Kind != TokIdent {
			p.pos = saved
			return nil
		}
		p.pos = segIdx + 1
		typeEnd = seg.End
	}

	brace, braceIdx := p.peekSig(0)
	if brace.Kind != TokLBrace {
		p.pos = saved
		return nil
	}

	p.pos = braceIdx
	body := p.parseObjectBody(parentKind)
	return &ObjectDef{
		TypeName: p.source[typeStart:typeEnd],
		Body:     body,
		Start:    typeStart,
		End:      body.End,
	}
}

func (p *qmlParser) parseObjectBody(parentKind BodyParentKind) *ObjectBody {
	openTok := p.advance() // `{`
	body := &ObjectBody{
		ParentKind: parentKind,
		Start:      openTok.Start,
		End:        openTok.End,
	}

	for p.peek().Kind != TokEOF && p.peek().Kind != TokRBrace {
		tok := p.peek()
		if tok.Kind == TokComment {
			p.advance()
			body.Children = append(body.Children, &Comment{
				Start:       tok.Start,
				End:         tok.End,
				IsMultiline: tok.IsMultiline,
			})
			continue
		}
		if tok.Kind == TokSemicolon {
			p.advance()
			continue
		}

		before := p.pos
		member := p.parseObjectMember()
		if member != nil {
			body.Children = append(body.Children, member)
		}
		if p.pos == before {
			// Ensure forward progress on unexpected tokens.
			p.advance()
		}
	}

	if p.peek().Kind == TokRBrace {
		closeTok := p.advance()
		body.End = closeTok.End
	}
	return body
}

func (p *qmlParser) parseObjectMember() Node {
	tok := p.peek()
	if tok.Kind != TokIdent {
		return nil
	}

	// 1. Property declaration (with optional modifiers: required, readonly, default, final, virtual, override)
	if p.isPropertyDeclStart() {
		return p.parsePropertyDecl()
	}

	kw := p.text(tok)

	// 2. `required <name>` (requiring an existing property without `property`)
	if kw == "required" {
		t1, _ := p.peekSig(1)
		if t1.Kind == TokIdent {
			t2, _ := p.peekSig(2)
			if t2.Kind != TokColon {
				return p.parseRequiredMember()
			}
		}
	}

	// 3. Signal declaration (`signal name(...)`)
	if kw == "signal" {
		t1, _ := p.peekSig(1)
		if t1.Kind == TokIdent {
			return p.parseSignalDecl()
		}
	}

	// 4. Function declaration (`function name(...) { ... }` or `async function name(...) { ... }`)
	if p.isFunctionDeclStart() {
		return p.parseFunctionDecl()
	}

	// 5. Enum declaration (`enum Name { ... }`)
	if kw == "enum" {
		t1, _ := p.peekSig(1)
		t2, _ := p.peekSig(2)
		if t1.Kind == TokIdent && t2.Kind == TokLBrace {
			return p.parseEnumDecl()
		}
	}

	// 6. Inline component (`component Name: BaseType { ... }`)
	if p.isInlineComponentStart() {
		return p.parseInlineComponent()
	}

	// 7. Dotted identifier followed by:
	//    - `on <target> { ... }` -> ModifierBinding (Behavior on width { ... })
	//    - `{ ... }`             -> ObjectDef (uppercase last seg) or GroupedBinding (lowercase last seg)
	//    - `: <value>`           -> Binding (id: root, anchors.fill: parent, onClicked: { ... }, ...)
	return p.parseDottedMember()
}

func isPropertyModifier(word string) bool {
	switch word {
	case "required", "readonly", "default", "final", "virtual", "override":
		return true
	}
	return false
}

func (p *qmlParser) isPropertyDeclStart() bool {
	i := 0
	for {
		tok, _ := p.peekSig(i)
		if tok.Kind != TokIdent {
			return false
		}
		word := p.text(tok)
		if word == "property" {
			// Guard against a binding named `property: "stateValue"`.
			next, _ := p.peekSig(i + 1)
			return next.Kind != TokColon && next.Kind != TokDot && next.Kind != TokLBrace
		}
		if isPropertyModifier(word) {
			i++
			continue
		}
		return false
	}
}

func (p *qmlParser) parsePropertyDecl() *PropertyDecl {
	startTok := p.peek()
	decl := &PropertyDecl{Start: startTok.Start, End: startTok.End}

	for {
		p.skipComments()
		tok := p.peek()
		if tok.Kind != TokIdent {
			decl.HasError = true
			return decl
		}
		word := p.text(tok)
		if word == "property" {
			p.advance()
			decl.End = tok.End
			break
		}
		if isPropertyModifier(word) {
			decl.Modifiers = append(decl.Modifiers, word)
			p.advance()
			decl.End = tok.End
			continue
		}
		decl.HasError = true
		return decl
	}

	// Parse property type: `alias`, `list<Type>`, or `Dotted.Type` (possibly generic).
	p.skipComments()
	typeTok := p.peek()
	if typeTok.Kind != TokIdent {
		decl.HasError = true
		return decl
	}
	p.advance()
	decl.End = typeTok.End

	// Dotted type name (e.g., `QtQuick.Item`)
	for {
		dot, _ := p.peekSig(0)
		if dot.Kind != TokDot {
			break
		}
		seg, segIdx := p.peekSig(1)
		if seg.Kind != TokIdent {
			break
		}
		p.pos = segIdx + 1
		decl.End = seg.End
	}

	// Generic type argument (e.g., `list<Item>` or `list<QtQuick.Item>`)
	if next, nextIdx := p.peekSig(0); next.Kind == TokLt {
		p.pos = nextIdx + 1
		depth := 1
		for depth > 0 && p.peek().Kind != TokEOF {
			t := p.advance()
			switch t.Kind {
			case TokLt:
				depth++
			case TokGt:
				depth--
			case TokShift:
				// Handle `>>` closing two generic levels.
				if p.text(t) == ">>" {
					depth -= 2
				}
			}
			if t.Kind != TokComment {
				decl.End = t.End
			}
		}
	}

	// Property name
	p.skipComments()
	nameTok := p.peek()
	if nameTok.Kind != TokIdent {
		decl.HasError = true
		return decl
	}
	p.advance()
	decl.Name = p.text(nameTok)
	decl.NameStart = nameTok.Start
	decl.NameEnd = nameTok.End
	decl.End = nameTok.End

	// Optional `: value`
	if colon, colonIdx := p.peekSig(0); colon.Kind == TokColon {
		p.pos = colonIdx + 1
		ctx := &exprContext{inStatementBlock: false, ownerName: decl.Name}
		val, valEnd := p.parseBindingValue(ctx, colon.End)
		decl.Value = val
		decl.NestedBodies = ctx.bodies
		decl.NestedBlocks = ctx.blocks
		decl.Ternaries = ctx.ternaries
		if valEnd > decl.End {
			decl.End = valEnd
		}
	}

	// Optional trailing `;` on same line
	if semi, semiIdx := p.peekSig(0); semi.Kind == TokSemicolon && !p.hasNewlineBetween(decl.End, semi.Start) {
		p.pos = semiIdx + 1
		decl.End = semi.End
	}

	return decl
}

func (p *qmlParser) parseRequiredMember() *RequiredMember {
	startTok := p.advance() // `required`
	p.skipComments()
	nameTok := p.advance()
	end := nameTok.End
	if semi, semiIdx := p.peekSig(0); semi.Kind == TokSemicolon && !p.hasNewlineBetween(end, semi.Start) {
		p.pos = semiIdx + 1
		end = semi.End
	}
	return &RequiredMember{
		Name:  p.text(nameTok),
		Start: startTok.Start,
		End:   end,
	}
}

func (p *qmlParser) parseSignalDecl() *SignalDecl {
	startTok := p.advance() // `signal`
	p.skipComments()
	nameTok := p.peek()
	if nameTok.Kind != TokIdent {
		return &SignalDecl{HasError: true, Start: startTok.Start, End: startTok.End}
	}
	p.advance()
	decl := &SignalDecl{
		Name:      p.text(nameTok),
		NameStart: nameTok.Start,
		NameEnd:   nameTok.End,
		Start:     startTok.Start,
		End:       nameTok.End,
	}

	// Optional parameter list `(...)` on the same line.
	if lp, lpIdx := p.peekSig(0); lp.Kind == TokLParen && !p.hasNewlineBetween(decl.End, lp.Start) {
		p.pos = lpIdx
		decl.End = p.skipBalanced(TokLParen, TokRParen)
	}

	if semi, semiIdx := p.peekSig(0); semi.Kind == TokSemicolon && !p.hasNewlineBetween(decl.End, semi.Start) {
		p.pos = semiIdx + 1
		decl.End = semi.End
	}
	return decl
}

func (p *qmlParser) isFunctionDeclStart() bool {
	t0, _ := p.peekSig(0)
	if t0.Kind != TokIdent {
		return false
	}
	w0 := p.text(t0)
	if w0 == "function" {
		t1, _ := p.peekSig(1)
		return t1.Kind == TokIdent
	}
	if w0 == "async" {
		t1, _ := p.peekSig(1)
		t2, _ := p.peekSig(2)
		return t1.Kind == TokIdent && p.text(t1) == "function" && t2.Kind == TokIdent
	}
	return false
}

func (p *qmlParser) parseFunctionDecl() *FunctionDecl {
	startTok := p.advance() // `function` or `async`
	if p.text(startTok) == "async" {
		p.skipComments()
		p.advance() // `function`
	}
	p.skipComments()
	nameTok := p.peek()
	if nameTok.Kind != TokIdent {
		return &FunctionDecl{HasError: true, Start: startTok.Start, End: startTok.End}
	}
	p.advance()

	decl := &FunctionDecl{
		Name:      p.text(nameTok),
		NameStart: nameTok.Start,
		NameEnd:   nameTok.End,
		Start:     startTok.Start,
		End:       nameTok.End,
	}

	// Parameter list `(...)`
	p.skipComments()
	if p.peek().Kind == TokLParen {
		decl.End = p.skipBalanced(TokLParen, TokRParen)
	}

	// Optional return type annotation `: Type` before `{`
	p.skipComments()
	if p.peek().Kind == TokColon {
		p.advance()
		for p.peek().Kind != TokEOF && p.peek().Kind != TokLBrace && p.peek().Kind != TokRBrace {
			t := p.advance()
			if t.Kind != TokComment {
				decl.End = t.End
			}
		}
	}

	p.skipComments()
	if p.peek().Kind == TokLBrace {
		decl.Body = p.parseStatementBlock()
		decl.End = decl.Body.End
	}

	return decl
}

func (p *qmlParser) parseEnumDecl() *EnumDecl {
	startTok := p.advance() // `enum`
	p.skipComments()
	nameTok := p.advance() // enum name
	p.skipComments()

	openTok := p.advance() // `{`
	body := &EnumBody{Start: openTok.Start, End: openTok.End}

	for p.peek().Kind != TokEOF && p.peek().Kind != TokRBrace {
		tok := p.peek()
		if tok.Kind == TokComment {
			p.advance()
			body.Entries = append(body.Entries, &Comment{
				Start:       tok.Start,
				End:         tok.End,
				IsMultiline: tok.IsMultiline,
			})
			continue
		}
		if tok.Kind == TokComma {
			p.advance()
			continue
		}
		if tok.Kind == TokIdent {
			entryStart := tok.Start
			entryEnd := tok.End
			entryName := p.text(tok)
			p.advance()

			entry := &EnumEntry{
				Name:  entryName,
				Start: entryStart,
				End:   entryEnd,
			}

			if eq, eqIdx := p.peekSig(0); eq.Kind == TokAssign {
				p.pos = eqIdx + 1
				entry.HasValue = true
				entry.EqStart = eq.Start
				// Consume value expression until `,` or `}` or newline
				valEnd := eq.End
				for p.peek().Kind != TokEOF && p.peek().Kind != TokComma && p.peek().Kind != TokRBrace {
					next, nextIdx := p.peekSig(0)
					if next.Kind == TokComma || next.Kind == TokRBrace || next.Kind == TokEOF {
						break
					}
					if p.hasNewlineBetween(valEnd, next.Start) && valEnd != eq.End {
						break
					}
					p.pos = nextIdx + 1
					valEnd = next.End
				}
				entry.End = valEnd
			}

			body.Entries = append(body.Entries, entry)
			continue
		}
		p.advance()
	}

	end := body.End
	if p.peek().Kind == TokRBrace {
		closeTok := p.advance()
		body.End = closeTok.End
		end = closeTok.End
	}
	return &EnumDecl{
		Name:  p.text(nameTok),
		Body:  body,
		Start: startTok.Start,
		End:   end,
	}
}

func (p *qmlParser) parseDottedMember() Node {
	startTok := p.advance() // first ident
	nameStart := startTok.Start
	nameEnd := startTok.End
	lastSeg := p.text(startTok)

	for {
		dot, _ := p.peekSig(0)
		if dot.Kind != TokDot {
			break
		}
		seg, segIdx := p.peekSig(1)
		if seg.Kind != TokIdent {
			break
		}
		p.pos = segIdx + 1
		nameEnd = seg.End
		lastSeg = p.text(seg)
	}

	fullName := p.source[nameStart:nameEnd]
	next, nextIdx := p.peekSig(0)

	// Modifier binding: `Behavior on width { ... }` or `NumberAnimation on anchors.leftMargin { ... }`
	if next.Kind == TokIdent && p.text(next) == "on" {
		p.pos = nextIdx + 1
		p.skipComments()
		targetStart := p.peek().Start
		targetEnd := targetStart
		if p.peek().Kind == TokIdent {
			t := p.advance()
			targetEnd = t.End
			for {
				dot, _ := p.peekSig(0)
				if dot.Kind != TokDot {
					break
				}
				seg, segIdx := p.peekSig(1)
				if seg.Kind != TokIdent {
					break
				}
				p.pos = segIdx + 1
				targetEnd = seg.End
			}
		}
		p.skipComments()
		if p.peek().Kind == TokLBrace {
			body := p.parseObjectBody(ParentModifierBinding)
			return &ModifierBinding{
				TypeName: fullName,
				Target:   p.source[targetStart:targetEnd],
				Body:     body,
				Start:    nameStart,
				End:      body.End,
			}
		}
		return &ModifierBinding{
			TypeName: fullName,
			Target:   p.source[targetStart:targetEnd],
			Start:    nameStart,
			End:      targetEnd,
		}
	}

	// Child object or grouped property: `<name> { ... }`
	if next.Kind == TokLBrace {
		p.pos = nextIdx
		if startsWithUpper(lastSeg) {
			body := p.parseObjectBody(ParentObjectDef)
			return &ObjectDef{
				TypeName: fullName,
				Body:     body,
				Start:    nameStart,
				End:      body.End,
			}
		}
		body := p.parseObjectBody(ParentGroupedBinding)
		return &GroupedBinding{
			Name:  fullName,
			Body:  body,
			Start: nameStart,
			End:   body.End,
		}
	}

	// Property / signal binding: `<name>: <value>`
	if next.Kind == TokColon {
		p.pos = nextIdx + 1
		ctx := &exprContext{inStatementBlock: false, ownerName: fullName}
		val, valEnd := p.parseBindingValue(ctx, next.End)
		end := max(nameEnd, valEnd)
		if semi, semiIdx := p.peekSig(0); semi.Kind == TokSemicolon && !p.hasNewlineBetween(end, semi.Start) {
			p.pos = semiIdx + 1
			end = semi.End
		}
		return &Binding{
			Name:         fullName,
			NameStart:    nameStart,
			NameEnd:      nameEnd,
			Value:        val,
			NestedBodies: ctx.bodies,
			NestedBlocks: ctx.blocks,
			Ternaries:    ctx.ternaries,
			Start:        nameStart,
			End:          end,
		}
	}

	return nil
}

func (p *qmlParser) parseBindingValue(ctx *exprContext, afterColon int) (Node, int) {
	tok, idx := p.peekSig(0)
	if tok.Kind == TokEOF || tok.Kind == TokRBrace {
		return nil, afterColon
	}
	p.pos = idx

	// Direct `{ ... }` after `:` in QML is a JavaScript statement block.
	if tok.Kind == TokLBrace {
		blk := p.parseStatementBlock()
		ctx.blocks = append(ctx.blocks, blk)
		return blk, blk.End
	}

	// Direct QML object instantiation: `delegate: Item { ... }`, `component: FloatingWindow { ... }`
	if p.looksLikeObjectDef() {
		if obj := p.tryParseObjectDef(ParentObjectDef); obj != nil {
			ctx.bodies = append(ctx.bodies, obj.Body)
			return obj, obj.End
		}
	}

	// Single JS statement in a signal handler without braces: `onClicked: if (x) { ... }`
	if tok.Kind == TokIdent && isSingleBindingStmtKeyword(p.text(tok)) {
		savedPos := p.pos
		stmt := p.parseJSStatement(ctx)
		if stmt != nil {
			return stmt, stmt.Span().End
		}
		p.pos = savedPos
	}

	// General JS expression (including arrays containing QML ObjectDefs, ternaries,
	// parenthesized object literals `({ ... })`, function expressions, arrow functions).
	end := p.parseExpr(ctx, true, false, true)
	return nil, end
}

func isSingleBindingStmtKeyword(word string) bool {
	switch word {
	case "if", "for", "while", "do", "switch", "try", "return", "throw", "const", "let", "var":
		return true
	}
	return false
}

// looksLikeObjectDef reports whether the upcoming non-comment tokens form
// `UpperIdent(.Ident)* {` (with the last segment starting with an uppercase letter).
func (p *qmlParser) looksLikeObjectDef() bool {
	i := 0
	t0, _ := p.peekSig(i)
	if t0.Kind != TokIdent {
		return false
	}
	lastSeg := p.text(t0)
	i++
	for {
		dot, _ := p.peekSig(i)
		if dot.Kind != TokDot {
			break
		}
		seg, _ := p.peekSig(i + 1)
		if seg.Kind != TokIdent {
			return false
		}
		lastSeg = p.text(seg)
		i += 2
	}
	brace, _ := p.peekSig(i)
	return brace.Kind == TokLBrace && startsWithUpper(lastSeg)
}

func (p *qmlParser) skipBalanced(openKind, closeKind TokenKind) int {
	tok := p.advance()
	end := tok.End
	depth := 1
	for depth > 0 && p.peek().Kind != TokEOF {
		t := p.advance()
		switch t.Kind {
		case openKind:
			depth++
		case closeKind:
			depth--
		}
		if t.Kind != TokComment {
			end = t.End
		}
	}
	return end
}

func startsWithUpper(s string) bool {
	if s == "" {
		return false
	}
	r, _ := utf8.DecodeRuneInString(s)
	return unicode.IsUpper(r)
}
