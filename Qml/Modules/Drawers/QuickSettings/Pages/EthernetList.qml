pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Networking

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Services
import qs.Services.QuickSettings
import qs.Services.Theme

ColumnLayout {
    id: root

    readonly property bool        isConnected: (wiredDevice?.state ?? ConnectionState.Disconnected) === ConnectionState.Connected
    readonly property WiredDevice wiredDevice: QuickSettingsIndicators.wiredDevice
    readonly property var         wiredNetwork: wiredDevice?.network ?? null // qmllint disable

    spacing: Appearance.spacing.small

    StyledText {
        Layout.alignment: Qt.AlignCenter
        color: ColorsService.m3Colors.m3OnSurface
        font.pixelSize: Math.round(Appearance.fonts.size.large * 1.5)
        font.weight: Font.DemiBold
        text: qsTr("Ethernet")
    }

    StyledText {
        Layout.alignment: Qt.AlignCenter
        color: root.isConnected ? ColorsService.m3Colors.m3Green : ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.medium
        font.weight: Font.DemiBold
        text: root.wiredDevice ? ConnectionState.toString(root.wiredDevice.state) : qsTr("No wired device")
    }

    InfoRow {
        label: qsTr("Interface")
        value: root.wiredDevice?.name ?? "—"
        visible: root.wiredDevice
    }

    InfoRow {
        label: qsTr("Link speed")
        value: root.wiredDevice?.hasLink ? `${root.wiredDevice.linkSpeed} Mbps` : "—"
        visible: root.wiredDevice
    }

    InfoRow {
        label: qsTr("Hardware address")
        value: root.wiredDevice?.address ?? "—"
        visible: root.wiredDevice
    }

    InfoRow {
        label: qsTr("Downloaded today")
        value: SystemUsageService.formatUsageMiB(SystemUsageService.totalWiredDownloadUsage)
        visible: root.isConnected
    }

    InfoRow {
        label: qsTr("VPN")
        value: SystemUsageService.statusVPNInterface
        visible: value !== ""
    }

    RowLayout {
        Layout.fillWidth: true
        visible: root.wiredDevice

        StyledText {
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.normal
            text: qsTr("Autoconnect")
        }

        Item {
            Layout.fillWidth: true
        }

        StyledSwitch {
            Layout.preferredHeight: 32
            Layout.preferredWidth: 52
            checked: root.wiredDevice?.autoconnect ?? false
            onToggled: Qt.callLater(() => {
                if (root.wiredDevice)
                    root.wiredDevice.autoconnect = checked;
            })
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: Math.round(Appearance.spacing.small * 0.5)
        visible: root.wiredDevice && (root.wiredDevice.hasLink || root.wiredDevice.connected)

        ExtendedFloatingButton {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3Primary
            text: qsTr("Connect")
            textColor: ColorsService.m3Colors.m3OnPrimary
            visible: !root.isConnected
            onClicked: root.wiredNetwork?.connect()
        }

        ExtendedFloatingButton {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3Primary
            text: qsTr("Disconnect")
            textColor: ColorsService.m3Colors.m3OnPrimary
            visible: root.isConnected
            onClicked: root.wiredNetwork?.disconnect()
        }
    }

    component InfoRow: Item {
        id: infoRow

        required property string label
        required property string value

        Layout.fillWidth: true
        // The parent layout gets natural sizes independent of the row's assigned width.
        implicitHeight: Math.max(labelText.implicitHeight, valueText.implicitHeight)
        implicitWidth: labelText.implicitWidth + Appearance.spacing.small + valueText.implicitWidth

        StyledText {
            id: labelText

            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.normal
            text: infoRow.label
            width: Math.min(implicitWidth, Math.round(infoRow.width * 0.55))
        }

        StyledText {
            id: valueText

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            color: ColorsService.m3Colors.m3OnSurface
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.normal
            font.weight: Font.Medium
            horizontalAlignment: Text.AlignRight
            text: infoRow.value
            width: Math.max(0, infoRow.width - labelText.width - Appearance.spacing.small)
        }
    }
}
