package qmlformat

import (
	"strings"
	"testing"

	"github.com/myamusashi/vast-shell/vastctl/internal/qmlformat/parser"
)

func intPtr(v int) *int { return &v }

func TestAlignTextBasicAndNesting(t *testing.T) {
	tests := []struct {
		name string
		src  string
		cfg  Config
		want string
	}{
		{
			name: "shared name column",
			src:  "Item {\n    id: root\n    required property var model\n    signal clicked\n}\n",
			cfg:  DefaultConfig(),
			want: "Item {\n    id: root\n    required property var model\n    signal                clicked\n}\n",
		},
		{
			name: "separate nested bodies",
			src:  "Item {\n    property string outer: \"\"\n    Rectangle {\n        required property int inner: 1\n        property int other: 2\n    }\n}\n",
			cfg:  DefaultConfig(),
			want: "Item {\n    property string outer: \"\"\n\n    Rectangle {\n        required property int inner: 1\n        property int          other: 2\n    }\n}\n",
		},
		{
			name: "comments and blank lines do not break alignment group",
			src:  "Item {\n    property int count: 0\n\n    // a comment\n    property bool visible: true\n}\n",
			cfg:  DefaultConfig(),
			want: "Item {\n    property int  count: 0\n\n    // a comment\n    property bool visible: true\n}\n",
		},
		{
			name: "prefix over maximum_name_column falls back to one space",
			src:  "Item {\n    required property list<SomeVeryLongTypeName> value\n    property int count: 0\n    signal done\n}\n",
			cfg: func() Config {
				c := DefaultConfig()
				c.MaximumNameColumn = intPtr(20)
				return c
			}(),
			want: "Item {\n    required property list<SomeVeryLongTypeName> value\n    property int count: 0\n    signal       done\n}\n",
		},
		{
			name: "body without members untouched",
			src:  "Item {\n    width: 100\n}\n",
			cfg:  DefaultConfig(),
			want: "Item {\n    width: 100\n}\n",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := AlignText(tc.src, tc.cfg); got != tc.want {
				t.Errorf("AlignText mismatch:\ngot:\n%s\nwant:\n%s", got, tc.want)
			}
		})
	}
}

func TestAlignTextOrderingAndSpacingConverge(t *testing.T) {
	src := "import QtQuick\n\nLazyLoader {\n    component: FloatingWindow {\n        Rectangle {\n            clip: true\n            Item {\n                Rectangle {\n                    NavigationRail {\n                        model: [\n                            {\n                            }\n                        ]\n                    }\n                }\n                Rectangle {\n                    color: \"transparent\"\n                    ColumnLayout {\n                        anchors.fill: parent\n                        RowLayout {\n                            FloatingButton {\n                            }\n                            sourceComponent: LockscreenPage {}\n                        }\n                    }\n                }\n            }\n        }\n    }\n}\n"
	cfg := DefaultConfig()
	cfg.SortImports = true
	cfg.NormalizeMembers = true

	once := AlignText(src, cfg)
	twice := AlignText(once, cfg)
	thrice := AlignText(twice, cfg)
	if once != twice {
		t.Fatalf("second run changed output:\nonce:\n%s\ntwice:\n%s", once, twice)
	}
	if twice != thrice {
		t.Fatalf("third run changed output")
	}
}

