pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Networking

import qs.Components.Base
import qs.Core.Configs
import qs.Services
import qs.Services.Theme
import qs.Core.Utils

import "../Components"

MonitorCard {
    id: root

    readonly property bool isWiredNetwork: SystemUsageService.statusWiredInterface === "connected" && (Networking.wifiEnabled ?? false)

    title: qsTr("Network")

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.normal

        Icon {
            color: ColorsService.m3Colors.m3Green
            font.pixelSize: Appearance.fonts.size.extraLarge
            themedIcon: root.isWiredNetwork ? IconMap.lan : IconMap.networkWifi
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            StyledText {
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.large
                font.weight: Font.DemiBold
                text: root.isWiredNetwork ? qsTr("Ethernet") : qsTr("Wi-Fi")
            }

            StyledText {
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                text: root.isWiredNetwork ? qsTr("Connected") : qsTr("Signal: -70 dBm")
            }
        }

        MetricBadge {
            accentColor: ColorsService.m3Colors.m3Green
            label: qsTr("Download ↓")
            valueText: root.isWiredNetwork ? SystemUsageService.formatSpeedMiBps(SystemUsageService.wiredDownloadSpeed) : SystemUsageService.formatSpeedMiBps(SystemUsageService.wirelessDownloadSpeed)
        }

        MetricBadge {
            accentColor: ColorsService.m3Colors.m3Primary
            label: qsTr("Upload ↑")
            valueText: root.isWiredNetwork ? SystemUsageService.formatSpeedMiBps(SystemUsageService.wiredUploadSpeed) : SystemUsageService.formatSpeedMiBps(SystemUsageService.wirelessUploadSpeed)
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columnSpacing: Appearance.spacing.large
        columns: 2
        rowSpacing: Appearance.spacing.small

        InfoPair {
            label: qsTr("Status")
            valueText: root.isWiredNetwork ? qsTr("Connected") : qsTr("Disconnected")
        }

        InfoPair {
            label: qsTr("Link speed")
            valueText: (root.isWiredNetwork ? SystemUsageService.wiredLinkSpeed : SystemUsageService.wirelessLinkSpeed) + " Mbps"
        }

        InfoPair {
            label: qsTr("Signal strength")
            valueText: root.isWiredNetwork ? "0 dBm" : "-70 dBm"
        }

        InfoPair {
            label: qsTr("Total wireless download")
            valueText: SystemUsageService.formatUsageMiB(SystemUsageService.totalWirelessDownloadUsage)
        }

        InfoPair {
            label: qsTr("Total wireless upload")
            valueText: SystemUsageService.formatUsageMiB(SystemUsageService.totalWirelessUploadUsage)
        }

        InfoPair {
            label: qsTr("Total wired download")
            valueText: SystemUsageService.formatUsageMiB(SystemUsageService.totalWiredDownloadUsage)
        }

        InfoPair {
            label: qsTr("Total wired upload")
            valueText: SystemUsageService.formatUsageMiB(SystemUsageService.totalWiredUploadUsage)
        }
    }
}
