pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Button
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

ClippingWrapperRectangle {
    id: root

    required property WifiNetwork network

    readonly property color       actionIconColor: root.network.connected ? (root.hasConnectivityIssue ? ColorsService.m3Colors.m3OnErrorContainer : ColorsService.m3Colors.m3OnPrimaryContainer) : ColorsService.m3Colors.m3OnSurfaceVariant
    readonly property bool        canTapConnect: !root.network.connected && !root.network.stateChanging
    readonly property bool        hasConnectivityIssue: root.network.connected && (root.connectivity === NetworkConnectivity.Limited || root.connectivity === NetworkConnectivity.Portal || root.connectivity === NetworkConnectivity.None)
    readonly property bool        isSecured: WifiUtils.isSecured(root.network)
    readonly property color       primaryTextColor: root.network.connected ? (root.hasConnectivityIssue ? ColorsService.m3Colors.m3OnErrorContainer : ColorsService.m3Colors.m3OnPrimaryContainer) : ColorsService.m3Colors.m3OnSurface
    readonly property color       secondaryTextColor: root.network.connected ? (root.hasConnectivityIssue ? ColorsService.m3Colors.m3OnErrorContainer : ColorsService.m3Colors.m3OnPrimaryContainer) : ColorsService.m3Colors.m3OnSurfaceVariant
    readonly property string      securityLabel: WifiUtils.securityLabel(root.network.security)
    readonly property int         signalPercent: WifiUtils.signalPercent(root.network.signalStrength)
    readonly property string      subtitleText: {
        if (root.network.state === ConnectionState.Connecting)
            return qsTr("Connecting…");
        if (root.network.state === ConnectionState.Disconnecting)
            return qsTr("Disconnecting…");

        const parts = [];
        if (root.network.connected) {
            const issue = WifiUtils.connectivityShortIssue(root.connectivity);
            parts.push(issue !== "" ? issue : qsTr("Connected"));
            if (root.securityLabel !== "")
                parts.push(root.securityLabel);
            if (root.bandText !== "")
                parts.push(root.bandText);
            if (root.linkSpeedMbps > 0)
                parts.push(qsTr("%1 Mbps").arg(root.linkSpeedMbps));
            return parts.join(" · ");
        }

        if (root.network.known)
            parts.push(qsTr("Saved"));
        if (root.securityLabel !== "")
            parts.push(root.securityLabel);
        parts.push(qsTr("%1%").arg(root.signalPercent));
        return parts.join(" · ");
    }

    property string               bandText: ""
    property bool                 compact: false
    property int                  connectivity: NetworkConnectivity.Unknown
    property int                  linkSpeedMbps: 0
    property bool                 showEditAction: false
    property bool                 showForgetAction: true

    signal                        connectRequested(WifiNetwork targetNetwork)
    signal                        disconnectRequested(WifiNetwork targetNetwork)
    signal                        editRequested(WifiNetwork targetNetwork)
    signal                        forgetRequested(WifiNetwork targetNetwork)

    Layout.alignment: Qt.AlignVCenter
    Layout.fillWidth: true
    border.color: root.network.connected ? (root.hasConnectivityIssue ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3OutlineVariant) : "transparent"
    border.width: root.network.connected ? 1 : 0
    color: {
        if (root.network.connected)
            return root.hasConnectivityIssue ? ColorsService.m3Colors.m3ErrorContainer : ColorsService.m3Colors.m3PrimaryContainer;
        if (rowTap.pressed && root.canTapConnect)
            return ColorsService.m3Colors.m3SurfaceContainerHighest;
        if (rowHover.hovered && root.canTapConnect)
            return ColorsService.m3Colors.m3SurfaceContainerHigh;
        return "transparent";
    }
    margin: Appearance.margin.small
    radius: Appearance.rounding.large

    HoverHandler {
        id: rowHover

        cursorShape: root.canTapConnect ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    TapHandler {
        id: rowTap

        enabled: root.canTapConnect
        onTapped: root.connectRequested(root.network)
    }

    RowLayout {
        spacing: Appearance.spacing.small

        Rectangle {
            id: signalBadge

            Layout.preferredHeight: root.compact ? 32 : 36
            Layout.preferredWidth: root.compact ? 32 : 36
            color: root.network.connected ? (root.hasConnectivityIssue ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3Primary) : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.1)
            radius: Appearance.rounding.small

            Icon {
                anchors.centerIn: parent
                color: root.network.connected ? (root.hasConnectivityIssue ? ColorsService.m3Colors.m3OnError : ColorsService.m3Colors.m3OnPrimary) : ColorsService.m3Colors.m3OnSurface
                font.pixelSize: root.compact ? Appearance.fonts.size.large : Math.round(Appearance.fonts.size.large * 1.15)
                opacity: 0.3
                themedIcon: IconMap.signalWifi0Bar
            }

            Icon {
                anchors.centerIn: parent
                color: root.network.connected ? (root.hasConnectivityIssue ? ColorsService.m3Colors.m3OnError : ColorsService.m3Colors.m3OnPrimary) : ColorsService.m3Colors.m3OnSurface
                font.pixelSize: root.compact ? Appearance.fonts.size.large : Math.round(Appearance.fonts.size.large * 1.15)
                themedIcon: WifiUtils.themedIconFor(root.network.signalStrength, root.isSecured)
            }

            Tooltip {
                anchorItem: signalBadge
                text: {
                    const base = qsTr("Signal: %1% (%2)").arg(root.signalPercent).arg(WifiUtils.signalQualityLabel(root.network.signalStrength));
                    return root.securityLabel !== "" ? `${base} · ${root.securityLabel}` : base;
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            StyledText {
                id: ssidText

                Layout.fillWidth: true
                color: root.primaryTextColor
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.normal
                font.weight: root.network.connected ? Font.DemiBold : Font.Medium
                text: WifiUtils.displayName(root.network)

                Tooltip {
                    anchorItem: ssidText
                    enabled: ssidText.truncated
                    text: ssidText.text
                }
            }

            StyledText {
                id: subtitleLabel

                Layout.fillWidth: true
                color: root.secondaryTextColor
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.small
                opacity: root.network.connected ? 0.9 : 1.0
                text: root.subtitleText

                Tooltip {
                    anchorItem: subtitleLabel
                    enabled: subtitleLabel.truncated
                    text: subtitleLabel.text
                }
            }
        }

        FloatingButton {
            backgroundRadius: Appearance.rounding.normal
            buttonEnabled: !root.network.stateChanging
            color: "transparent"
            disabledTooltipText: root.network.state === ConnectionState.Disconnecting ? qsTr("Disconnecting…") : qsTr("Connecting…")
            icon.color: root.actionIconColor
            icon.size: root.compact ? 18 : 20
            icon.themedIcon: root.network.stateChanging ? IconMap.refresh : root.network.connected ? IconMap.linkOff : IconMap.wifiAdd
            implicitHeight: root.compact ? 28 : 32
            implicitWidth: root.compact ? 28 : 32
            spinning: root.network.stateChanging
            tooltipText: root.network.connected ? qsTr("Disconnect") : qsTr("Connect")
            onClicked: {
                if (root.network.connected)
                    root.disconnectRequested(root.network);
                else
                    root.connectRequested(root.network);
            }
        }

        Loader {
            active: root.showEditAction && NetworkSettingsUtils.canEdit(root.network)
            visible: active
            sourceComponent: FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                color: "transparent"
                icon.color: root.actionIconColor
                icon.size: root.compact ? 18 : 20
                icon.themedIcon: IconMap.edit
                implicitHeight: root.compact ? 28 : 32
                implicitWidth: root.compact ? 28 : 32
                tooltipText: qsTr("Edit connection")
                onClicked: root.editRequested(root.network)
            }
        }

        Loader {
            active: root.showForgetAction && root.network.known
            visible: active
            sourceComponent: FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                color: "transparent"
                icon.color: root.actionIconColor
                icon.size: root.compact ? 18 : 20
                icon.themedIcon: IconMap.deleteIcon
                implicitHeight: root.compact ? 28 : 32
                implicitWidth: root.compact ? 28 : 32
                tooltipText: qsTr("Forget network")
                onClicked: root.forgetRequested(root.network)
            }
        }
    }
}