func TestImportOrdering(t *testing.T) {
	mixed := "import \"../\"\nimport \"Woo/Wii\" as W\nimport qs.Fas.Fo\nimport Qt5Compat.GraphicalEffects\nimport Vast.Utils\nimport Quickshell.Wayland\nimport Quickshell\nimport QtQuick.Layouts\nimport QtQuick\n\nItem {\n    id: root\n}\n"
	want := "import QtQuick\nimport QtQuick.Layouts\nimport Quickshell\nimport Quickshell.Wayland\nimport Qt5Compat.GraphicalEffects\nimport Vast.Utils\n\nimport qs.Fas.Fo\n\nimport \"../\"\nimport \"Woo/Wii\" as W\n\nItem {\n    id: root\n}\n"

	cfg := DefaultConfig()
	cfg.SortImports = true

	got := AlignText(mixed, cfg)
	if got != want {
		t.Fatalf("import ordering mismatch:\ngot:\n%s\nwant:\n%s", got, want)
	}
	if AlignText(got, cfg) != got {
		t.Fatalf("import ordering not idempotent")
	}

	commented := "import Quickshell.Wayland\nimport Quickshell\n// a note\nimport QtQuick.Layouts\nimport QtQuick\n\nItem {}\n"
	wantCommented := "import Quickshell\nimport Quickshell.Wayland\n// a note\nimport QtQuick\nimport QtQuick.Layouts\n\nItem {}\n"
	if got := AlignText(commented, cfg); got != wantCommented {
		t.Errorf("commented imports mismatch:\ngot:\n%s\nwant:\n%s", got, wantCommented)
	}
}

func TestMemberOrderingAndTrailingCommentFix(t *testing.T) {
	orderedCfg := func(excluded ...string) Config {
		c := DefaultConfig()
		c.NormalizeMembers = true
		if excluded != nil {
			c.ExcludedBindings = excluded
		}
		return c
	}

	tests := []struct {
		name string
		src  string
		cfg  Config
		want string
	}{
		{
			name: "classifies every property kind",
			src:  "Item {\n    property int plain: 0\n    readonly property int frozen: 1\n    required property int needed: 2\n    default property list<Item> content: []\n    property alias link: parent.width\n}\n",
			cfg:  orderedCfg(),
			want: "Item {\n    required property int       needed: 2\n\n    readonly property int       frozen: 1\n\n    default property list<Item> content: []\n    property alias              link: parent.width\n    property int                plain: 0\n}\n",
		},
		{
			name: "signals and functions follow properties",
			src:  "Item {\n    function zebra(): void {}\n    signal alpha\n    width: 100\n    property int count: 0\n    function antelope(): void {}\n    signal zebra\n}\n",
			cfg:  orderedCfg(),
			want: "Item {\n    property int count: 0\n\n    signal       alpha\n    signal       zebra\n\n    function     antelope(): void {}\n\n    function     zebra(): void {}\n\n    width: 100\n}\n",
		},
		{
			name: "standalone comment stays between neighbours",
			src:  "Item {\n    property int second: 2\n    // about the first one\n    property int first: 1\n}\n",
			cfg:  orderedCfg(),
			want: "Item {\n    property int second: 2\n    // about the first one\n    property int first: 1\n}\n",
		},
		{
			name: "trailing single-line comment travels with its member (Fix #2)",
			src:  "Item {\n    property int second: 2 // trailing note\n    property int first: 1\n}\n",
			cfg:  orderedCfg(),
			want: "Item {\n    property int first: 1\n    property int second: 2 // trailing note\n}\n",
		},
		{
			name: "excluded binding keeps its slot",
			src:  "Item {\n    property int second: 2\n    id: root\n    property int first: 1\n}\n",
			cfg:  orderedCfg("id"),
			want: "Item {\n    property int second: 2\n    id: root\n    property int first: 1\n}\n",
		},
		{
			name: "custom excluded binding",
			src:  "Item {\n    property int second: 2\n    anchors.fill: parent\n    property int first: 1\n}\n",
			cfg:  orderedCfg("id", "anchors.fill"),
			want: "Item {\n    property int second: 2\n    anchors.fill: parent\n    property int first: 1\n}\n",
		},
		{
			name: "empty exclusions sorts id binding",
			src:  "Item {\n    id: root\n    property int second: 2\n    property int first: 1\n}\n",
			cfg:  orderedCfg([]string{}...),
			want: "Item {\n    property int first: 1\n    property int second: 2\n\n    id: root\n}\n",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got := AlignText(tc.src, tc.cfg)
			if got != tc.want {
				t.Errorf("mismatch:\ngot:\n%s\nwant:\n%s", got, tc.want)
			}
			if AlignText(got, tc.cfg) != got {
				t.Errorf("not idempotent")
			}
		})
	}
}

