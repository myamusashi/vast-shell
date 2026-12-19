import QtQuick

Item {
    id: root

    ListModel {
        id: backingModel

        ListElement {
            name: "first"
            value: 1
        }

        ListElement {
            name: "second"
            value: 2
        }
    }

    required property var injectedModel

    Repeater {
        model: backingModel

        delegate: Item {
            property string delegateName: "unnamed"
            property int delegateValue: 0
        }
    }

    ListView {
        model: injectedModel
        delegate: Item {
            property int index: 0
        }
    }

    GridView {
        model: backingModel
        cellWidth: 100
        cellHeight: 50
    }

    Loader {
        sourceComponent: Component {
            Item {
                property string loaded: "yes"
            }
        }
    }

    component Badge: Rectangle {
        property string badgeText: "badge"
        color: "red"
    }

    property var badge: Badge {}
}