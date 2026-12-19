package parser

import (
	"testing"
)

func TestParseImportsAndPragmas(t *testing.T) {
	src := `// header
pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick 2.15
import QtQuick.Controls 2.15 as Controls
import qs.Core.Utils
import "../shared" as Shared

Item {
    id: root
}
`
	file := Parse(src)

	var imports []*Import
	for _, ch := range file.Children {
		if im, ok := ch.(*Import); ok {
			imports = append(imports, im)
		}
	}
	if len(imports) != 4 {
		t.Fatalf("got %d imports, want 4", len(imports))
	}
	want := []struct {
		mod string
		rel bool
	}{
		{"QtQuick", false},
		{"QtQuick.Controls", false},
		{"qs.Core.Utils", false},
		{`"../shared"`, true},
	}
	for i, w := range want {
		if imports[i].Module != w.mod || imports[i].IsRelative != w.rel {
			t.Errorf("import[%d] = (%q, rel=%v), want (%q, rel=%v)", i, imports[i].Module, imports[i].IsRelative, w.mod, w.rel)
		}
	}
}

func TestParseMembersAndNestedBodies(t *testing.T) {
	src := `import QtQuick

Item {
    id: root
    required property var model
    readonly property list<Item> items: []
    default property alias content: inner.data
    property font font: Qt.font()
    signal clicked
    signal valueChanged(int newValue)
    function open(): void {
        const a = 1;
        root.longer = 2;
    }

    enum Severity {
        Idle,
        Info = 0,
        Warning = 1
    }

    component Badge: Rectangle {
        property int size: 10
    }

    font {
        pixelSize: 12
    }

    Behavior on width {
        NumberAnimation {
            duration: 100
        }
    }

    PropertyAnimation {
        property: "opacity"
    }

    delegate: Item {
        property string name: ""
    }

    states: [
        State {
            name: "idle"
        }
    ]

    Rectangle {
        id: inner
    }
}
`
	file := Parse(src)
	bodies := CollectObjectBodies(file)
	// Root Item, Badge, font, Behavior on width, NumberAnimation, PropertyAnimation, delegate Item, State, Rectangle = 9
	if len(bodies) != 9 {
		t.Fatalf("got %d object bodies, want 9", len(bodies))
	}

	root := bodies[0]
	var propCount, sigCount, fnCount, enumCount, inlineCount, groupedCount, modCount, objCount, bindingCount int
	for _, ch := range root.Children {
		switch ch.(type) {
		case *PropertyDecl:
			propCount++
		case *SignalDecl:
			sigCount++
		case *FunctionDecl:
			fnCount++
		case *EnumDecl:
			enumCount++
		case *InlineComponent:
			inlineCount++
		case *GroupedBinding:
			groupedCount++
		case *ModifierBinding:
			modCount++
		case *ObjectDef:
			objCount++
		case *Binding:
			bindingCount++
		}
	}
	if propCount != 4 || sigCount != 2 || fnCount != 1 || enumCount != 1 || inlineCount != 1 || groupedCount != 1 || modCount != 1 || objCount != 2 || bindingCount != 3 {
		t.Fatalf("counts = prop:%d sig:%d fn:%d enum:%d inline:%d grouped:%d mod:%d obj:%d bind:%d",
			propCount, sigCount, fnCount, enumCount, inlineCount, groupedCount, modCount, objCount, bindingCount)
	}

	// Verify modifier body parent kind.
	if bodies[3].ParentKind != ParentModifierBinding {
		t.Errorf("Behavior body ParentKind = %v, want ParentModifierBinding", bodies[3].ParentKind)
	}
	if bodies[2].ParentKind != ParentGroupedBinding {
		t.Errorf("font body ParentKind = %v, want ParentGroupedBinding", bodies[2].ParentKind)
	}

	// Verify enum entries.
	enums := CollectEnumBodies(file)
	if len(enums) != 1 || len(enums[0].Entries) != 3 {
		t.Fatalf("got %d enum bodies", len(enums))
	}

	// Verify statement blocks and assignments.
	blocks := CollectStatementBlocks(file)
	if len(blocks) != 1 {
		t.Fatalf("got %d statement blocks, want 1", len(blocks))
	}
	if len(blocks[0].Statements) != 2 {
		t.Fatalf("got %d statements in function body, want 2", len(blocks[0].Statements))
	}
}

func TestParseRegexTemplateAndTernary(t *testing.T) {
	src := "Item {\n" +
		"    property string msg: ok ? `hello ${a / b}` : /foo\\/bar/g.test(x) ? \"yes\" : \"no\"\n" +
		"    Component.onCompleted: {\n" +
		"        const re = /[a-z]+\\/test/i;\n" +
		"        const ratio = (width + height) / 2;\n" +
		"        root.status = ready ? \"go\" : \"wait\";\n" +
		"    }\n" +
		"}\n"

	file := Parse(src)
	ternaries := CollectTernaries(file)
	if len(ternaries) != 2 {
		t.Fatalf("got %d outermost ternaries, want 2", len(ternaries))
	}
	if ternaries[0].InStatementBlock {
		t.Errorf("first ternary should not be in statement block")
	}
	if ternaries[0].OwnerName != "msg" {
		t.Errorf("first ternary OwnerName = %q, want %q", ternaries[0].OwnerName, "msg")
	}
	if ternaries[0].FalseBranch == nil {
		t.Errorf("first ternary should have chained FalseBranch")
	}
	if !ternaries[1].InStatementBlock {
		t.Errorf("second ternary should be in statement block")
	}

	blocks := CollectStatementBlocks(file)
	if len(blocks) != 1 {
		t.Fatalf("got %d statement blocks, want 1", len(blocks))
	}
	if len(blocks[0].Statements) != 3 {
		t.Fatalf("got %d statements, want 3", len(blocks[0].Statements))
	}
}