func TestSpacingRules(t *testing.T) {
	spaceComp := func(src string) string {
		f := parser.Parse(src)
		return ApplyEdits(src, SpaceComponents(src, f))
	}
	spaceFn := func(src string) string {
		f := parser.Parse(src)
		return ApplyEdits(src, SpaceFunctions(src, f))
	}
	spaceAll := func(src string) string {
		f := parser.Parse(src)
		return ApplyEdits(src, SpaceMembers(src, f))
	}

	compCases := []struct {
		name string
		src  string
		want string
	}{
		{
			name: "surrounds component with blank lines",
			src:  "Item {\n    radius: 10\n    Rectangle {\n        color: \"red\"\n    }\n    Item {}\n}\n",
			want: "Item {\n    radius: 10\n\n    Rectangle {\n        color: \"red\"\n    }\n\n    Item {}\n}\n",
		},
		{
			name: "modifier block keeps first component against brace",
			src:  "Item {\n    property int a: 1\n    Behavior on a {\n        NAnim {}\n    }\n}\n",
			want: "Item {\n    property int a: 1\n    Behavior on a {\n        NAnim {}\n    }\n}\n",
		},
		{
			name: "later component in modifier block separated",
			src:  "Item {\n    Behavior on a {\n        NumberAnimation {}\n        NAnim {}\n    }\n}\n",
			want: "Item {\n    Behavior on a {\n        NumberAnimation {}\n\n        NAnim {}\n    }\n}\n",
		},
		{
			name: "comment above component untouched",
			src:  "Item {\n    id: root\n    // box\n    Rectangle {}\n    Item {}\n}\n",
			want: "Item {\n    id: root\n    // box\n    Rectangle {}\n\n    Item {}\n}\n",
		},
		{
			name: "trailing comment travels with component",
			src:  "Item {\n    Rectangle {} // box\n    width: 10\n}\n",
			want: "Item {\n\n    Rectangle {} // box\n\n    width: 10\n}\n",
		},
		{
			name: "trailing multiline comment left as is",
			src:  "Item {\n    Rectangle {} /* multi\n                    line */\n    width: 10\n}\n",
			want: "Item {\n\n    Rectangle {} /* multi\n                    line */\n    width: 10\n}\n",
		},
		{
			name: "shared line untouched",
			src:  "Item {\n    width: 1; Rectangle {}\n}\n",
			want: "Item {\n    width: 1; Rectangle {}\n}\n",
		},
		{
			name: "grouped property block gets blank lines like object def",
			src:  "Text {\n    color: \"white\"\n    font {\n        pixelSize: 12\n    }\n}\n",
			want: "Text {\n    color: \"white\"\n\n    font {\n        pixelSize: 12\n    }\n}\n",
		},
	}

	for _, tc := range compCases {
		t.Run("comp/"+tc.name, func(t *testing.T) {
			if got := spaceComp(tc.src); got != tc.want {
				t.Errorf("got:\n%s\nwant:\n%s", got, tc.want)
			}
		})
	}

	fnCases := []struct {
		name string
		src  string
		want string
	}{
		{
			name: "surrounds function",
			src:  "Item {\n    id: root\n    function open() {\n    }\n    signal done\n}\n",
			want: "Item {\n    id: root\n\n    function open() {\n    }\n\n    signal done\n}\n",
		},
		{
			name: "function expression in binding untouched",
			src:  "Item {\n    property var handler: function(value) {\n        return value + 1\n    }\n}\n",
			want: "Item {\n    property var handler: function(value) {\n        return value + 1\n    }\n}\n",
		},
		{
			name: "function inside JS block untouched",
			src:  "Item {\n    Component.onCompleted: {\n        function inner() {\n        }\n    }\n}\n",
			want: "Item {\n    Component.onCompleted: {\n        function inner() {\n        }\n    }\n}\n",
		},
		{
			name: "trailing comment on previous member still separates function",
			src:  "Item {\n    signal done // note\n    function open() {\n    }\n}\n",
			want: "Item {\n    signal done // note\n\n    function open() {\n    }\n}\n",
		},
		{
			name: "comment block above function untouched",
			src:  "Item {\n    // opens\n    // the thing\n    function open() {\n    }\n}\n",
			want: "Item {\n    // opens\n    // the thing\n    function open() {\n    }\n}\n",
		},
	}

	for _, tc := range fnCases {
		t.Run("fn/"+tc.name, func(t *testing.T) {
			if got := spaceFn(tc.src); got != tc.want {
				t.Errorf("got:\n%s\nwant:\n%s", got, tc.want)
			}
		})
	}

	// Combined dedup
	got := spaceAll("Item {\n    function open() {\n    }\n    Rectangle {}\n}\n")
	want := "Item {\n\n    function open() {\n    }\n\n    Rectangle {}\n}\n"
	if got != want {
		t.Errorf("combined spacing mismatch:\ngot:\n%s\nwant:\n%s", got, want)
	}
}

