import QtQuick

Item {
    id: root

    property int stateValue: 0

    states: [
        State {
            name: "idle"
            PropertyChanges {
                target: root
                stateValue: 0
            }
        },
        State {
            name: "busy"
            PropertyChanges {
                target: root
                stateValue: 1
            }
        }
    ]

    transitions: Transition {
        NumberAnimation {
            properties: "stateValue"
            duration: 200
        }
        ColorAnimation {
            duration: 120
        }
        SequentialAnimation {
            PropertyAnimation {
                target: root
                property: "stateValue"
                duration: 50
            }
        }
        ParallelAnimation {
            NumberAnimation {
                properties: "opacity"
                duration: 80
            }
        }
    }

    Behavior on stateValue {
        NumberAnimation {
            duration: 100
        }
    }

    NumberAnimation on stateValue {
        duration: 60
    }

    property int animated: 0

    Behavior on animated {
        NumberAnimation {
            duration: 30
        }
    }

    Behavior on width {
        NumberAnimation {
            duration: 45
        }
    }
}