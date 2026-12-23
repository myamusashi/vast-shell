pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Drawer
import qs.Core.States
import qs.Services.Bar

BarPopoverDrawer {
    id: root

    readonly property real maxAvailableHeight: root.monitor.height - root.barBottom - root.shadowPadding - GlobalStates.reservedBottomSpace

    boardHeight: BarPanelSizing.systemUsagePreviewHeight(root.maxAvailableHeight)
    boardWidth: BarPanelSizing.systemUsagePreviewWidth(root.monitor.width - 96)
    canShow: !GlobalStates.isSystemMonitorOpen && root.boardHeight > 0 && root.boardWidth > 0
    cutoutId: "systemUsagePreview"
    windowHeight: BarPanelSizing.systemUsagePreviewMaxHeight(root.maxAvailableHeight) + root.shadowPadding
    content: Component {

        SystemUsagePreviewContent {
            active: root.showing
        }
    }
}