func TestAssignmentAndEnumAlignment(t *testing.T) {
	tests := []struct {
		name string
		src  string
		cfg  Config
		want string
	}{
		{
			name: "consecutive assignments and declarations",
			src:  "Item {\n    Component.onCompleted: {\n        root.a = 1;\n        const age = 2;\n        root.c = 3;\n    }\n}\n",
			cfg:  DefaultConfig(),
			want: "Item {\n    Component.onCompleted: {\n        root.a    = 1;\n        const age = 2;\n        root.c    = 3;\n    }\n}\n",
		},
		{
			name: "comments and blank lines transparent",
			src:  "Item {\n    Component.onCompleted: {\n        root.a = 1;\n\n        // a comment\n        root.longer = 2;\n\n        root.c = 3;\n    }\n}\n",
			cfg:  DefaultConfig(),
			want: "Item {\n    Component.onCompleted: {\n        root.a      = 1;\n\n        // a comment\n        root.longer = 2;\n\n        root.c      = 3;\n    }\n}\n",
		},
		{
			name: "multi-declarator aligns first operator only",
			src:  "Item {\n    Component.onCompleted: {\n        const astro = 1, loc = 2;\n        root.aMuchLongerName = 3;\n    }\n}\n",
			cfg:  DefaultConfig(),
			want: "Item {\n    Component.onCompleted: {\n        const astro          = 1, loc = 2;\n        root.aMuchLongerName = 3;\n    }\n}\n",
		},
		{
			name: "compound operator breaks run",
			src:  "Item {\n    Component.onCompleted: {\n        let total = 0;\n        total += 1;\n        root.a = 1;\n        root.b = 2;\n    }\n}\n",
			cfg:  DefaultConfig(),
			want: "Item {\n    Component.onCompleted: {\n        let total = 0;\n        total += 1;\n        root.a = 1;\n        root.b = 2;\n    }\n}\n",
		},
		{
			name: "chained assignment pads first operator only",
			src:  "Item {\n    Component.onCompleted: {\n        obj.first = 1;\n        obj.second = obj.third = 2;\n    }\n}\n",
			cfg:  DefaultConfig(),
			want: "Item {\n    Component.onCompleted: {\n        obj.first  = 1;\n        obj.second = obj.third = 2;\n    }\n}\n",
		},
		{
			name: "single-statement if untouched",
			src:  "Item {\n    Component.onCompleted: {\n        root.a      = 1;\n        root.longer = 2;\n        if (ready)\n            root.ready = true;\n        root.c = 3;\n    }\n}\n",
			cfg:  DefaultConfig(),
			want: "Item {\n    Component.onCompleted: {\n        root.a      = 1;\n        root.longer = 2;\n        if (ready)\n            root.ready = true;\n        root.c = 3;\n    }\n}\n",
		},
		{
			name: "nested blocks align independently",
			src:  "Item {\n    Component.onCompleted: {\n        root.outerA = 1;\n        root.outerLonger = 2;\n\n        for (const item of items) {\n            inner.a = 1;\n            inner.longName = 2;\n        }\n    }\n}\n",
			cfg:  DefaultConfig(),
			want: "Item {\n    Component.onCompleted: {\n        root.outerA      = 1;\n        root.outerLonger = 2;\n\n        for (const item of items) {\n            inner.a        = 1;\n            inner.longName = 2;\n        }\n    }\n}\n",
		},
		{
			name: "enum entries with values align and bare entry breaks run",
			src:  "Item {\n    enum Mixed {\n        First,\n        Second = 2,\n        Third = 3\n    }\n}\n",
			cfg:  DefaultConfig(),
			want: "Item {\n    enum Mixed {\n        First,\n        Second = 2,\n        Third  = 3\n    }\n}\n",
		},
		{
			name: "enum comments transparent",
			src:  "Item {\n    enum Level {\n        Low = 1,\n        // the old one\n        High = 10\n    }\n}\n",
			cfg:  DefaultConfig(),
			want: "Item {\n    enum Level {\n        Low  = 1,\n        // the old one\n        High = 10\n    }\n}\n",
		},
		{
			name: "disabled via config",
			src:  "Item {\n    Component.onCompleted: {\n        root.a = 1;\n        root.longer = 2;\n    }\n}\n",
			cfg: func() Config {
				c := DefaultConfig()
				c.AlignAssignments = false
				return c
			}(),
			want: "Item {\n    Component.onCompleted: {\n        root.a = 1;\n        root.longer = 2;\n    }\n}\n",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := AlignText(tc.src, tc.cfg); got != tc.want {
				t.Errorf("mismatch:\ngot:\n%s\nwant:\n%s", got, tc.want)
			}
		})
	}
}

