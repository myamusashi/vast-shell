pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Button
import qs.Components.Menu
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services
import qs.Services.Theme

ClippingWrapperRectangle {
    id: root

    required property bool   autostart
    required property string autostartMode
    required property string backend
    required property string backendLabel
    required property bool   busy
    required property bool   canDelete
    required property bool   canEdit
    required property bool   canMaskRuntime
    required property bool   canToggleAutostart
    required property bool   connected
    required property string connectionState
    required property string endpoint
    required property string interfaceName
    required property string ipv4Address
    required property string ipv6Address
    required property string lastError
    required property string name
    required property string profileId
    required property string protocol
    required property string protocolLabel
    required property string readOnlyReason
    required property string unitName
    required property string warpMode

    readonly property bool   isMasked: root.autostartMode === "maskedRuntime"
    readonly property bool   isWarp: root.backend === "warp"
    readonly property color  primaryTextColor: root.connected ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurface
    readonly property color  secondaryTextColor: root.connected ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurfaceVariant
    readonly property string subtitleText: {
        const parts = [VpnService.stateLabel(root.connectionState)];
        if (root.connected && root.ipv4Address !== "")
            parts.push(root.ipv4Address);
        else if (root.connected && root.ipv6Address !== "")
            parts.push(root.ipv6Address);
        else if (root.endpoint !== "")
            parts.push(root.endpoint);
        if (root.interfaceName !== "")
            parts.push(root.interfaceName);
        if (root.autostartMode === "maskedRuntime")
            parts.push(qsTr("Masked (runtime)"));
        else if (root.autostartMode === "managedByNixOs")
            parts.push(root.autostart ? qsTr("Boot: NixOS (on)") : qsTr("Boot: NixOS (off)"));
        else if (root.autostart)
            parts.push(qsTr("Autostart"));
        return parts.join(" · ");
    }

    property bool            compact: false

    signal                   autostartToggled(string targetId, bool enabled)
    signal                   deleteRequested(string targetId, string targetName)
    signal                   editRequested(string targetId)
    signal                   maskToggled(string targetId, bool masked)
    signal                   toggleRequested(string targetId)
    signal                   warpModeSelected(string mode)

    Layout.fillWidth: true
    border.color: root.connected ? ColorsService.m3Colors.m3OutlineVariant : "transparent"
    border.width: root.connected ? 1 : 0
    color: {
        if (root.connected)
            return ColorsService.m3Colors.m3PrimaryContainer;
        if (rowHover.hovered)
            return ColorsService.m3Colors.m3SurfaceContainerHigh;
        return ColorsService.m3Colors.m3SurfaceContainerLow;
    }
    margin: Appearance.margin.small
    radius: Appearance.rounding.large

    HoverHandler {
        id: rowHover
    }

    ColumnLayout {
        spacing: Appearance.spacing.small

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            Rectangle {
                Layout.preferredHeight: root.compact ? 32 : 36
                Layout.preferredWidth: root.compact ? 32 : 36
                color: root.connected ? ColorsService.m3Colors.m3Primary : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.1)
                radius: Appearance.rounding.small

                Icon {
                    anchors.centerIn: parent
                    color: root.connected ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: root.compact ? Appearance.fonts.size.large : Math.round(Appearance.fonts.size.large * 1.15)
                    themedIcon: root.isWarp ? IconMap.cloud : (root.protocol === "wireguard" ? IconMap.security : IconMap.vpnLock)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.spacing.small * 0.6

                    StyledText {
                        id: nameLabel

                        Layout.fillWidth: true
                        color: root.primaryTextColor
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.fonts.size.normal
                        font.weight: Font.Medium
                        text: root.name

                        Tooltip {
                            anchorItem: nameLabel
                            enabled: nameLabel.truncated
                            text: root.name
                        }
                    }

                    StyledRect {
                        color: root.connected ? Qt.alpha(ColorsService.m3Colors.m3Primary, 0.2) : ColorsService.m3Colors.m3SurfaceContainerHighest
                        implicitHeight: badgeText.implicitHeight + 4
                        implicitWidth: badgeText.implicitWidth + 12
                        radius: Appearance.rounding.small
                        visible: !root.compact

                        StyledText {
                            id: badgeText

                            anchors.centerIn: parent
                            color: root.secondaryTextColor
                            font.pixelSize: Appearance.fonts.size.small
                            font.weight: Font.Medium
                            text: `${root.protocolLabel} · ${root.backendLabel}`
                        }
                    }
                }

                StyledText {
                    id: subtitleLabel

                    Layout.fillWidth: true
                    color: root.connectionState === "failed" ? ColorsService.m3Colors.m3Error : root.secondaryTextColor
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.small
                    text: root.subtitleText

                    Tooltip {
                        anchorItem: subtitleLabel
                        enabled: subtitleLabel.truncated || root.readOnlyReason !== ""
                        text: root.readOnlyReason !== "" ? `${root.subtitleText}\n${root.readOnlyReason}` : root.subtitleText
                    }
                }
            }

            FloatingButton {
                size: "compact"
                backgroundRadius: Appearance.rounding.small
                color: "transparent"
                icon.color: root.autostart ? ColorsService.m3Colors.m3Primary : root.secondaryTextColor
                icon.themedIcon: root.autostart ? IconMap.checkCircle : IconMap.powerSettingsNew
                tooltipText: root.autostart ? qsTr("Disable autostart on boot") : qsTr("Enable autostart on boot")
                visible: !root.compact && root.canToggleAutostart
                onClicked: root.autostartToggled(root.profileId, !root.autostart)
            }

            FloatingButton {
                size: "compact"
                backgroundRadius: Appearance.rounding.small
                color: "transparent"
                icon.color: root.isMasked ? ColorsService.m3Colors.m3Error : root.secondaryTextColor
                icon.themedIcon: IconMap.block
                tooltipText: root.isMasked ? qsTr("Unmask systemd unit (runtime)") : qsTr("Mask systemd unit until reboot")
                visible: !root.compact && root.canMaskRuntime && !root.canToggleAutostart
                onClicked: root.maskToggled(root.profileId, !root.isMasked)
            }

            FloatingButton {
                size: "compact"
                backgroundRadius: Appearance.rounding.small
                color: "transparent"
                icon.color: root.secondaryTextColor
                icon.themedIcon: IconMap.edit
                tooltipText: qsTr("Edit VPN profile")
                visible: !root.compact && root.canEdit
                onClicked: root.editRequested(root.profileId)
            }

            FloatingButton {
                size: "compact"
                backgroundRadius: Appearance.rounding.small
                color: "transparent"
                icon.color: root.secondaryTextColor
                icon.themedIcon: IconMap.deleteIcon
                tooltipText: qsTr("Delete VPN profile")
                visible: !root.compact && root.canDelete
                onClicked: root.deleteRequested(root.profileId, root.name)
            }

            StyledSwitch {
                Layout.preferredHeight: 30
                Layout.preferredWidth: 50
                checked: root.connected
                enabled: !root.busy && !root.isMasked
                onToggled: root.toggleRequested(root.profileId)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small
            visible: root.isWarp && !root.compact

            StyledText {
                Layout.fillWidth: true
                color: root.secondaryTextColor
                font.pixelSize: Appearance.fonts.size.small
                text: qsTr("Cloudflare WARP mode")
            }

            DropdownField {
                compact: true
                currentValue: root.warpMode
                model: VpnService.warpModeModel
                textRole: "display"
                valueRole: "value"
                onActivated: index => {
                    const entry = VpnService.warpModeModel[index];
                    if (entry)
                        root.warpModeSelected(entry.value);
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3Error
            font.pixelSize: Appearance.fonts.size.small
            text: root.lastError
            visible: root.lastError !== ""
            wrapMode: Text.WordWrap
        }
    }
}
