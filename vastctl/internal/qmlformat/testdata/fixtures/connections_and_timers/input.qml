import QtQuick

Item {
    id: root

    required property var target

    property int interval: 1000

    signal triggered

    Connections {
        target: root.target

        function onTriggered() {
            console.log("connected");
        }

        function onValueChanged(newValue) {
            console.log(newValue);
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: true

        onTriggered: root.triggered()
    }

    Binding {
        target: root
        property: "interval"
        value: 250
    }

    Instantiator {
        model: 3
        delegate: QtObject {
            property int index: 0
        }
    }

    Component {
        QtObject {
            property string created: "yes"
        }
    }

    QtObject {
        property string name: "helper"
    }

    Item {
        property string kind: "item"
    }

    Rectangle {
        property int radiusValue: 4
    }

    Text {
        property string content: "hello"
    }

    Image {
        property string sourceName: "image.png"
    }

    MouseArea {
        property bool accepted: true
    }

    FocusScope {
        property bool active: false
    }
}