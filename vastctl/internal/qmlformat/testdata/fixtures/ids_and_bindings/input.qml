import QtQuick

Rectangle {
    id: container
    width: 300
    height: 200
    visible: true
    color: "#202020"
    anchors.fill: parent
    anchors.margins: 8
    border.width: 2
    radius: visible ? 4 : 0
    opacity: enabled ? 1.0 : 0.5
    property string label: `value is ${width} by ${height}`
    property int computed: container.width / 2 + (visible ? 1 : 0) - (border.width * 3)
    property string long: "a very long expression that spans " + "several string literals " + "so that qmlformat has something to work with here"

    font {
        family: "Sans"
        pixelSize: 12
    }

    anchors {
        fill: parent
        margins: 4
    }

    Text {
        id: label
        text: container.label
    }
}