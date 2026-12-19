import QtQuick

Rectangle {
    id: mixed
    function zebra(): void {}
    signal alpha
    // a note between members
    property int second: 2 // trailing note
    Rectangle {
        property int innerSecond: 1
        property int innerFirst: 0
    }
    signal zebra
    property Item nested: Item {
        property int deepSecond: 1
        required property int deepRequired: 2
    }
    function antelope(): void {}
    property alias content: mixed.width
    default property list<Item> extra: []
    property int first: 1
    readonly property int frozen: 0
    required property int needed: 3
    Behavior on width {}
}
