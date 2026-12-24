pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Networking

import qs.Components.Base
import qs.Components.Button
import qs.Components.Dialog
import qs.Core.Configs
import qs.Core.Utils
import qs.Modules.Drawers.QuickSettings.Pages.Wifi
import qs.Services
import qs.Services.Notifications
import qs.Services.Theme
import qs.Services.Wifi
import qs.Widgets.Shared

ColumnLayout {
    id: root

    required property int   maxListHeight

    readonly property alias forgetDialog: wifiForgetDialog
    readonly property alias hiddenDialog: hiddenWifiDialog
    readonly property alias passwordDialog: wifiPskDialog

    property WifiNetwork    pendingForgetNetwork: null

    function                dismissDialogs(): void {
        wifiPskDialog.network     = null;
        hiddenWifiDialog.open     = false;
        root.pendingForgetNetwork = null;
    }

    function                syncScannerLease(): void {
        if (root.visible)
            WifiService.acquireScanner("quickSettings");
        else
            WifiService.releaseScanner("quickSettings");
    }

    spacing: Appearance.spacing.small
    Component.onCompleted: root.syncScannerLease()
    Component.onDestruction: WifiService.releaseScanner("quickSettings")
    onVisibleChanged: root.syncScannerLease()

    WifiHeader {}

    WifiToggle {
        isVisible: root.visible
        onHiddenNetworkRequested: hiddenWifiDialog.show()
    }

    StyledRect {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3ErrorContainer
        implicitHeight: connectivityBannerLayout.implicitHeight + Appearance.margin.small * 2
        radius: Appearance.rounding.normal
        visible: WifiService.hasConnectivityIssue

        RowLayout {
            id: connectivityBannerLayout

            anchors.fill: parent
            anchors.margins: Appearance.margin.small
            spacing: Appearance.spacing.small

            Icon {
                color: ColorsService.m3Colors.m3OnErrorContainer
                font.pixelSize: Appearance.fonts.size.large
                themedIcon: IconMap.warning
            }

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnErrorContainer
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.small
                font.weight: Font.Medium
                text: WifiUtils.connectivityLabel(WifiService.connectivity)
                wrapMode: Text.WordWrap
            }

            FloatingButton {
                backgroundRadius: Appearance.rounding.small
                buttonEnabled: WifiService.canCheckConnectivity && !WifiService.checkingConnectivity
                color: "transparent"
                icon.color: ColorsService.m3Colors.m3OnErrorContainer
                icon.size: 16
                icon.themedIcon: IconMap.refresh
                implicitHeight: 26
                implicitWidth: 26
                spinning: WifiService.checkingConnectivity
                tooltipText: qsTr("Check connectivity")
                visible: WifiService.canCheckConnectivity
                onClicked: WifiService.checkConnectivity()
            }

            FloatingButton {
                backgroundRadius: Appearance.rounding.small
                color: "transparent"
                icon.color: ColorsService.m3Colors.m3OnErrorContainer
                icon.size: 16
                icon.themedIcon: IconMap.openInNew
                implicitHeight: 26
                implicitWidth: 26
                tooltipText: qsTr("Open sign-in page")
                visible: WifiService.connectivity === NetworkConnectivity.Portal
                onClicked: WifiService.openCaptivePortal()
            }
        }
    }

    StyledRect {
        Layout.fillWidth: true
        color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHigh, 0.7)
        implicitHeight: summaryColumn.implicitHeight + Appearance.margin.small * 2
        radius: Appearance.rounding.normal
        visible: WifiService.connectedNetwork !== null

        ColumnLayout {
            id: summaryColumn

            anchors.fill: parent
            anchors.margins: Appearance.margin.small
            spacing: 2

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.small
                text: {
                    const parts = [];
                    if (WifiService.ipv4Address !== "")
                        parts.push(WifiService.ipv4Address);
                    else if (WifiService.ipv6Address !== "")
                        parts.push(WifiService.ipv6Address);
                    if (WifiService.band !== "")
                        parts.push(WifiService.channel > 0 ? qsTr("%1 · Ch %2").arg(WifiService.band).arg(WifiService.channel) : WifiService.band);
                    if (WifiService.bitrateMbps > 0)
                        parts.push(qsTr("%1 Mbps").arg(WifiService.bitrateMbps));
                    return parts.join(" · ");
                }
                visible: text !== ""
            }

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.small
                text: {
                    const parts = [qsTr("%1 downloaded today").arg(SystemUsageService.formatUsageMiB(SystemUsageService.totalWirelessDownloadUsage))];
                    if (SystemUsageService.statusVPNInterface !== "")
                        parts.push(qsTr("VPN: %1").arg(SystemUsageService.statusVPNInterface));
                    return parts.join(" · ");
                }
            }
        }
    }

    NetworkList {
        maxListHeight: root.maxListHeight
        pskDialog: wifiPskDialog
        onForgetRequested: target => root.pendingForgetNetwork = target
    }

    WifiPskDialog {
        id: wifiPskDialog
    }

    HiddenWifiDialog {
        id: hiddenWifiDialog
    }

    ConfirmDialog {
        id: wifiForgetDialog

        active: root.pendingForgetNetwork !== null
        bodyText: root.pendingForgetNetwork ? qsTr("Forget \"%1\"? You will need to re-enter its password to connect again.").arg(WifiUtils.displayName(root.pendingForgetNetwork)) : ""
        cancelText: qsTr("Cancel")
        confirmText: qsTr("Forget")
        title: qsTr("Forget Wi-Fi Network?")
        onAccepted: {
            const target              = root.pendingForgetNetwork;
            root.pendingForgetNetwork = null;
            if (target) {
                const name = WifiUtils.displayName(target);
                target.forget();
                ToastService.show(qsTr("Forgot \"%1\".").arg(name), qsTr("Wi-Fi"), "delete", 3000);
            }
        }
        onRejected: root.pendingForgetNetwork = null
    }
}
