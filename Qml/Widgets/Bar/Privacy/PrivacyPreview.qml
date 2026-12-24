pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Drawer
import qs.Core.States
import qs.Services
import qs.Services.Bar

BarPopoverDrawer {
    id: root

    readonly property real maxAvailableHeight: root.monitor.height - root.barBottom - root.shadowPadding - GlobalStates.reservedBottomSpace

    property real          measuredContentHeight: 0

    boardHeight: BarPanelSizing.privacyPreviewHeight(root.measuredContentHeight, root.maxAvailableHeight)
    boardWidth: BarPanelSizing.privacyPreviewWidth(root.monitor.width - 96)
    canShow: PrivacyService.activeAppNames.length > 0 && root.boardHeight > 0 && root.boardWidth > 0
    cutoutId: "privacyPreview"
    windowHeight: BarPanelSizing.privacyPreviewMaxHeight(root.maxAvailableHeight) + root.shadowPadding
    onUnmapped: root.measuredContentHeight = 0
    content: Component {

        PrivacyPreviewContent {
            Component.onCompleted: root.measuredContentHeight = contentHeight
            onContentHeightChanged: root.measuredContentHeight = contentHeight
        }
    }
}
