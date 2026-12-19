import QtQuick

Item {
    id: root

    component Badge: Rectangle {
        property string badgeText: "badge"
        readonly property int badgeSize: 24
        property color badgeTint: "red"
        signal badgeClicked
        function badgeReset(): void {
        }
    }

    property var holder: Item {
        property int innerCount: 1
        readonly property string innerName: "x"
    }

    states: [
        State {
            name: "busy"
            PropertyChanges {
                property int stateValue: 1
                target: root
            }
        }
    ]

    ListView {
        delegate: Item {
            property string cellName: "cell"
            required property int index
        }
    }

    Loader {
        sourceComponent: Item {
            property int loaderSize: 1
            signal loaderReady
        }
    }
}