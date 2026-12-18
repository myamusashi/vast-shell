pragma ComponentBehavior: Bound

import QtQuick

import qs.Services

Rectangle {
    id: root

    readonly property real ratio: BrightnessService.value / (BrightnessService.maxValue || 1)

    property int           segmentCount: 20
    property int           segmentMargins: 1
    property int           segmentSpacing: 1

    signal                 interactEnded
    signal                 interactStarted

    function               commitFromX(x: real): void {
        const usable  = width - segmentMargins * 2;
        const clamped = Math.max(segmentMargins, Math.min(width - segmentMargins, x));
        BrightnessService.setBrightness(Math.round(((clamped - segmentMargins) / usable) * BrightnessService.maxValue));
    }

    color: "black"
    implicitHeight: 15
    implicitWidth: segmentCount * 10 + Math.max(0, segmentCount - 1) * segmentSpacing + segmentMargins * 2

    MouseArea {
        id: interactionArea

        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        onCanceled: root.interactEnded()
        onPositionChanged: mouse => {
            if (interactionArea.pressed)
                root.commitFromX(mouse.x);
        }
        onPressed: mouse => {
            root.interactStarted();
            root.commitFromX(mouse.x);
        }
        onReleased: root.interactEnded()
    }

    Item {
        id: pill

        anchors.fill: parent

        Row {
            id: segmentRow

            readonly property int cellWidth: Math.max(1, Math.floor((pill.width - root.segmentMargins * 2 - Math.max(0, root.segmentCount - 1) * root.segmentSpacing) / root.segmentCount))

            anchors.verticalCenter: parent.verticalCenter
            height: Math.max(1, parent.height - root.segmentMargins * 2)
            spacing: root.segmentSpacing
            x: Math.round((pill.width - width) / 2)

            Repeater {
                model: root.segmentCount
                delegate: Item {
                    id: segmentCell

                    required property int index

                    height: segmentRow.height
                    width: segmentRow.cellWidth

                    Rectangle {
                        id: segment

                        readonly property bool isLit: segmentCell.index < litSegments
                        readonly property int  litSegments: Math.round(root.ratio * root.segmentCount)

                        anchors.fill: parent
                        color: isLit ? "white" : "transparent"
                        radius: 0
                    }
                }
            }
        }
    }
}
