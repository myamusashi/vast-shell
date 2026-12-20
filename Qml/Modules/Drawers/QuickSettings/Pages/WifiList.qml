pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Networking

import qs.Components.Base
import qs.Core.Configs
import qs.Modules.Drawers.QuickSettings.Pages.Wifi
import qs.Services
import qs.Services.Theme
import qs.Widgets.Shared

ColumnLayout {
    id: root

    required property int   maxListHeight

    readonly property alias passwordDialog: wifiPskDialog

    spacing: Appearance.spacing.small

    WifiHeader {}

    WifiToggle {
        isVisible: root.visible
    }

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.small
        text: qsTr("%1 downloaded today").arg(SystemUsageService.formatUsageMiB(SystemUsageService.totalWirelessDownloadUsage))
        visible: Networking.wifiEnabled
    }

    NetworkList {
        maxListHeight: root.maxListHeight
        pskDialog: wifiPskDialog
    }

    WifiPskDialog {
        id: wifiPskDialog
    }
}
