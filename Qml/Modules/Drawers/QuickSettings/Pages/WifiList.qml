pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Core.Configs
import qs.Components.Popup
import qs.Modules.Drawers.QuickSettings.Pages.Wifi
import qs.Widgets.Shared

ZoomPopup {
    id: root

    clipContent: true
    contentMargin: Appearance.margin.normal
    enableScroll: false
    content: ColumnLayout {
        spacing: Appearance.spacing.small
        width: Math.max(0, root.width - root.contentMargin * 2)

        WifiHeader {}

        WifiToggle {
            isVisible: root.isVisible
        }

        NetworkList {
            maxListHeight: Math.max(120, Math.min(320, Math.floor((root.hostItem ? root.hostItem.height : 480) * 0.85) - 180))
            pskDialog: wifiPskDialog
        }
    }

    WifiPskDialog {
        id: wifiPskDialog
    }
}
