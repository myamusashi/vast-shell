pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base
import qs.Components.Tooltip

Row {
    id: root

    property int    buttonHeight: 20
    property int    buttonWidth: 24
    property color  containerColor
    property color  contentColor
    property real   disabledContainerOpacity: 0.10
    property real   disabledContentOpacity: 0.38
    property string iconFontFamily: "Material Symbols Rounded"
    property int    iconSize: 15
    property int    innerCornerRadius: 3
    property var    model: []

    signal          buttonClicked(int index)

    spacing: 1

    Repeater {
        model: root.model
        delegate: Rectangle {
            id: button

            required property int  index
            required property var  modelData

            readonly property real fullRadius: height / 2
            readonly property bool isEnabled: modelData.enabled !== false
            readonly property bool isFirst: index === 0
            readonly property bool isLast: index === root.model.length - 1

            property real          innerRadius: mouseArea.pressed && isEnabled ? fullRadius : root.innerCornerRadius

            bottomLeftRadius: isFirst ? fullRadius : innerRadius
            bottomRightRadius: isLast ? fullRadius : innerRadius
            color: isEnabled ? root.containerColor : Qt.alpha(root.contentColor, root.disabledContainerOpacity)
            implicitHeight: root.buttonHeight
            implicitWidth: root.buttonWidth
            topLeftRadius: isFirst ? fullRadius : innerRadius
            topRightRadius: isLast ? fullRadius : innerRadius
            Behavior on innerRadius {
                NAnim {}
            }

            Rectangle {
                anchors.fill: parent
                bottomLeftRadius: button.bottomLeftRadius
                bottomRightRadius: button.bottomRightRadius
                color: root.contentColor
                opacity: !button.isEnabled ? 0 : mouseArea.pressed ? 0.10 : mouseArea.containsMouse ? 0.08 : 0
                topLeftRadius: button.topLeftRadius
                topRightRadius: button.topRightRadius
                Behavior on opacity {
                    NAnim {}
                }
            }

            Icon {
                anchors.centerIn: parent
                color: root.contentColor
                font.pixelSize: root.iconSize
                icon: button.modelData.icon
                opacity: button.isEnabled ? 1 : root.disabledContentOpacity
            }

            MouseArea {
                id: mouseArea

                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                enabled: button.isEnabled
                hoverEnabled: true
                onClicked: root.buttonClicked(button.index)
            }

            Tooltip {
                anchorItem: button
                text: button.modelData.tooltip ?? ""
            }
        }
    }
}
