import QtQuick

Item {
    id: root

    onClicked: {
        console.log("clicked");
    }

    onCompleted: console.log("completed")

    onWidthChanged: {
        console.log("width changed");
    }

    function onValueChanged(newValue) {
        console.log(newValue);
    }

    Component.onCompleted: {
        console.log("component completed");
    }

    Component.onDestruction: {
        console.log("component destroyed");
    }

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
            root.close();
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: (mouse) => console.log(mouse.x, mouse.y)
        onDoubleClicked: {
            console.log("double");
        }
    }

    property int counter: 0
}