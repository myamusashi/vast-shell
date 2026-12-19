import QtQuick

Item {
    id: root
    property int plain: 0
    property string text: ""
    property var anything: null
    property bool flag: false
    property real ratio: 1.0
    property color tint: "#ffffff"
    property url target: "https://example.invalid"
    property point origin: Qt.point(0, 0)
    property size dimensions: Qt.size(1, 1)
    property rect area: Qt.rect(0, 0, 1, 1)
    property font font: Qt.font()
    property date moment: new Date()
    property variant legacy: 1
    property MyType custom: MyType.create()
    property list<Item> items: []
    property list<string> names: []
    required property var injected
    readonly property int doubled: plain * 2
    default property list<Item> content: []
    property alias inner: root.width
    property Item nested: Item {
        property int innerCount: 0
    }
    property var block: Item {
        property string deep: "yes"
        signal deepChanged
    }
}