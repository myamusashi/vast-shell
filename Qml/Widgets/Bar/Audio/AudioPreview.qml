pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Drawer
import qs.Core.States
import qs.Services.Bar

BarPopoverDrawer {
    id: root

    boardHeight: BarPanelSizing.audioPreviewHeight(root.monitor.height - root.barBottom - root.shadowPadding - GlobalStates.reservedBottomSpace)
    boardWidth: BarPanelSizing.audioPreviewWidth(root.monitor.width - 96)
    canShow: root.boardHeight > 0 && root.boardWidth > 0
    cutoutId: "audioPreview"
    windowHeight: root.boardHeight + root.shadowPadding
    content: Component {

        AudioPreviewContent {}
    }
}
