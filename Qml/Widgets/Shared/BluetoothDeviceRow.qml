pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Button
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Bluetooth
import qs.Services.Theme

ClippingWrapperRectangle {
    id: root

    required property var    device

    readonly property color  actionIconColor: root.isConnected ? ColorsService.m3Colors.m3OnPrimaryContainer : root.isBlocked ? ColorsService.m3Colors.m3OnErrorContainer : ColorsService.m3Colors.m3OnSurfaceVariant
    readonly property int    batteryPercent: BluetoothDeviceFormatter.batteryPercent(root.device)
    readonly property string busyAction: BluetoothService.busyActionFor(root.device)
    readonly property bool   canTapRow: !root.isBlocked && !root.isBusy
    readonly property var    details: {
        void BluetoothService.deviceDetailsRevision;
        return BluetoothService.deviceDetails(root.device);
    }
    readonly property bool   isBlocked: !!(root.device?.blocked)
    readonly property bool   isBusy: root.isConnecting || root.isDisconnecting || root.isPairing
    readonly property bool   isConnected: !root.isBlocked && !!(root.device?.connected)
    readonly property bool   isConnecting: !root.isBlocked && (root.device?.state === BluetoothDeviceState.Connecting || root.busyAction === "connecting") // qmllint disable
    readonly property bool   isDisconnecting: !root.isBlocked && (root.device?.state === BluetoothDeviceState.Disconnecting || root.busyAction === "disconnecting") // qmllint disable
    readonly property bool   isLowBattery: BluetoothDeviceFormatter.isLowBattery(root.device)
    readonly property bool   isPairing: !root.isBlocked && (!!(root.device?.pairing) || root.busyAction === "pairing")
    readonly property color  primaryTextColor: root.isConnected ? ColorsService.m3Colors.m3OnPrimaryContainer : root.isBlocked ? ColorsService.m3Colors.m3OnErrorContainer : ColorsService.m3Colors.m3OnSurface
    readonly property color  secondaryTextColor: root.isConnected ? ColorsService.m3Colors.m3OnPrimaryContainer : root.isBlocked ? ColorsService.m3Colors.m3OnErrorContainer : ColorsService.m3Colors.m3OnSurfaceVariant
    readonly property string subtitleText: BluetoothDeviceFormatter.deviceSubtitle(root.device, root.busyAction, !!(root.details?.hasRssi), root.details?.rssi ?? 0, root.compact)

    property bool            compact: false
    property bool            detailsExpanded: false
    property bool            showBlockAction: false
    property bool            showDetailsAction: false
    property bool            showForgetAction: false
    property bool            showPairActions: false

    signal                   blockToggled
    signal                   detailsToggled
    signal                   forgetAction
    signal                   primaryAction
    signal                   secondaryAction

    Layout.alignment: Qt.AlignVCenter
    Layout.fillWidth: true
    border.color: root.isConnected ? ColorsService.m3Colors.m3OutlineVariant : root.isBlocked ? ColorsService.m3Colors.m3Error : "transparent"
    border.width: (root.isConnected || root.isBlocked) ? 1 : 0
    color: {
        if (root.isBlocked)
            return ColorsService.m3Colors.m3ErrorContainer;
        if (root.isConnected)
            return ColorsService.m3Colors.m3PrimaryContainer;
        if (rowTap.pressed && root.canTapRow)
            return ColorsService.m3Colors.m3SurfaceContainerHighest;
        if (rowHover.hovered && root.canTapRow)
            return ColorsService.m3Colors.m3SurfaceContainerHigh;
        return "transparent";
    }
    margin: Appearance.margin.small
    radius: Appearance.rounding.large

    HoverHandler {
        id: rowHover

        cursorShape: root.canTapRow ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    TapHandler {
        id: rowTap

        enabled: root.canTapRow
        onTapped: root.primaryAction()
    }

    RowLayout {
        spacing: Appearance.spacing.small

        Rectangle {
            id: deviceBadge

            Layout.preferredHeight: root.compact ? 32 : 36
            Layout.preferredWidth: root.compact ? 32 : 36
            color: root.isBlocked ? ColorsService.m3Colors.m3Error : root.isConnected ? ColorsService.m3Colors.m3Primary : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.1)
            radius: Appearance.rounding.small

            Icon {
                anchors.centerIn: parent
                color: root.isBlocked ? ColorsService.m3Colors.m3OnError : root.isConnected ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3OnSurface
                font.pixelSize: root.compact ? Appearance.fonts.size.large : Math.round(Appearance.fonts.size.large * 1.15)
                themedIcon: BluetoothDeviceFormatter.deviceIcon(root.device, root.isPairing)
            }

            Tooltip {
                anchorItem: deviceBadge
                text: {
                    if (!root.device)
                        return "";
                    const lines = [];
                    if (BluetoothDeviceFormatter.hasCustomAlias(root.device))
                        lines.push(qsTr("Device: %1").arg(root.device.deviceName));
                    if (root.device.address)
                        lines.push(root.device.address);
                    if (root.details?.hasRssi)
                        lines.push(qsTr("Signal: %1 (%2 dBm)").arg(BluetoothDeviceFormatter.rssiQualityLabel(root.details.rssi)).arg(root.details.rssi));
                    return lines.join(" · ");
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(Appearance.spacing.small * 0.6)

                StyledText {
                    id: deviceNameText

                    Layout.fillWidth: true
                    color: root.primaryTextColor
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: root.isConnected ? Font.DemiBold : Font.Medium
                    text: BluetoothService.displayName(root.device)

                    Tooltip {
                        anchorItem: deviceNameText
                        enabled: deviceNameText.truncated
                        text: deviceNameText.text
                    }
                }

                Icon {
                    id: trustedIcon

                    color: root.secondaryTextColor
                    font.pixelSize: Appearance.fonts.size.normal
                    opacity: 0.85
                    themedIcon: IconMap.verifiedUser
                    visible: root.compact && !root.isBlocked && !!(root.device?.trusted)

                    Tooltip {
                        anchorItem: trustedIcon
                        text: qsTr("Trusted device")
                    }
                }

                Rectangle {
                    id: batteryPill

                    Layout.preferredHeight: 20
                    Layout.preferredWidth: batteryRow.implicitWidth + 10
                    color: root.isLowBattery ? ColorsService.m3Colors.m3ErrorContainer : root.isConnected ? Qt.alpha(ColorsService.m3Colors.m3OnPrimaryContainer, 0.14) : ColorsService.m3Colors.m3SurfaceContainerHigh
                    radius: Appearance.rounding.full
                    visible: root.batteryPercent >= 0 && !root.isBlocked

                    RowLayout {
                        id: batteryRow

                        anchors.centerIn: parent
                        spacing: 2

                        Icon {
                            color: root.isLowBattery ? ColorsService.m3Colors.m3OnErrorContainer : root.primaryTextColor
                            font.pixelSize: Appearance.fonts.size.small
                            themedIcon: BluetoothDeviceFormatter.batteryIcon(root.device ? root.device.battery : 0)
                        }

                        StyledText {
                            color: root.isLowBattery ? ColorsService.m3Colors.m3OnErrorContainer : root.primaryTextColor
                            font.pixelSize: Appearance.fonts.size.small
                            font.weight: Font.DemiBold
                            text: `${root.batteryPercent}%`
                        }
                    }

                    Tooltip {
                        anchorItem: batteryPill
                        text: root.isLowBattery ? qsTr("Low battery: %1%").arg(root.batteryPercent) : qsTr("Battery: %1%").arg(root.batteryPercent)
                    }
                }
            }

            StyledText {
                id: statusText

                Layout.fillWidth: true
                color: root.secondaryTextColor
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.small
                opacity: root.isConnected ? 0.9 : 1.0
                text: root.subtitleText

                Tooltip {
                    anchorItem: statusText
                    enabled: statusText.truncated
                    text: statusText.text
                }
            }

            StyledText {
                id: deviceAddressText

                Layout.fillWidth: true
                color: root.secondaryTextColor
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.small
                opacity: 0.75
                text: {
                    const parts = [];
                    if (root.device?.address)
                        parts.push(root.device.address);
                    if (BluetoothDeviceFormatter.hasCustomAlias(root.device))
                        parts.push(qsTr("Hardware: %1").arg(root.device.deviceName));
                    return parts.join(" · ");
                }
                visible: !root.compact && text !== ""

                Tooltip {
                    anchorItem: deviceAddressText
                    enabled: deviceAddressText.truncated
                    text: deviceAddressText.text
                }
            }
        }

        // Primary action: Connect/Disconnect (paired), Pair (available), or Cancel Pair (while pairing)
        Loader {
            active: !root.isBlocked
            visible: active
            sourceComponent: FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                buttonEnabled: root.isPairing ? true : !root.isBusy
                color: "transparent"
                disabledTooltipText: root.isDisconnecting ? qsTr("Disconnecting…") : qsTr("Connecting…")
                icon.color: root.isPairing ? ColorsService.m3Colors.m3Error : root.actionIconColor
                icon.size: root.compact ? 18 : 20
                icon.themedIcon: root.isPairing ? IconMap.close : (root.isConnecting || root.isDisconnecting) ? IconMap.refresh : root.showPairActions ? IconMap.bluetooth : root.isConnected ? IconMap.linkOff : IconMap.link
                implicitHeight: root.compact ? 28 : 32
                implicitWidth: root.compact ? 28 : 32
                spinning: root.isConnecting || root.isDisconnecting
                tooltipText: root.isPairing ? qsTr("Cancel pairing") : root.showPairActions ? qsTr("Pair & connect") : root.isConnected ? qsTr("Disconnect") : qsTr("Connect")
                onClicked: {
                    if (root.isPairing)
                        root.secondaryAction();
                    else
                        root.primaryAction();
                }
            }
        }

        // Unblock or Block quick button when explicitly requested
        Loader {
            active: root.isBlocked || root.showBlockAction
            visible: active
            sourceComponent: FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                color: "transparent"
                icon.color: root.isBlocked ? ColorsService.m3Colors.m3OnErrorContainer : root.actionIconColor
                icon.size: root.compact ? 18 : 20
                icon.themedIcon: IconMap.block
                implicitHeight: root.compact ? 28 : 32
                implicitWidth: root.compact ? 28 : 32
                tooltipText: root.isBlocked ? qsTr("Unblock device") : qsTr("Block device")
                onClicked: root.blockToggled()
            }
        }

        // Expand/collapse inline device details & controls (Settings page)
        Loader {
            active: root.showDetailsAction && !root.isBlocked
            visible: active
            sourceComponent: FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                color: "transparent"
                icon.color: root.actionIconColor
                icon.size: root.compact ? 18 : 20
                icon.themedIcon: root.detailsExpanded ? IconMap.expandLess : IconMap.expandMore
                implicitHeight: root.compact ? 28 : 32
                implicitWidth: root.compact ? 28 : 32
                tooltipText: root.detailsExpanded ? qsTr("Hide device options") : qsTr("Device options & details")
                onClicked: root.detailsToggled()
            }
        }

        // Forget paired device (always routed through parent ConfirmDialog)
        Loader {
            active: root.showForgetAction && !!(root.device?.paired)
            visible: active
            sourceComponent: FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                color: "transparent"
                icon.color: root.actionIconColor
                icon.size: root.compact ? 18 : 20
                icon.themedIcon: IconMap.deleteIcon
                implicitHeight: root.compact ? 28 : 32
                implicitWidth: root.compact ? 28 : 32
                tooltipText: qsTr("Forget device")
                onClicked: root.forgetAction()
            }
        }
    }
}
