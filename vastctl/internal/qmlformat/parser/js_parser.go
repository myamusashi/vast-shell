package parser

// parseStatementBlock parses a JavaScript `{ ... }` block, recording direct
// assignment/declaration statements, comments, nested statement blocks, and ternaries.
func (p *qmlParser) parseStatementBlock() *StatementBlock {
	openTok := p.advance() // `{`
	blk := &StatementBlock{Start: openTok.Start, End: openTok.End}
	ctx := &exprContext{inStatementBlock: true}

	for p.peek().Kind != TokEOF && p.peek().Kind != TokRBrace {
		tok := p.peek()
		if tok.Kind == TokComment {
			p.advance()
			blk.Statements = append(blk.Statements, &Comment{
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
		stmt := p.parseJSStatement(ctx)
		if stmt != nil {
			blk.Statements = append(blk.Statements, stmt)
		}
		if p.pos == before {
			p.advance()
		}
	}

	if p.peek().Kind == TokRBrace {
		closeTok := p.advance()
		blk.End = closeTok.End
	}
	blk.NestedBodies = ctx.bodies
	blk.NestedBlocks = ctx.blocks
	blk.Ternaries = ctx.ternaries
	return blk
}

func (p *qmlParser) parseJSStatement(ctx *exprContext) Node {
	p.skipComments()
	tok := p.peek()
	if tok.Kind == TokEOF || tok.Kind == TokRBrace {
		return nil
	}

	if tok.Kind == TokSemicolon {
		p.advance()
		return &OtherStmt{Start: tok.Start, End: tok.End}
	}

	if tok.Kind == TokLBrace {
		nested := p.parseStatementBlock()
		ctx.blocks = append(ctx.blocks, nested)
		return nested
	}

	if tok.Kind == TokIdent {
		switch p.text(tok) {
		case "const", "let", "var":
			return p.parseVarDeclStmt(ctx)
		case "if":
			return p.parseIfStmt(ctx)
		case "for":
			return p.parseForStmt(ctx)
		case "while":
			return p.parseWhileStmt(ctx)
		case "do":
			return p.parseDoWhileStmt(ctx)
		case "switch":
			return p.parseSwitchStmt(ctx)
		case "try":
			return p.parseTryStmt(ctx)
		case "return", "throw":
			return p.parseReturnOrThrowStmt(ctx)
		case "break", "continue":
			return p.parseJumpStmt()
		case "function":
			return p.parseNestedFunctionStmt(ctx)
		case "async":
			if next, _ := p.peekSig(1); next.Kind == TokIdent && p.text(next) == "function" {
				return p.parseNestedFunctionStmt(ctx)
			}
		case "case", "default":
			// Handled inside parseSwitchStmt; guard against stray label.
			p.advance()
			return &OtherStmt{Start: tok.Start, End: tok.End}
		}

		// Labeled statement: `label: stmt`
		if colon, colonIdx := p.peekSig(1); colon.Kind == TokColon {
			p.pos = colonIdx + 1
			inner := p.parseJSStatement(ctx)
			end := colon.End
			if inner != nil {
				end = inner.Span().End
			}
			return &OtherStmt{Start: tok.Start, End: end}
		}
	}

	return p.parseExprStmt(ctx)
}

func (p *qmlParser) parseVarDeclStmt(ctx *exprContext) *VarDeclStmt {
	startTok := p.advance() // const / let / var
	stmt := &VarDeclStmt{Start: startTok.Start, End: startTok.End}

	first := true
	for {
		p.skipComments()
		tok := p.peek()
		if tok.Kind == TokEOF || tok.Kind == TokSemicolon || tok.Kind == TokRBrace {
			break
		}

		// Binding pattern: ident, `{ ... }`, or `[ ... ]`
		switch tok.Kind {
		case TokIdent:
			p.advance()
			stmt.End = tok.End
		case TokLBrace:
			stmt.End = p.skipBalanced(TokLBrace, TokRBrace)
		case TokLBracket:
			stmt.End = p.skipBalanced(TokLBracket, TokRBracket)
		default:
			return stmt
		}

		// Optional TypeScript/QML type annotation `: Type` before `=`
		if colon, colonIdx := p.peekSig(0); colon.Kind == TokColon {
			p.pos = colonIdx + 1
			for {
				t, tIdx := p.peekSig(0)
				if t.Kind == TokAssign || t.Kind == TokComma || t.Kind == TokSemicolon || t.Kind == TokEOF || t.Kind == TokRBrace {
					break
				}
				if p.hasNewlineBetween(stmt.End, t.Start) {
					break
				}
				p.pos = tIdx + 1
				stmt.End = t.End
			}
		}

		// Optional initializer `= expr`
		if eq, eqIdx := p.peekSig(0); eq.Kind == TokAssign {
			p.pos = eqIdx + 1
			if first {
				stmt.HasInit = true
				stmt.EqStart = eq.Start
			}
			stmt.End = p.parseExpr(ctx, true, false, false)
		}

		first = false

		// Additional declarator `, ...`
		if comma, commaIdx := p.peekSig(0); comma.Kind == TokComma {
			p.pos = commaIdx + 1
			stmt.End = comma.End
			continue
		}
		break
	}

	if semi, semiIdx := p.peekSig(0); semi.Kind == TokSemicolon && !p.hasNewlineBetween(stmt.End, semi.Start) {
		p.pos = semiIdx + 1
		stmt.End = semi.End
	}
	return stmt
}

func (p *qmlParser) parseIfStmt(ctx *exprContext) *OtherStmt {
	startTok := p.advance() // `if`
	end := startTok.End
	p.skipComments()
	if p.peek().Kind == TokLParen {
		end = p.parseParenExpr(ctx)
	}
	if body := p.parseJSStatement(ctx); body != nil {
		end = body.Span().End
	}
	if elseTok, elseIdx := p.peekSig(0); elseTok.Kind == TokIdent && p.text(elseTok) == "else" {
		p.pos = elseIdx + 1
		end = elseTok.End
		if elseBody := p.parseJSStatement(ctx); elseBody != nil {
			end = elseBody.Span().End
		}
	}
	return &OtherStmt{Start: startTok.Start, End: end}
}

func (p *qmlParser) parseForStmt(ctx *exprContext) *OtherStmt {
	startTok := p.advance() // `for`
	end := startTok.End
	// Optional `await` (`for await (...)`)
	if aw, awIdx := p.peekSig(0); aw.Kind == TokIdent && p.text(aw) == "await" {
		p.pos = awIdx + 1
		end = aw.End
	}
	p.skipComments()
	if p.peek().Kind == TokLParen {
		end = p.parseForHeader(ctx)
	}
	if body := p.parseJSStatement(ctx); body != nil {
		end = body.Span().End
	}
	return &OtherStmt{Start: startTok.Start, End: end}
}

func (p *qmlParser) parseForHeader(ctx *exprContext) int {
	openTok := p.advance() // `(`
	end := openTok.End
	for p.peek().Kind != TokEOF && p.peek().Kind != TokRParen {
		p.skipComments()
		tok := p.peek()
		if tok.Kind == TokRParen || tok.Kind == TokEOF {
			break
		}
		if tok.Kind == TokSemicolon {
			p.advance()
			end = tok.End
			continue
		}
		if tok.Kind == TokIdent && (p.text(tok) == "const" || p.text(tok) == "let" || p.text(tok) == "var") {
			p.advance()
			continue
		}
		before := p.pos
		end = p.parseExpr(ctx, false, true, false)
		if p.pos == before {
			t := p.advance()
			end = t.End
		}
	}
	if p.peek().Kind == TokRParen {
		closeTok := p.advance()
		end = closeTok.End
	}
	return end
}

func (p *qmlParser) parseWhileStmt(ctx *exprContext) *OtherStmt {
	startTok := p.advance() // `while`
	end := startTok.End
	p.skipComments()
	if p.peek().Kind == TokLParen {
		end = p.parseParenExpr(ctx)
	}
	if body := p.parseJSStatement(ctx); body != nil {
		end = body.Span().End
	}
	return &OtherStmt{Start: startTok.Start, End: end}
}

func (p *qmlParser) parseDoWhileStmt(ctx *exprContext) *OtherStmt {
	startTok := p.advance() // `do`
	end := startTok.End
	if body := p.parseJSStatement(ctx); body != nil {
		end = body.Span().End
	}
	if whileTok, whileIdx := p.peekSig(0); whileTok.Kind == TokIdent && p.text(whileTok) == "while" {
		p.pos = whileIdx + 1
		end = whileTok.End
		p.skipComments()
		if p.peek().Kind == TokLParen {
			end = p.parseParenExpr(ctx)
		}
	}
	if semi, semiIdx := p.peekSig(0); semi.Kind == TokSemicolon && !p.hasNewlineBetween(end, semi.Start) {
		p.pos = semiIdx + 1
		end = semi.End
	}
	return &OtherStmt{Start: startTok.Start, End: end}
}

func (p *qmlParser) parseSwitchStmt(ctx *exprContext) *OtherStmt {
	startTok := p.advance() // `switch`
	end := startTok.End
	p.skipComments()
	if p.peek().Kind == TokLParen {
		end = p.parseParenExpr(ctx)
	}
	p.skipComments()
	if p.peek().Kind != TokLBrace {
		return &OtherStmt{Start: startTok.Start, End: end}
	}
	p.advance() // `{`
	for p.peek().Kind != TokEOF && p.peek().Kind != TokRBrace {
		p.skipComments()
		tok := p.peek()
		if tok.Kind == TokEOF || tok.Kind == TokRBrace {
			break
		}
		if tok.Kind == TokIdent && p.text(tok) == "case" {
			p.advance()
			p.parseExpr(ctx, false, false, false)
			if colon, colonIdx := p.peekSig(0); colon.Kind == TokColon {
				p.pos = colonIdx + 1
			}
			continue
		}
		if tok.Kind == TokIdent && p.text(tok) == "default" {
			p.advance()
			if colon, colonIdx := p.peekSig(0); colon.Kind == TokColon {
				p.pos = colonIdx + 1
			}
			continue
		}
		before := p.pos
		p.parseJSStatement(ctx)
		if p.pos == before {
			p.advance()
		}
	}
	if p.peek().Kind == TokRBrace {
		closeTok := p.advance()
		end = closeTok.End
	}
	return &OtherStmt{Start: startTok.Start, End: end}
}

func (p *qmlParser) parseTryStmt(ctx *exprContext) *OtherStmt {
	startTok := p.advance() // `try`
	end := startTok.End
	p.skipComments()
	if p.peek().Kind == TokLBrace {
		blk := p.parseStatementBlock()
		ctx.blocks = append(ctx.blocks, blk)
		end = blk.End
	}
	if catchTok, catchIdx := p.peekSig(0); catchTok.Kind == TokIdent && p.text(catchTok) == "catch" {
		p.pos = catchIdx + 1
		end = catchTok.End
		p.skipComments()
		if p.peek().Kind == TokLParen {
			end = p.skipBalanced(TokLParen, TokRParen)
		}
		p.skipComments()
		if p.peek().Kind == TokLBrace {
			blk := p.parseStatementBlock()
			ctx.blocks = append(ctx.blocks, blk)
			end = blk.End
		}
	}
	if finTok, finIdx := p.peekSig(0); finTok.Kind == TokIdent && p.text(finTok) == "finally" {
		p.pos = finIdx + 1
		end = finTok.End
		p.skipComments()
		if p.peek().Kind == TokLBrace {
			blk := p.parseStatementBlock()
			ctx.blocks = append(ctx.blocks, blk)
			end = blk.End
		}
	}
	return &OtherStmt{Start: startTok.Start, End: end}
}

func (p *qmlParser) parseReturnOrThrowStmt(ctx *exprContext) *OtherStmt {
	startTok := p.advance() // `return` or `throw`
	end := startTok.End

	next, nextIdx := p.peekSig(0)
	if next.Kind == TokSemicolon {
		p.pos = nextIdx + 1
		return &OtherStmt{Start: startTok.Start, End: next.End}
	}
	if next.Kind != TokEOF && next.Kind != TokRBrace && !p.hasNewlineBetween(end, next.Start) {
		p.pos = nextIdx
		end = p.parseExpr(ctx, true, true, false)
		if semi, semiIdx := p.peekSig(0); semi.Kind == TokSemicolon && !p.hasNewlineBetween(end, semi.Start) {
			p.pos = semiIdx + 1
			end = semi.End
		}
	}
	return &OtherStmt{Start: startTok.Start, End: end}
}

func (p *qmlParser) parseJumpStmt() *OtherStmt {
	startTok := p.advance() // `break` or `continue`
	end := startTok.End
	if label, labelIdx := p.peekSig(0); label.Kind == TokIdent && !p.hasNewlineBetween(end, label.Start) {
		p.pos = labelIdx + 1
		end = label.End
	}
	if semi, semiIdx := p.peekSig(0); semi.Kind == TokSemicolon && !p.hasNewlineBetween(end, semi.Start) {
		p.pos = semiIdx + 1
		end = semi.End
	}
	return &OtherStmt{Start: startTok.Start, End: end}
}

func (p *qmlParser) parseNestedFunctionStmt(ctx *exprContext) *OtherStmt {
	startTok := p.advance() // `function` or `async`
	if p.text(startTok) == "async" {
		p.skipComments()
		p.advance() // `function`
	}
	end := startTok.End
	p.skipComments()
	if p.peek().Kind == TokStar {
		end = p.advance().End
		p.skipComments()
	}
	if p.peek().Kind == TokIdent {
		end = p.advance().End
		p.skipComments()
	}
	if p.peek().Kind == TokLParen {
		end = p.skipBalanced(TokLParen, TokRParen)
		p.skipComments()
	}
	// Optional return type annotation before `{`
	if p.peek().Kind == TokColon {
		p.advance()
		for p.peek().Kind != TokEOF && p.peek().Kind != TokLBrace && p.peek().Kind != TokRBrace {
			t := p.advance()
			if t.Kind != TokComment {
				end = t.End
			}
		}
	}
	p.skipComments()
	if p.peek().Kind == TokLBrace {
		blk := p.parseStatementBlock()
		ctx.blocks = append(ctx.blocks, blk)
		end = blk.End
	}
	return &OtherStmt{Start: startTok.Start, End: end}
}

func (p *qmlParser) parseExprStmt(ctx *exprContext) *ExprStmt {
	p.skipComments()
	startTok := p.peek()
	stmt := &ExprStmt{Start: startTok.Start, End: startTok.End}

	end, isPlainAssign, eqStart := p.parseAssignmentExpr(ctx, true, false, false)
	stmt.End = end
	stmt.IsPlainAssign = isPlainAssign
	stmt.EqStart = eqStart

	// Optional comma-separated expressions (`a = 1, b = 2;`) break single assignment.
	for {
		comma, commaIdx := p.peekSig(0)
		if comma.Kind != TokComma || p.hasNewlineBetween(stmt.End, comma.Start) {
			break
		}
		stmt.IsPlainAssign = false
		p.pos = commaIdx + 1
		stmt.End, _, _ = p.parseAssignmentExpr(ctx, true, false, false)
	}

	if semi, semiIdx := p.peekSig(0); semi.Kind == TokSemicolon && !p.hasNewlineBetween(stmt.End, semi.Start) {
		p.pos = semiIdx + 1
		stmt.End = semi.End
	}
	return stmt
}

// parseExpr parses a JS expression and returns its end byte offset.
func (p *qmlParser) parseExpr(ctx *exprContext, stopAtLineBreak, allowComma, allowQMLObject bool) int {
	end, _, _ := p.parseAssignmentExpr(ctx, stopAtLineBreak, allowQMLObject, false)
	if !allowComma {
		return end
	}
	for {
		comma, commaIdx := p.peekSig(0)
		if comma.Kind != TokComma {
			break
		}
		if stopAtLineBreak && p.hasNewlineBetween(end, comma.Start) {
			break
		}
		p.pos = commaIdx + 1
		end, _, _ = p.parseAssignmentExpr(ctx, stopAtLineBreak, allowQMLObject, false)
	}
	return end
}

// parseAssignmentExpr parses an assignment or arrow expression, returning
// (endByte, isPlainAssign, eqStartByte).
func (p *qmlParser) parseAssignmentExpr(ctx *exprContext, stopAtLineBreak, allowQMLObject, insideTernary bool) (int, bool, int) {
	p.skipComments()

	// Check for arrow functions:
	//   `x => ...`
	//   `async x => ...`
	//   `(...) => ...`
	//   `async (...) => ...`
	if arrowEnd, ok := p.tryParseArrowFunction(ctx, stopAtLineBreak); ok {
		return arrowEnd, false, 0
	}

	_, end, _ := p.parseTernaryExpr(ctx, stopAtLineBreak, allowQMLObject, insideTernary)

	op, opIdx := p.peekSig(0)
	if op.Kind == TokAssign || op.Kind == TokCompoundAsgn {
		if !stopAtLineBreak || !p.hasNewlineBetween(end, op.Start) {
			p.pos = opIdx + 1
			rhsEnd, _, _ := p.parseAssignmentExpr(ctx, stopAtLineBreak, allowQMLObject, insideTernary)
			return rhsEnd, op.Kind == TokAssign, op.Start
		}
	}
	return end, false, 0
}

func (p *qmlParser) tryParseArrowFunction(ctx *exprContext, stopAtLineBreak bool) (int, bool) {
	saved := p.pos
	t0, idx0 := p.peekSig(0)

	// Optional `async`
	isAsync := false
	if t0.Kind == TokIdent && p.text(t0) == "async" {
		t1, idx1 := p.peekSig(1)
		if !p.hasNewlineBetween(t0.End, t1.Start) && (t1.Kind == TokIdent || t1.Kind == TokLParen) {
			isAsync = true
			p.pos = idx1
			t0 = t1
			idx0 = idx1
		}
	}

	// Single-identifier arrow: `x => ...`
	if t0.Kind == TokIdent {
		arrow, arrowIdx := p.peekSig(1)
		if arrow.Kind == TokArrow && !p.hasNewlineBetween(t0.End, arrow.Start) {
			p.pos = arrowIdx + 1
			return p.parseArrowBody(ctx, stopAtLineBreak), true
		}
		p.pos = saved
		return 0, false
	}

	// Parenthesized parameter list arrow: `(...) => ...`
	if t0.Kind == TokLParen {
		p.pos = idx0
		closeEnd := p.skipBalanced(TokLParen, TokRParen)
		arrow, arrowIdx := p.peekSig(0)
		if arrow.Kind == TokArrow && !p.hasNewlineBetween(closeEnd, arrow.Start) {
			p.pos = arrowIdx + 1
			return p.parseArrowBody(ctx, stopAtLineBreak), true
		}
		// Could also have return type annotation `(...): Type => ...`
		if arrow.Kind == TokColon {
			// Scan forward on same line to see if `=>` follows.
			scanIdx := arrowIdx + 1
			prevEnd := arrow.End
			for scanIdx < len(p.tokens) {
				st := p.tokens[scanIdx]
				if st.Kind == TokComment {
					scanIdx++
					continue
				}
				if p.hasNewlineBetween(prevEnd, st.Start) {
					break
				}
				if st.Kind == TokArrow {
					p.pos = scanIdx + 1
					return p.parseArrowBody(ctx, stopAtLineBreak), true
				}
				if st.Kind == TokLBrace || st.Kind == TokSemicolon || st.Kind == TokEOF {
					break
				}
				prevEnd = st.End
				scanIdx++
			}
		}
		_ = isAsync
		p.pos = saved
		return 0, false
	}

	p.pos = saved
	return 0, false
}

func (p *qmlParser) parseArrowBody(ctx *exprContext, stopAtLineBreak bool) int {
	p.skipComments()
	if p.peek().Kind == TokLBrace {
		blk := p.parseStatementBlock()
		ctx.blocks = append(ctx.blocks, blk)
		return blk.End
	}
	end, _, _ := p.parseAssignmentExpr(ctx, stopAtLineBreak, false, false)
	return end
}

// parseTernaryExpr parses a conditional ternary expression (or binary expression if no `?`).
// Returns (startByte, endByte, *TernaryExpr if it was a ternary).
func (p *qmlParser) parseTernaryExpr(ctx *exprContext, stopAtLineBreak, allowQMLObject, insideTernary bool) (int, int, *TernaryExpr) {
	p.skipComments()
	start := p.peek().Start
	end := p.parseBinaryExpr(ctx, 1, stopAtLineBreak, allowQMLObject)

	q, qIdx := p.peekSig(0)
	if q.Kind != TokQuestion {
		return start, end, nil
	}
	p.pos = qIdx + 1

	// True branch: inside ternary, `:` terminates it; newlines are allowed around `?` and `:`.
	p.skipComments()
	trueStart := p.peek().Start
	trueEnd, _, _ := p.parseAssignmentExpr(ctx, false, allowQMLObject, true)

	colon, colonIdx := p.peekSig(0)
	if colon.Kind != TokColon {
		return start, trueEnd, nil
	}
	p.pos = colonIdx + 1

	// False branch: right-associative; check directly if it is a nested ternary.
	p.skipComments()
	falseStart := p.peek().Start
	var falseEnd int
	var falseBranch *TernaryExpr

	if arrowEnd, ok := p.tryParseArrowFunction(ctx, stopAtLineBreak); ok {
		falseEnd = arrowEnd
	} else {
		_, fEnd, fTernary := p.parseTernaryExpr(ctx, stopAtLineBreak, allowQMLObject, true)
		falseEnd = fEnd
		falseBranch = fTernary
		// Handle assignment inside false branch if any.
		if op, opIdx := p.peekSig(0); (op.Kind == TokAssign || op.Kind == TokCompoundAsgn) && (!stopAtLineBreak || !p.hasNewlineBetween(falseEnd, op.Start)) {
			p.pos = opIdx + 1
			falseEnd, _, _ = p.parseAssignmentExpr(ctx, stopAtLineBreak, allowQMLObject, true)
			falseBranch = nil
		}
	}

	tern := &TernaryExpr{
		CondSpan:         Span{Start: start, End: end},
		TrueSpan:         Span{Start: trueStart, End: trueEnd},
		FalseSpan:        Span{Start: falseStart, End: falseEnd},
		FalseBranch:      falseBranch,
		InStatementBlock: ctx.inStatementBlock,
		OwnerName:        ctx.ownerName,
		IsNested:         insideTernary,
		Start:            start,
		End:              falseEnd,
	}
	ctx.ternaries = append(ctx.ternaries, tern)
	return start, falseEnd, tern
}

func binaryPrecedence(tok Token, source string) int {
	switch tok.Kind {
	case TokNullish, TokPipePipe:
		return 1
	case TokAmpAmp:
		return 2
	case TokPipe:
		return 3
	case TokCaret:
		return 4
	case TokAmp:
		return 5
	case TokEq:
		return 6
	case TokLt, TokGt, TokRel:
		return 7
	case TokIdent:
		switch tok.Text(source) {
		case "in", "instanceof", "as":
			return 7
		}
		return 0
	case TokShift:
		return 8
	case TokPlus, TokMinus:
		return 9
	case TokStar, TokSlash, TokPercent:
		return 10
	case TokStarStar:
		return 11
	}
	return 0
}

func (p *qmlParser) parseBinaryExpr(ctx *exprContext, minPrec int, stopAtLineBreak, allowQMLObject bool) int {
	end := p.parseUnaryExpr(ctx, stopAtLineBreak, allowQMLObject)

	for {
		op, opIdx := p.peekSig(0)
		prec := binaryPrecedence(op, p.source)
		if prec < minPrec {
			break
		}
		// Inside a statement block, do not glue `in`/`instanceof` or unary-looking `+`/`-`
		// across a line break if the previous token was already a complete statement?
		// In QML/JS formatting, binary operators on a continuation line (`&&`, `||`, `+`, `-`, etc.)
		// genuinely continue the expression; however `as` / `in` / `instanceof` at start of a new
		// line in an ObjectBody could be an identifier — guard `TokIdent` binary ops on line break.
		if stopAtLineBreak && op.Kind == TokIdent && p.hasNewlineBetween(end, op.Start) {
			break
		}

		p.pos = opIdx + 1
		nextMin := prec + 1
		if op.Kind == TokStarStar {
			nextMin = prec // right-associative
		}
		end = p.parseBinaryExpr(ctx, nextMin, stopAtLineBreak, allowQMLObject)
	}
	return end
}

func (p *qmlParser) parseUnaryExpr(ctx *exprContext, stopAtLineBreak, allowQMLObject bool) int {
	p.skipComments()
	tok := p.peek()
	switch tok.Kind {
	case TokBang, TokTilde, TokPlus, TokMinus, TokIncDec:
		p.advance()
		return p.parseUnaryExpr(ctx, stopAtLineBreak, allowQMLObject)
	case TokIdent:
		switch p.text(tok) {
		case "typeof", "void", "delete", "await":
			// Guard against property/variable named `void` or `delete` followed by `.` or `:` or `)`
			next, _ := p.peekSig(1)
			if next.Kind != TokEOF && next.Kind != TokRParen && next.Kind != TokRBracket &&
				next.Kind != TokRBrace && next.Kind != TokComma && next.Kind != TokSemicolon &&
				next.Kind != TokColon && !p.hasNewlineBetween(tok.End, next.Start) {
				p.advance()
				return p.parseUnaryExpr(ctx, stopAtLineBreak, allowQMLObject)
			}
		case "new":
			p.advance()
			return p.parseUnaryExpr(ctx, stopAtLineBreak, allowQMLObject)
		}
	}
	return p.parsePostfixExpr(ctx, stopAtLineBreak, allowQMLObject)
}

func (p *qmlParser) parsePostfixExpr(ctx *exprContext, stopAtLineBreak, allowQMLObject bool) int {
	end := p.parsePrimaryExpr(ctx, allowQMLObject)

	for {
		next, nextIdx := p.peekSig(0)
		newline := p.hasNewlineBetween(end, next.Start)

		switch next.Kind {
		case TokDot, TokOptChain:
			p.pos = nextIdx + 1
			p.skipComments()
			// Optional chaining call/index: `a?.(...)` or `a?.[...]`
			if p.peek().Kind == TokLParen {
				end = p.parseArgList(ctx)
				continue
			}
			if p.peek().Kind == TokLBracket {
				end = p.parseIndexExpr(ctx)
				continue
			}
			if p.peek().Kind == TokIdent || p.peek().Kind == TokNumber {
				end = p.advance().End
				continue
			}
			end = next.End
		case TokLParen:
			if stopAtLineBreak && newline {
				return end
			}
			p.pos = nextIdx
			end = p.parseArgList(ctx)
		case TokLBracket:
			if stopAtLineBreak && newline {
				return end
			}
			p.pos = nextIdx
			end = p.parseIndexExpr(ctx)
		case TokIncDec:
			if newline {
				return end
			}
			p.pos = nextIdx + 1
			end = next.End
		case TokTemplateNoSub, TokTemplateHead:
			if newline {
				return end
			}
			p.pos = nextIdx
			end = p.parseTemplateLiteral(ctx)
		default:
			return end
		}
	}
}

func (p *qmlParser) parsePrimaryExpr(ctx *exprContext, allowQMLObject bool) int {
	p.skipComments()
	tok := p.peek()

	switch tok.Kind {
	case TokNumber, TokString, TokRegex:
		p.advance()
		return tok.End

	case TokTemplateNoSub, TokTemplateHead:
		return p.parseTemplateLiteral(ctx)

	case TokLParen:
		return p.parseParenExpr(ctx)

	case TokLBracket:
		return p.parseArrayLiteral(ctx, allowQMLObject)

	case TokLBrace:
		return p.parseObjectLiteral(ctx)

	case TokIdent:
		word := p.text(tok)
		if word == "function" {
			return p.parseFunctionExpr(ctx)
		}
		if word == "async" {
			if next, _ := p.peekSig(1); next.Kind == TokIdent && p.text(next) == "function" {
				return p.parseFunctionExpr(ctx)
			}
		}
		if allowQMLObject && p.looksLikeObjectDef() {
			if obj := p.tryParseObjectDef(ParentObjectDef); obj != nil {
				ctx.bodies = append(ctx.bodies, obj.Body)
				return obj.End
			}
		}
		p.advance()
		return tok.End

	default:
		if tok.Kind != TokEOF && tok.Kind != TokRBrace && tok.Kind != TokRParen && tok.Kind != TokRBracket && tok.Kind != TokSemicolon && tok.Kind != TokComma && tok.Kind != TokColon {
			p.advance()
			return tok.End
		}
		return tok.Start
	}
}

func (p *qmlParser) parseTemplateLiteral(ctx *exprContext) int {
	tok := p.advance()
	end := tok.End
	if tok.Kind == TokTemplateNoSub {
		return end
	}
	// tok.Kind == TokTemplateHead
	for {
		p.parseExpr(ctx, false, true, false)
		p.skipComments()
		cont := p.peek()
		if cont.Kind == TokTemplateMiddle {
			p.advance()
			end = cont.End
			continue
		}
		if cont.Kind == TokTemplateTail {
			p.advance()
			return cont.End
		}
		return end
	}
}

func (p *qmlParser) parseParenExpr(ctx *exprContext) int {
	openTok := p.advance() // `(`
	end := openTok.End
	for p.peek().Kind != TokEOF && p.peek().Kind != TokRParen {
		p.skipComments()
		if p.peek().Kind == TokRParen || p.peek().Kind == TokEOF {
			break
		}
		before := p.pos
		end = p.parseExpr(ctx, false, true, false)
		if p.pos == before {
			t := p.advance()
			end = t.End
		}
	}
	if p.peek().Kind == TokRParen {
		closeTok := p.advance()
		end = closeTok.End
	}
	return end
}

func (p *qmlParser) parseArgList(ctx *exprContext) int {
	openTok := p.advance() // `(`
	end := openTok.End
	for p.peek().Kind != TokEOF && p.peek().Kind != TokRParen {
		p.skipComments()
		tok := p.peek()
		if tok.Kind == TokRParen || tok.Kind == TokEOF {
			break
		}
		if tok.Kind == TokEllipsis {
			p.advance()
		}
		before := p.pos
		end = p.parseExpr(ctx, false, false, false)
		if p.pos == before {
			t := p.advance()
			end = t.End
		}
		if comma, commaIdx := p.peekSig(0); comma.Kind == TokComma {
			p.pos = commaIdx + 1
			end = comma.End
		}
	}
	if p.peek().Kind == TokRParen {
		closeTok := p.advance()
		end = closeTok.End
	}
	return end
}

func (p *qmlParser) parseIndexExpr(ctx *exprContext) int {
	openTok := p.advance() // `[`
	end := openTok.End
	for p.peek().Kind != TokEOF && p.peek().Kind != TokRBracket {
		p.skipComments()
		if p.peek().Kind == TokRBracket || p.peek().Kind == TokEOF {
			break
		}
		before := p.pos
		end = p.parseExpr(ctx, false, true, false)
		if p.pos == before {
			t := p.advance()
			end = t.End
		}
	}
	if p.peek().Kind == TokRBracket {
		closeTok := p.advance()
		end = closeTok.End
	}
	return end
}

func (p *qmlParser) parseArrayLiteral(ctx *exprContext, allowQMLObject bool) int {
	openTok := p.advance() // `[`
	end := openTok.End
	for p.peek().Kind != TokEOF && p.peek().Kind != TokRBracket {
		p.skipComments()
		tok := p.peek()
		if tok.Kind == TokRBracket || tok.Kind == TokEOF {
			break
		}
		if tok.Kind == TokComma {
			p.advance()
			end = tok.End
			continue
		}
		if tok.Kind == TokEllipsis {
			p.advance()
		}
		before := p.pos
		end = p.parseExpr(ctx, false, false, allowQMLObject)
		if p.pos == before {
			t := p.advance()
			end = t.End
		}
		if comma, commaIdx := p.peekSig(0); comma.Kind == TokComma {
			p.pos = commaIdx + 1
			end = comma.End
		}
	}
	if p.peek().Kind == TokRBracket {
		closeTok := p.advance()
		end = closeTok.End
	}
	return end
}

func (p *qmlParser) parseObjectLiteral(ctx *exprContext) int {
	openTok := p.advance() // `{`
	end := openTok.End
	for p.peek().Kind != TokEOF && p.peek().Kind != TokRBrace {
		p.skipComments()
		tok := p.peek()
		if tok.Kind == TokRBrace || tok.Kind == TokEOF {
			break
		}
		if tok.Kind == TokComma {
			p.advance()
			end = tok.End
			continue
		}
		// Spread property `{ ...obj }`
		if tok.Kind == TokEllipsis {
			p.advance()
			end = p.parseExpr(ctx, false, false, false)
			continue
		}
		// Computed key `{ [expr]: val }`
		if tok.Kind == TokLBracket {
			end = p.parseIndexExpr(ctx)
			p.skipComments()
			if p.peek().Kind == TokColon {
				p.advance()
				end = p.parseExpr(ctx, false, false, false)
			} else if p.peek().Kind == TokLParen {
				end = p.skipBalanced(TokLParen, TokRParen)
				p.skipComments()
				if p.peek().Kind == TokLBrace {
					blk := p.parseStatementBlock()
					ctx.blocks = append(ctx.blocks, blk)
					end = blk.End
				}
			}
			continue
		}
		// Optional `get` / `set` / `async` prefix for method/accessor
		if tok.Kind == TokIdent && (p.text(tok) == "get" || p.text(tok) == "set" || p.text(tok) == "async") {
			next, _ := p.peekSig(1)
			if next.Kind == TokIdent || next.Kind == TokString || next.Kind == TokNumber || next.Kind == TokLBracket {
				p.advance()
				p.skipComments()
				tok = p.peek()
			}
		}
		// Key: ident / string / number
		if tok.Kind == TokIdent || tok.Kind == TokString || tok.Kind == TokNumber {
			p.advance()
			end = tok.End
			p.skipComments()
			switch p.peek().Kind {
			case TokColon:
				p.advance()
				end = p.parseExpr(ctx, false, false, false)
			case TokLParen:
				// Method shorthand `{ foo(a) { ... } }`
				end = p.skipBalanced(TokLParen, TokRParen)
				p.skipComments()
				if p.peek().Kind == TokLBrace {
					blk := p.parseStatementBlock()
					ctx.blocks = append(ctx.blocks, blk)
					end = blk.End
				}
			}
			continue
		}
		// Fallback advance
		t := p.advance()
		end = t.End
	}
	if p.peek().Kind == TokRBrace {
		closeTok := p.advance()
		end = closeTok.End
	}
	return end
}

func (p *qmlParser) parseFunctionExpr(ctx *exprContext) int {
	startTok := p.advance() // `function` or `async`
	if p.text(startTok) == "async" {
		p.skipComments()
		p.advance() // `function`
	}
	end := startTok.End
	p.skipComments()
	if p.peek().Kind == TokStar {
		end = p.advance().End
		p.skipComments()
	}
	if p.peek().Kind == TokIdent {
		end = p.advance().End
		p.skipComments()
	}
	if p.peek().Kind == TokLParen {
		end = p.skipBalanced(TokLParen, TokRParen)
		p.skipComments()
	}
	if p.peek().Kind == TokColon {
		p.advance()
		for p.peek().Kind != TokEOF && p.peek().Kind != TokLBrace && p.peek().Kind != TokRBrace {
			t := p.advance()
			if t.Kind != TokComment {
				end = t.End
			}
		}
	}
	p.skipComments()
	if p.peek().Kind == TokLBrace {
		blk := p.parseStatementBlock()
		ctx.blocks = append(ctx.blocks, blk)
		end = blk.End
	}
	return end
}
