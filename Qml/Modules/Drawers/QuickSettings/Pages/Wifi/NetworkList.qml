pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking

import qs.Core.Configs
import qs.Core.States
import qs.Services.QuickSettings

ListView {
    id: root

    required property var        pskDialog

    readonly property WifiDevice wifiDevice: QuickSettingsIndicators.wifiDevice

    property int                 maxListHeight: 320

    Layout.fillWidth: true
    Layout.preferredHeight: Math.min(contentHeight, maxListHeight)
    boundsBehavior: Flickable.StopAtBounds
    cacheBuffer: 160
    clip: true
    implicitHeight: contentHeight
    interactive: contentHeight > height
    spacing: Appearance.spacing.small
    Component.onCompleted: QuickSettingsIndicators.syncWifiScanner()
    ScrollBar.vertical: ScrollBar {
        policy: ScrollBar.AsNeeded
    }
    delegate: NetworkDelegate {
        required property var modelData

        network: modelData
        pskDialog: root.pskDialog
        width: root.width
    }
    model: ScriptModel {
        values: QuickSettingsIndicators.sortedWifiNetworks()
    }
    onWifiDeviceChanged: QuickSettingsIndicators.syncWifiScanner()

    Connections {

        function onIsWifiScannerOpenChanged() {
            QuickSettingsIndicators.syncWifiScanner();
        }

        target: GlobalStates
    }
}
