package parser

// Node is implemented by every structural QML/JS AST node.
type Node interface {
	Span() Span
}

// BodyParentKind records what construct owns an ObjectBody.
type BodyParentKind uint8

const (
	ParentObjectDef BodyParentKind = iota
	ParentModifierBinding
	ParentGroupedBinding
	ParentInlineComponent
)

// File is the root AST node for a QML source file.
type File struct {
	Source   string
	Children []Node
}

func (f *File) Span() Span { return Span{Start: 0, End: len(f.Source)} }

// Comment represents a `// ...` or `/* ... */` comment.
type Comment struct {
	Start       int
	End         int
	IsMultiline bool
}

func (c *Comment) Span() Span { return Span{Start: c.Start, End: c.End} }

// Pragma represents a `pragma ...` directive.
type Pragma struct {
	Start int
	End   int
}

func (p *Pragma) Span() Span { return Span{Start: p.Start, End: p.End} }

// Import represents an `import ...` declaration.
type Import struct {
	Module     string
	IsRelative bool
	Start      int
	End        int
}

func (im *Import) Span() Span { return Span{Start: im.Start, End: im.End} }

// ObjectDef represents a QML object instantiation (`TypeName { ... }`).
type ObjectDef struct {
	TypeName string
	Body     *ObjectBody
	Start    int
	End      int
}

func (o *ObjectDef) Span() Span { return Span{Start: o.Start, End: o.End} }

// ObjectBody represents the `{ ... }` member list of a QML object, grouped property,
// or modifier binding.
type ObjectBody struct {
	ParentKind BodyParentKind
	Children   []Node
	Start      int
	End        int
}

func (b *ObjectBody) Span() Span { return Span{Start: b.Start, End: b.End} }

// InlineComponent represents `component Name: BaseType { ... }`.
type InlineComponent struct {
	Name   string
	Object *ObjectDef
	Start  int
	End    int
}

func (ic *InlineComponent) Span() Span { return Span{Start: ic.Start, End: ic.End} }

// PropertyDecl represents a QML `property` declaration.
type PropertyDecl struct {
	Modifiers    []string
	Name         string
	NameStart    int
	NameEnd      int
	Value        Node
	NestedBodies []*ObjectBody
	NestedBlocks []*StatementBlock
	Ternaries    []*TernaryExpr
	HasError     bool
	Start        int
	End          int
}

func (p *PropertyDecl) Span() Span { return Span{Start: p.Start, End: p.End} }

// SignalDecl represents a QML `signal` declaration.
type SignalDecl struct {
	Name      string
	NameStart int
	NameEnd   int
	HasError  bool
	Start     int
	End       int
}

func (s *SignalDecl) Span() Span { return Span{Start: s.Start, End: s.End} }

// FunctionDecl represents a QML `function` declaration directly in an ObjectBody.
type FunctionDecl struct {
	Name      string
	NameStart int
	NameEnd   int
	Body      *StatementBlock
	HasError  bool
	Start     int
	End       int
}

func (fn *FunctionDecl) Span() Span { return Span{Start: fn.Start, End: fn.End} }

// EnumDecl represents a QML `enum Name { ... }` declaration.
type EnumDecl struct {
	Name  string
	Body  *EnumBody
	Start int
	End   int
}

func (e *EnumDecl) Span() Span { return Span{Start: e.Start, End: e.End} }

// EnumBody holds the `{ ... }` entries and comments of an enum.
type EnumBody struct {
	Entries []Node // *Comment or *EnumEntry
	Start   int
	End     int
}

func (eb *EnumBody) Span() Span { return Span{Start: eb.Start, End: eb.End} }

// EnumEntry represents a single entry inside an EnumBody.
type EnumEntry struct {
	Name     string
	HasValue bool
	EqStart  int
	Start    int
	End      int
}

func (ee *EnumEntry) Span() Span { return Span{Start: ee.Start, End: ee.End} }

// ModifierBinding represents `Behavior on width { ... }` or `NumberAnimation on x { ... }`.
type ModifierBinding struct {
	TypeName string
	Target   string
	Body     *ObjectBody
	Start    int
	End      int
}

func (m *ModifierBinding) Span() Span { return Span{Start: m.Start, End: m.End} }

// GroupedBinding represents `font { ... }` or `anchors { ... }`.
type GroupedBinding struct {
	Name  string
	Body  *ObjectBody
	Start int
	End   int
}

func (g *GroupedBinding) Span() Span { return Span{Start: g.Start, End: g.End} }

