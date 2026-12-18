pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

import qs.Components.Base
import qs.Core.Configs
import qs.Services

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
            delegate: PreviewCell {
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

    component PreviewCell: StyledRect {
        id: cell

        required property int index
        required property var toplevel

        property var          toplevelData: toplevel?.lastIpcObject
        property Toplevel     waylandHandle: toplevel?.wayland ?? null // qmllint disable

        border.color: Colours.m3Colors.m3OutlineVariant
        border.width: 1
        clip: true
        color: Colours.m3Colors.m3SurfaceContainerHigh
        implicitHeight: root.previewState.cellSize
        implicitWidth: root.previewState.cellSize
        radius: Appearance.rounding.small

        ScreencopyView {
            anchors.centerIn: parent
            captureSource: root.captureActive ? cell.waylandHandle : null
            constraintSize: Qt.size(cell.width - Appearance.margin.small * 2, cell.height - Appearance.margin.small * 2)
            height: implicitHeight
            live: false
            opacity: 0.5
            width: implicitWidth
        }

        StyledRect {
            anchors.fill: parent
            color: Colours.m3Colors.m3Primary
            opacity: root.previewState.hoveredIndex === cell.index ? 0.16 : 0.0
            radius: parent.radius
            visible: opacity > 0
            Behavior on opacity {
                NAnim {
                    duration: Appearance.animations.durations.small
                }
            }

            Elevation {
                anchors.fill: parent
                level: 2
                radius: parent.radius
            }
        }

        ColumnLayout {

            function iconForToplevel(toplevel: var): string {
                const windowClass = toplevel?.lastIpcObject?.class;
                if (!windowClass)
                    return "";

                const entry = DesktopEntries.heuristicLookup(windowClass);
                if (!entry?.icon)
                    return "";

                return Quickshell.iconPath(entry.icon, true);
            }

            anchors {
                left: parent.left
                leftMargin: Appearance.margin.small
                right: parent.right
                rightMargin: Appearance.margin.small
                verticalCenter: parent.verticalCenter
            }

            spacing: 2

            IconImage {
                Layout.alignment: Qt.AlignCenter
                asynchronous: false
                backer.cache: true
                implicitSize: Math.round(Appearance.fonts.size.large * 1.5)
                source: parent.iconForToplevel(cell?.toplevelData)
                visible: source !== ""
            }

            StyledText {
                Layout.alignment: Qt.AlignCenter
                Layout.fillWidth: true
                color: Colours.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.small
                horizontalAlignment: Text.AlignHCenter
                maximumLineCount: 2
                text: cell?.toplevelData?.title ?? ""
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.Wrap
            }
        }
    }
}
