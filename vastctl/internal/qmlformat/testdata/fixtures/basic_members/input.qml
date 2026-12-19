import QtQuick

Item {
    id: root

    required property var model
    property string title: ""
    property int count: 0
    property bool enabled: true

    signal clicked
    signal valueChanged(int newValue)
    signal selectionCleared

    function open(): void {
        console.log("open");
    }

    function close(): void {
        console.log("close");
    }

    width: 200
    height: 100
}