// Binding represents a property or signal handler binding (`name: value`).
type Binding struct {
	Name         string
	NameStart    int
	NameEnd      int
	Value        Node
	NestedBodies []*ObjectBody
	NestedBlocks []*StatementBlock
	Ternaries    []*TernaryExpr
	Start        int
	End          int
}

func (b *Binding) Span() Span { return Span{Start: b.Start, End: b.End} }

// RequiredMember represents `required name` (without `property`).
type RequiredMember struct {
	Name  string
	Start int
	End   int
}

func (r *RequiredMember) Span() Span { return Span{Start: r.Start, End: r.End} }

// StatementBlock represents a JavaScript `{ ... }` block.
type StatementBlock struct {
	Statements   []Node // *Comment, *VarDeclStmt, *ExprStmt, *OtherStmt, *StatementBlock
	NestedBodies []*ObjectBody
	NestedBlocks []*StatementBlock
	Ternaries    []*TernaryExpr
	Start        int
	End          int
}

func (sb *StatementBlock) Span() Span { return Span{Start: sb.Start, End: sb.End} }

// VarDeclStmt represents a `const` / `let` / `var` declaration statement.
type VarDeclStmt struct {
	HasInit bool
	EqStart int
	Start   int
	End     int
}

func (v *VarDeclStmt) Span() Span { return Span{Start: v.Start, End: v.End} }

// ExprStmt represents a JavaScript expression statement.
type ExprStmt struct {
	IsPlainAssign bool
	EqStart       int
	Start         int
	End           int
}

func (e *ExprStmt) Span() Span { return Span{Start: e.Start, End: e.End} }

// OtherStmt represents any non-assignment JS statement (if, for, return, etc.) that breaks
// an assignment alignment run.
type OtherStmt struct {
	Start int
	End   int
}

func (o *OtherStmt) Span() Span { return Span{Start: o.Start, End: o.End} }

// TernaryExpr represents a `cond ? whenTrue : whenFalse` expression.
type TernaryExpr struct {
	CondSpan         Span
	TrueSpan         Span
	FalseSpan        Span
	FalseBranch      *TernaryExpr
	InStatementBlock bool
	OwnerName        string
	IsNested         bool
	Start            int
	End              int
}

func (t *TernaryExpr) Span() Span { return Span{Start: t.Start, End: t.End} }

// CollectObjectBodies returns all ObjectBody nodes in pre-order traversal.
func CollectObjectBodies(file *File) []*ObjectBody {
	var out []*ObjectBody
	for _, child := range file.Children {
		collectBodiesFromNode(child, &out)
	}
	return out
}

func collectBodiesFromNode(n Node, out *[]*ObjectBody) {
	switch v := n.(type) {
	case *ObjectDef:
		if v.Body != nil {
			*out = append(*out, v.Body)
			for _, ch := range v.Body.Children {
				collectBodiesFromNode(ch, out)
			}
		}
	case *InlineComponent:
		if v.Object != nil {
			collectBodiesFromNode(v.Object, out)
		}
	case *ModifierBinding:
		if v.Body != nil {
			*out = append(*out, v.Body)
			for _, ch := range v.Body.Children {
				collectBodiesFromNode(ch, out)
			}
		}
	case *GroupedBinding:
		if v.Body != nil {
			*out = append(*out, v.Body)
			for _, ch := range v.Body.Children {
				collectBodiesFromNode(ch, out)
			}
		}
	case *PropertyDecl:
		for _, body := range v.NestedBodies {
			*out = append(*out, body)
			for _, ch := range body.Children {
				collectBodiesFromNode(ch, out)
			}
		}
		for _, blk := range v.NestedBlocks {
			collectBodiesFromBlock(blk, out)
		}
	case *Binding:
		for _, body := range v.NestedBodies {
			*out = append(*out, body)
			for _, ch := range body.Children {
				collectBodiesFromNode(ch, out)
			}
		}
		for _, blk := range v.NestedBlocks {
			collectBodiesFromBlock(blk, out)
		}
	case *FunctionDecl:
		if v.Body != nil {
			collectBodiesFromBlock(v.Body, out)
		}
	}
}

func collectBodiesFromBlock(blk *StatementBlock, out *[]*ObjectBody) {
	for _, body := range blk.NestedBodies {
		*out = append(*out, body)
		for _, ch := range body.Children {
			collectBodiesFromNode(ch, out)
		}
	}
	for _, nested := range blk.NestedBlocks {
		collectBodiesFromBlock(nested, out)
	}
}

// CollectStatementBlocks returns all StatementBlock nodes in pre-order traversal.
func CollectStatementBlocks(file *File) []*StatementBlock {
	var out []*StatementBlock
	for _, child := range file.Children {
		collectBlocksFromNode(child, &out)
	}
	return out
}