func TestTernarySuggestions(t *testing.T) {
	t.Run("binding helper shape", func(t *testing.T) {
		src := "Item {\n    property string status: loading ? \"Loading current conditions for the selected city\" : error ? \"Error\" : \"Ready\"\n}\n"
		found := CollectTernarySuggestions(src, parser.Parse(src), 60)
		if len(found) != 1 {
			t.Fatalf("got %d suggestions, want 1", len(found))
		}
		if found[0].Line != 2 {
			t.Errorf("line = %d, want 2", found[0].Line)
		}
		if !strings.Contains(found[0].Message, "extract a helper function") {
			t.Errorf("unexpected message: %q", found[0].Message)
		}
		wantCode := "function statusText() {\n    if (loading)\n        return \"Loading current conditions for the selected city\";\n    else if (error)\n        return \"Error\";\n    else\n        return \"Ready\";\n}"
		if found[0].Code != wantCode {
			t.Errorf("code mismatch:\ngot:\n%s\nwant:\n%s", found[0].Code, wantCode)
		}
	})

	t.Run("statement block if/else shape", func(t *testing.T) {
		src := "Item {\n    Component.onCompleted: {\n        root.title = panel === \"weather\" && !loading ? \"Weather panel is loading current conditions\" : \"Other panel\";\n    }\n}\n"
		found := CollectTernarySuggestions(src, parser.Parse(src), 60)
		if len(found) != 1 {
			t.Fatalf("got %d suggestions, want 1", len(found))
		}
		if !strings.Contains(found[0].Message, "if/else chain") {
			t.Errorf("unexpected message: %q", found[0].Message)
		}
		if !strings.HasPrefix(found[0].Code, "if (panel === \"weather\" && !loading)") {
			t.Errorf("unexpected code: %q", found[0].Code)
		}
	})

	t.Run("short ternary ignored and chain reported once", func(t *testing.T) {
		short := "Item {\n    property string status: loading ? \"Loading\" : \"Ready\"\n}\n"
		if got := CollectTernarySuggestions(short, parser.Parse(short), 100); len(got) != 0 {
			t.Errorf("got %d suggestions, want 0", len(got))
		}
		chain := "Item {\n    property string status: a ? \"one long value that pushes this line over the limit\" : b ? \"two\" : c ? \"three\" : \"four\"\n}\n"
		if got := CollectTernarySuggestions(chain, parser.Parse(chain), 60); len(got) != 1 {
			t.Errorf("got %d suggestions, want 1", len(got))
		}
	})
}
