pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Networking

import qs.Core.Configs
import qs.Core.Utils
import qs.Services
import qs.Services.Bluetooth
import qs.Services.Theme

ColumnLayout {
    id: root

    required property bool        bluetoothOpen
    required property var         connectedWifiNetwork
    required property bool        ethernetOpen
    required property WifiDevice  wifiDevice
    required property bool        wifiOpen
    required property WiredDevice wiredDevice

    readonly property bool        ethernetConnected: (wiredDevice?.state ?? ConnectionState.Disconnected) === ConnectionState.Connected
    readonly property bool        wifiConnected: Networking.wifiEnabled && (connectedWifiNetwork?.connected ?? false)

    signal                        bluetoothClicked
    signal                        ethernetClicked
    signal                        wifiClicked

    Layout.fillWidth: true
    spacing: Appearance.spacing.normal

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.normal

        QuickTileCard {
            Layout.preferredWidth: 0
            iconBackgroundColor: root.ethernetConnected ? ColorsService.m3Colors.m3Primary : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.1)
            iconColor: root.ethernetConnected ? ColorsService.m3Colors.m3OnPrimary : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.38)
            iconName: "settings_ethernet"
            iconSize: Math.round(Appearance.fonts.size.extraLarge * 0.8)
            interactive: !root.ethernetOpen
            subtitle: root.ethernetConnected ? qsTr("Connected") : qsTr("Not Connected")
            subtitleColor: ColorsService.m3Colors.m3OnSurfaceVariant
            subtitleWeight: Font.Normal
            title: qsTr("Ethernet")
            titleBadge: SystemUsageService.statusVPNInterface !== "" ? `(${SystemUsageService.statusVPNInterface})` : ""
            titleColor: ColorsService.m3Colors.m3OnSurface
            titleWeight: Font.Medium
            onClicked: root.ethernetClicked()
        }

        QuickTileCard {
            Layout.preferredWidth: 0
            iconBackgroundColor: root.wifiConnected ? ColorsService.m3Colors.m3Primary : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.1)
            iconColor: root.wifiConnected ? ColorsService.m3Colors.m3OnPrimary : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.38)
            iconName: !root.wifiConnected ? "wifi_off" : WifiUtils.iconFor(root.connectedWifiNetwork.signalStrength, false)
            interactive: !root.wifiOpen
            subtitle: root.wifiConnected ? root.connectedWifiNetwork.name : qsTr("WiFi Disconnected")
            title: qsTr("Internet")
            onClicked: root.wifiClicked()
        }
    }

    QuickTileCard {
        iconBackgroundColor: BluetoothService.hasConnected ? ColorsService.m3Colors.m3Primary : BluetoothService.isPowered ? Qt.alpha(ColorsService.m3Colors.m3Primary, 0.2) : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.1)
        iconColor: BluetoothService.hasConnected ? ColorsService.m3Colors.m3OnPrimary : BluetoothService.isPowered ? ColorsService.m3Colors.m3Primary : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.38)
        iconName: BluetoothService.cardIconName
        interactive: !root.bluetoothOpen
        subtitle: BluetoothService.cardSubtitle
        title: qsTr("Bluetooth")
        onClicked: root.bluetoothClicked()
    }
}
