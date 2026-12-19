pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Components.Drawer
import qs.Core.States
import qs.Services
import qs.Services.Bar

Scope {
    id: root

    required property ShellScreen  monitor
    required property ScreenBorder screenBorder
    required property real         targetX
    required property bool         triggerHovered

    readonly property real         barBottom: Math.round(root.screenBorder.topThickness)
    readonly property real         boardHeight: BarPanelSizing.mprisPreviewHeight(root.maxBoardHeight - root.shadowPadding)
    readonly property real         boardWidth: BarPanelSizing.mprisPreviewWidth((root.monitor ? root.monitor.width : 1280) - 96)
    readonly property real         maxBoardHeight: {
        const screenHeight = root.monitor ? root.monitor.height : 720;
        const maxAvailable = Math.max(180 + root.shadowPadding, Math.floor(screenHeight - root.barBottom - GlobalStates.reservedBottomSpace - 24));
        return Math.min(268 + root.shadowPadding, maxAvailable);
    }
    readonly property real         shadowPadding: root.screenBorder.shadowPadding

    BarPopoverDrawer {
        id: popover

        boardHeight: root.boardHeight
        boardWidth: root.boardWidth
        canShow: PlayersService.active !== null
        centerOnTarget: true
        cutoutId: "mprisPreview"
        monitor: root.monitor
        screenBorder: root.screenBorder
        targetX: root.targetX
        triggerHovered: root.triggerHovered
        windowHeight: root.maxBoardHeight
        onOpened: LyricsService.syncPlayback()
        content: Component {

            MprisPreviewContent {
                active: popover.showing
                height: root.boardHeight
                width: root.boardWidth
            }
        }
    }
}
