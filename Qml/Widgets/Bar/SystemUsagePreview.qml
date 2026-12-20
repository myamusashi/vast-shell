pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Drawer
import qs.Core.States
import qs.Services.Bar

BarPopoverDrawer {
    id: root

    boardHeight: BarPanelSizing.systemUsagePreviewHeight(root.monitor.height - root.barBottom - root.shadowPadding - GlobalStates.reservedBottomSpace)
    boardWidth: BarPanelSizing.systemUsagePreviewWidth(root.monitor.width - 96)
    canShow: !GlobalStates.isSystemMonitorOpen && root.boardHeight > 0 && root.boardWidth > 0
    cutoutId: "systemUsagePreview"
    windowHeight: root.boardHeight + root.shadowPadding
    content: Component {

        SystemUsagePreviewContent {}
    }
}
