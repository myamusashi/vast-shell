pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme
import qs.Services.Wifi
import qs.Widgets.Shared

Flickable {
    id: root

    required property var    pskDialog

    readonly property string emptyStateText: {
        if (Networking.backend === NetworkBackendType.None)
            return qsTr("NetworkManager backend is unavailable.");
        if (!WifiService.hasAdapter)
            return qsTr("No Wi-Fi adapter detected.");
        if (!WifiService.wifiHardwareEnabled)
            return qsTr("Wi-Fi is disabled by hardware switch or rfkill. Run: rfkill unblock wifi");
        if (!WifiService.nmManaged)
            return qsTr("This Wi-Fi adapter is not managed by NetworkManager.");
        if (WifiService.isAccessPointMode)
            return qsTr("Wi-Fi adapter is currently hosting a Hotspot. Stop Hotspot in Network & Internet settings to join a Wi-Fi network.");
        if (!WifiService.wifiEnabled)
            return qsTr("Turn on Wi-Fi to view nearby networks.");
        if (WifiService.isScanning)
            return qsTr("Scanning for networks…");
        return qsTr("No Wi-Fi networks found.");
    }
    readonly property bool   hasNetworks: WifiService.connectedNetwork !== null || WifiService.savedNetworks.length > 0 || WifiService.availableNetworks.length > 0

    property int             maxListHeight: 320

    signal                   forgetRequested(WifiNetwork targetNetwork)

    Layout.fillWidth: true
    Layout.preferredHeight: Math.min(contentColumn.implicitHeight, root.maxListHeight)
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    contentHeight: contentColumn.implicitHeight
    contentWidth: width
    implicitHeight: contentColumn.implicitHeight
    interactive: contentHeight > height
    ScrollBar.vertical: ScrollBar {
        policy: ScrollBar.AsNeeded
    }

    ColumnLayout {
        id: contentColumn

        spacing: Math.round(Appearance.spacing.small * 0.75)
        width: root.width

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            Layout.topMargin: Appearance.spacing.small
            color: (!WifiService.wifiHardwareEnabled || !WifiService.hasAdapter || !WifiService.nmManaged) ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.normal
            horizontalAlignment: Text.AlignHCenter
            text: root.emptyStateText
            visible: !root.hasNetworks
            wrapMode: Text.WordWrap
        }

        Loader {
            Layout.fillWidth: true
            active: WifiService.connectedNetwork !== null
            visible: active
            sourceComponent: WifiNetworkRow {
                bandText: WifiService.band
                compact: true
                connectivity: WifiService.connectivity
                linkSpeedMbps: WifiService.bitrateMbps
                network: WifiService.connectedNetwork
                showEditAction: false
                showForgetAction: true
                onConnectRequested: target => WifiService.connectNetwork(target, net => root.pskDialog.show(net))
                onDisconnectRequested: target => target.disconnect()
                onForgetRequested: target => root.forgetRequested(target)
            }
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: Appearance.spacing.small * 0.5
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.small
            font.weight: Font.DemiBold
            text: qsTr("Saved networks")
            visible: WifiService.savedNetworks.length > 0
        }

        Repeater {
            model: ScriptModel {
                objectProp: "name"
                values: WifiService.savedNetworks
            }
            delegate: WifiNetworkRow {
                id: savedRow

                required property WifiNetwork modelData

                compact: true
                network: modelData
                showEditAction: false
                showForgetAction: true
                onConnectRequested: target => WifiService.connectNetwork(target, net => root.pskDialog.show(net))
                onDisconnectRequested: target => target.disconnect()
                onForgetRequested: target => root.forgetRequested(target)

                Connections {

                    function onConnectionFailed(reason) {
                        WifiService.notifyConnectionFailed(savedRow.modelData, reason, net => root.pskDialog.show(net), root.pskDialog.network === savedRow.modelData);
                    }

                    target: savedRow.modelData
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: Appearance.spacing.small * 0.5
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.small
            font.weight: Font.DemiBold
            text: qsTr("Available networks")
            visible: WifiService.availableNetworks.length > 0
        }

        Repeater {
            model: ScriptModel {
                objectProp: "name"
                values: WifiService.availableNetworks
            }
            delegate: WifiNetworkRow {
                id: availableRow

                required property WifiNetwork modelData

                compact: true
                network: modelData
                showEditAction: false
                showForgetAction: true
                onConnectRequested: target => WifiService.connectNetwork(target, net => root.pskDialog.show(net))
                onDisconnectRequested: target => target.disconnect()
                onForgetRequested: target => root.forgetRequested(target)

                Connections {

                    function onConnectionFailed(reason) {
                        WifiService.notifyConnectionFailed(availableRow.modelData, reason, net => root.pskDialog.show(net), root.pskDialog.network === availableRow.modelData);
                    }

                    target: availableRow.modelData
                }
            }
        }
    }
}
