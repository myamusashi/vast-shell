pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

import qs.Components.Button
import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Services.Bluetooth
import qs.Services.Theme
import qs.Core.Utils

ClippingWrapperRectangle {
    id: root

    required property var device

    property bool         showBlockAction: false
    property bool         showForgetAction: false
    property bool         showPairActions: false

    signal                blockToggled
    signal                forgetAction
    signal                primaryAction
    signal                secondaryAction

    Layout.alignment: Qt.AlignVCenter
    Layout.fillWidth: true
    border.color: ColorsService.m3Colors.m3OutlineVariant
    border.width: device?.connected ? 1 : 0
    color: device?.connected ? ColorsService.m3Colors.m3PrimaryContainer : "transparent"
    margin: Appearance.margin.small
    radius: Appearance.rounding.large

    RowLayout {
        spacing: Appearance.spacing.small

        Rectangle {
            Layout.preferredHeight: 36
            Layout.preferredWidth: 36
            color: root.device?.connected ? ColorsService.m3Colors.m3Primary : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.1)
            radius: Appearance.rounding.small

            Icon {
                anchors.centerIn: parent
                color: root.device?.connected ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.large
                themedIcon: root.device?.connected ? IconMap.bluetoothConnected : root.device?.pairing ? IconMap.bluetoothSearching : IconMap.bluetooth
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            StyledText {
                id: deviceNameText

                Layout.fillWidth: true
                color: root.device?.connected ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.normal
                font.weight: Font.Medium
                text: BluetoothService.displayName(root.device)

                Tooltip {
                    anchorItem: deviceNameText
                    enabled: deviceNameText.truncated
                    text: deviceNameText.text
                }
            }

            StyledText {
                color: root.device?.connected ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.normal
                text: BluetoothService.stateString(root.device)
            }

            StyledText {
                id: deviceAddressText

                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.small
                text: BluetoothService.addressLine(root.device) + (root.device?.batteryAvailable ? ` · ${Math.round(root.device.battery * 100)}%` : "")
                visible: !!root.device?.address

                Tooltip {
                    anchorItem: deviceAddressText
                    enabled: deviceAddressText.truncated
                    text: deviceAddressText.text
                }
            }
        }

        FloatingButton {
            backgroundRadius: Appearance.rounding.normal
            buttonEnabled: !root.showPairActions || !root.device?.pairing
            color: "transparent"
            disabledTooltipText: qsTr("Pairing in progress…")
            icon.color: root.showPairActions ? ColorsService.m3Colors.m3OnSurfaceVariant : root.showBlockAction ? (root.device?.blocked ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3OnSurfaceVariant) : (root.device?.connected ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3OnSurfaceVariant)
            icon.name: root.showPairActions ? (root.device?.pairing ? "close" : "bluetooth") : root.showBlockAction ? "block" : (root.device?.connected ? "link_off" : "link")
            implicitHeight: 32
            implicitWidth: 32
            tooltipText: root.showPairActions ? qsTr("Pair device") : root.showBlockAction ? (root.device?.blocked ? qsTr("Unblock device") : qsTr("Block device")) : (root.device?.connected ? qsTr("Disconnect") : qsTr("Connect"))
            onClicked: {
                if (root.showBlockAction && !root.showPairActions)
                    root.blockToggled();
                else
                    root.primaryAction();
            }
        }

        Loader {
            active: root.showPairActions && (root.device?.pairing ?? false)
            visible: active
            sourceComponent: FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                color: "transparent"
                icon.name: "close"
                implicitHeight: 32
                implicitWidth: 32
                tooltipText: qsTr("Cancel pairing")
                onClicked: root.secondaryAction()
            }
        }

        Loader {
            active: root.showForgetAction
            visible: active
            sourceComponent: FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                color: "transparent"
                icon.color: root.device?.connected ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3OnSurfaceVariant
                icon.name: "delete"
                implicitHeight: 32
                implicitWidth: 32
                tooltipText: qsTr("Forget device")
                onClicked: root.forgetAction()
            }
        }
    }
}