func collectBlocksFromNode(n Node, out *[]*StatementBlock) {
	switch v := n.(type) {
	case *ObjectDef:
		if v.Body != nil {
			for _, ch := range v.Body.Children {
				collectBlocksFromNode(ch, out)
			}
		}
	case *InlineComponent:
		if v.Object != nil {
			collectBlocksFromNode(v.Object, out)
		}
	case *ModifierBinding:
		if v.Body != nil {
			for _, ch := range v.Body.Children {
				collectBlocksFromNode(ch, out)
			}
		}
	case *GroupedBinding:
		if v.Body != nil {
			for _, ch := range v.Body.Children {
				collectBlocksFromNode(ch, out)
			}
		}
	case *FunctionDecl:
		if v.Body != nil {
			collectBlocksRecursive(v.Body, out)
		}
	case *PropertyDecl:
		for _, body := range v.NestedBodies {
			for _, ch := range body.Children {
				collectBlocksFromNode(ch, out)
			}
		}
		for _, blk := range v.NestedBlocks {
			collectBlocksRecursive(blk, out)
		}
	case *Binding:
		for _, body := range v.NestedBodies {
			for _, ch := range body.Children {
				collectBlocksFromNode(ch, out)
			}
		}
		for _, blk := range v.NestedBlocks {
			collectBlocksRecursive(blk, out)
		}
	}
}

func collectBlocksRecursive(blk *StatementBlock, out *[]*StatementBlock) {
	*out = append(*out, blk)
	for _, body := range blk.NestedBodies {
		for _, ch := range body.Children {
			collectBlocksFromNode(ch, out)
		}
	}
	for _, nested := range blk.NestedBlocks {
		collectBlocksRecursive(nested, out)
	}
}

// CollectEnumBodies returns all EnumBody nodes in pre-order traversal.
func CollectEnumBodies(file *File) []*EnumBody {
	var out []*EnumBody
	for _, body := range CollectObjectBodies(file) {
		for _, ch := range body.Children {
			if enumDecl, ok := ch.(*EnumDecl); ok && enumDecl.Body != nil {
				out = append(out, enumDecl.Body)
			}
		}
	}
	return out
}

// CollectTernaries returns all non-nested outermost TernaryExpr nodes in source order.
func CollectTernaries(file *File) []*TernaryExpr {
	var out []*TernaryExpr
	for _, child := range file.Children {
		collectTernariesFromNode(child, &out)
	}
	return out
}

func collectTernariesFromNode(n Node, out *[]*TernaryExpr) {
	switch v := n.(type) {
	case *ObjectDef:
		if v.Body != nil {
			for _, ch := range v.Body.Children {
				collectTernariesFromNode(ch, out)
			}
		}
	case *InlineComponent:
		if v.Object != nil {
			collectTernariesFromNode(v.Object, out)
		}
	case *ModifierBinding:
		if v.Body != nil {
			for _, ch := range v.Body.Children {
				collectTernariesFromNode(ch, out)
			}
		}
	case *GroupedBinding:
		if v.Body != nil {
			for _, ch := range v.Body.Children {
				collectTernariesFromNode(ch, out)
			}
		}
	case *PropertyDecl:
		for _, t := range v.Ternaries {
			if !t.IsNested {
				*out = append(*out, t)
			}
		}
		for _, body := range v.NestedBodies {
			for _, ch := range body.Children {
				collectTernariesFromNode(ch, out)
			}
		}
		for _, blk := range v.NestedBlocks {
			collectTernariesFromBlock(blk, out)
		}
	case *Binding:
		for _, t := range v.Ternaries {
			if !t.IsNested {
				*out = append(*out, t)
			}
		}
		for _, body := range v.NestedBodies {
			for _, ch := range body.Children {
				collectTernariesFromNode(ch, out)
			}
		}
		for _, blk := range v.NestedBlocks {
			collectTernariesFromBlock(blk, out)
		}
	case *FunctionDecl:
		if v.Body != nil {
			collectTernariesFromBlock(v.Body, out)
		}
	}
}

func collectTernariesFromBlock(blk *StatementBlock, out *[]*TernaryExpr) {
	for _, t := range blk.Ternaries {
		if !t.IsNested {
			*out = append(*out, t)
		}
	}
	for _, body := range blk.NestedBodies {
		for _, ch := range body.Children {
			collectTernariesFromNode(ch, out)
		}
	}
	for _, nested := range blk.NestedBlocks {
		collectTernariesFromBlock(nested, out)
	}
}
