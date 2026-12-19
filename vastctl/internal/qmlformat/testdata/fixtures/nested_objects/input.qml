import QtQuick

Rectangle {
    id: root
    required property var model

    property string outerName: "outer"

    function outerFunction(): void {
        console.log("outer");
    }

    signal outerSignal

    Item {
        id: middle
        property int middleCount: 0
        property string middleName: "middle"
        signal middleSignal
        function middleFunction(): void {
        }

        Rectangle {
            id: inner
            readonly property real innerRatio: 0.5
            property alias innerAlias: inner.width
            default property list<Item> extras: []

            Text {
                property string deepest: "leaf"
                property int leafCount: 0
            }
        }
    }
}