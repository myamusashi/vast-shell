pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Components.Drawer
import qs.Core.States
import qs.Services.Bar
import qs.Services.Capture

Scope {
    id: root

    required property ShellScreen  monitor
    required property ScreenBorder screenBorder
    required property real         targetX
    required property bool         triggerHovered

    readonly property real         barBottom: Math.round(root.screenBorder.topThickness)
    readonly property real         boardHeight: BarPanelSizing.recordPreviewHeight(root.maxBoardHeight - root.shadowPadding)
    readonly property real         boardWidth: BarPanelSizing.recordPreviewWidth((root.monitor ? root.monitor.width : 1280) - 96)
    readonly property real         maxBoardHeight: {
        const screenHeight = root.monitor ? root.monitor.height : 720;
        const maxAvailable = Math.max(180 + root.shadowPadding, Math.floor(screenHeight - root.barBottom - GlobalStates.reservedBottomSpace - 24));
        return Math.min(236 + root.shadowPadding, maxAvailable);
    }
    readonly property real         shadowPadding: root.screenBorder.shadowPadding

    BarPopoverDrawer {
        id: popover

        boardHeight: root.boardHeight
        boardWidth: root.boardWidth
        canShow: ScreenRecorderService.isRecording
        centerOnTarget: true
        cutoutId: "recordPreview"
        monitor: root.monitor
        screenBorder: root.screenBorder
        targetX: root.targetX
        triggerHovered: root.triggerHovered
        windowHeight: root.maxBoardHeight
        content: Component {

            RecordPreviewContent {
                active: popover.showing
                height: root.boardHeight
                width: root.boardWidth
            }
        }
    }
}
