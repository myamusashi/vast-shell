pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Widgets.Shared

Item {
    id: root

    required property bool captureActive
    required property var  previewState

    signal                 cellActivated
    signal                 pointerInsideChanged(bool inside)

    implicitHeight: root.previewState.boardHeight
    implicitWidth: root.previewState.boardWidth

    GridLayout {
        columnSpacing: root.previewState.cellGap
        columns: root.previewState.columns
        rowSpacing: root.previewState.cellGap

        anchors {
            left: parent.left
            margins: root.previewState.cardPadding
            right: parent.right
            top: parent.top
        }

        Repeater {
            model: root.previewState.shownCount
            delegate: ToplevelPreviewCell {
                captureActive: root.captureActive
                cellSize: root.previewState.cellSize
                highlighted: root.previewState.hoveredIndex === index
                toplevel: root.previewState.orderedToplevels[index]
            }
        }
    }

    // Above every cell, so the hover grab can never be taken away.
    MouseArea {
        acceptedButtons: Qt.LeftButton
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        onClicked: mouse => {
            if (root.previewState.activateCell(root.previewState.cellAt(mouse.x, mouse.y)))
                root.cellActivated();
        }
        onContainsMouseChanged: {
            if (containsMouse) {
                root.pointerInsideChanged(true);
            } else {
                root.previewState.hoveredIndex = -1;
                root.pointerInsideChanged(false);
            }
        }
        onPositionChanged: mouse => root.previewState.hoveredIndex = root.previewState.cellAt(mouse.x, mouse.y)
    }
}
