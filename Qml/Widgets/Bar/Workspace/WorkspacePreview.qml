pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Components.Drawer
import qs.Core.States
import qs.Services.Bar

Scope {
    id: root

    required property bool         dotHovered
    required property real         dotX
    required property ShellScreen  monitor
    required property ScreenBorder screenBorder
    required property var          toplevels

    readonly property real         barBottom: Math.round(root.screenBorder.topThickness)
    readonly property real         shadowPadding: root.screenBorder.shadowPadding

    WorkspacePreviewState {
        id: wsPreviewState

        maxAvailableHeight: Math.max(160, Math.floor((root.monitor ? root.monitor.height : 720) - root.barBottom - GlobalStates.reservedBottomSpace - root.shadowPadding - 24))
        maxAvailableWidth: Math.max(160, Math.floor((root.monitor ? root.monitor.width : 1280) - 96))
        toplevels: root.toplevels
    }

    BarPopoverDrawer {
        id: popover

        boardHeight: wsPreviewState.boardHeight
        boardWidth: wsPreviewState.boardWidth
        canShow: wsPreviewState.shownCount > 0
        centerOnTarget: false
        cutoutId: "workspacePreview"
        handleBoardHover: false
        monitor: root.monitor
        screenBorder: root.screenBorder
        targetX: root.dotX
        triggerHovered: root.dotHovered
        windowHeight: wsPreviewState.maxBoardHeight + root.shadowPadding
        onOpened: wsPreviewState.hoveredIndex = -1
        onUnmapped: wsPreviewState.reset()
        content: Component {

            WorkspacePreviewContent {
                anchors.fill: parent
                captureActive: popover.mapped
                previewState: wsPreviewState
                onPointerInsideChanged: inside => popover.setPointerInside(inside)
            }
        }
    }
}
