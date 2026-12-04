pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.UPower

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services

Item {
    id: root

    required property GreeterColors greeterColors

    readonly property bool          batteryAvailable: UPower.displayDevice.ready && UPower.displayDevice.isLaptopBattery
    readonly property bool          batteryCharging: UPower.displayDevice.state === UPowerDeviceState.Charging
    readonly property int           batteryPercent: batteryAvailable ? Math.round(UPower.displayDevice.percentage * 100) : 100
    readonly property var           connectedWifi: wifiDevice?.networks.values.find(network => network.connected) ?? null
    readonly property bool          ethernetConnected: (wiredDevice?.state ?? ConnectionState.Disconnected) === ConnectionState.Connected
    readonly property string        networkIcon: {
        if (ethernetConnected)
            return "settings_ethernet";
        if (connectedWifi)
            return "wifi";
        return "wifi_off";
    }
    readonly property string        networkLabel: {
        if (ethernetConnected)
            return qsTr("Ethernet");
        if (connectedWifi)
            return connectedWifi.name || qsTr("Wi-Fi");
        return qsTr("Offline");
    }
    readonly property WifiDevice    wifiDevice: Networking.devices.values.find(device => device.type === DeviceType.Wifi) ?? null
    readonly property WiredDevice   wiredDevice: Networking.devices.values.find(device => device.type === DeviceType.Wired) ?? null

    property string                 hostname: ""

    implicitHeight: centerPill.implicitHeight
    implicitWidth: centerPill.implicitWidth
    Behavior on opacity {
        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
        }
    }

    FileView {
        id: hostnameFile

        path: "/etc/hostname"
        onLoaded: root.hostname = text().trim()
    }

    StyledRect {
        id: centerPill

        anchors.centerIn: parent
        border.color: root.greeterColors.pillBorder
        border.width: 1
        color: root.greeterColors.pillBackground
        implicitHeight: statusRow.implicitHeight + Appearance.padding.small * 2
        implicitWidth: statusRow.implicitWidth + Appearance.padding.large * 2
        radius: Appearance.rounding.full

        Elevation {
            anchors.fill: parent
            level: 2
            radius: parent.radius
        }

        RowLayout {
            id: statusRow

            anchors.centerIn: parent
            spacing: Appearance.spacing.normal

            RowLayout {
                spacing: Appearance.spacing.smaller
                visible: root.hostname !== ""

                Icon {
                    color: Colours.m3Colors.m3Primary
                    font.pixelSize: Appearance.fonts.size.normal
                    icon: "computer"
                }

                StyledText {
                    color: Colours.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.small
                    font.weight: Font.Medium
                    text: root.hostname
                }
            }

            Rectangle {
                Layout.preferredHeight: 14
                Layout.preferredWidth: 1
                color: Colours.m3Colors.m3OutlineVariant
                visible: root.hostname !== ""
            }

            StyledRect {
                color: root.greeterColors.warningBackground
                implicitHeight: capsRow.implicitHeight + 4
                implicitWidth: capsRow.implicitWidth + Appearance.padding.small * 2
                radius: Appearance.rounding.full
                visible: KeylockState.capsLock

                RowLayout {
                    id: capsRow

                    anchors.centerIn: parent
                    spacing: 4

                    Icon {
                        color: root.greeterColors.warningText
                        font.pixelSize: Appearance.fonts.size.small
                        icon: "keyboard_capslock"
                    }

                    StyledText {
                        color: root.greeterColors.warningText
                        font.pixelSize: Appearance.fonts.size.small
                        font.weight: Font.DemiBold
                        text: qsTr("CAPS")
                    }
                }
            }

            RowLayout {
                spacing: Appearance.spacing.smaller

                Icon {
                    color: (root.ethernetConnected || root.connectedWifi) ? Colours.m3Colors.m3Primary : Colours.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.normal
                    icon: root.networkIcon
                }

                StyledText {
                    color: Colours.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.small
                    font.weight: Font.Medium
                    text: root.networkLabel
                }
            }

            Rectangle {
                Layout.preferredHeight: 14
                Layout.preferredWidth: 1
                color: Colours.m3Colors.m3OutlineVariant
                visible: root.batteryAvailable
            }

            RowLayout {
                spacing: Appearance.spacing.smaller
                visible: root.batteryAvailable

                Icon {
                    color: root.batteryCharging ? Colours.m3Colors.m3Green : (root.batteryPercent <= 20 ? Colours.m3Colors.m3Error : Colours.m3Colors.m3OnSurface)
                    font.pixelSize: Appearance.fonts.size.normal
                    icon: root.batteryCharging ? "battery_charging_full" : (root.batteryPercent <= 20 ? "battery_alert" : "battery_std")
                }

                StyledText {
                    color: Colours.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.small
                    font.weight: Font.Medium
                    text: `${root.batteryPercent}%`
                }
            }
        }
    }
}
