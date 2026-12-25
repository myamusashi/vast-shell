pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Components.Menu
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Modules.Settings.Pages.Internet
import qs.Services
import qs.Services.Theme

ColumnLayout {
    id: root

    required property int maxListHeight

    function              syncPolling(): void {
        if (root.visible)
            VpnService.acquirePolling("quickSettingsVpn");
        else
            VpnService.releasePolling("quickSettingsVpn");
    }

    spacing: Appearance.spacing.small
    Component.onCompleted: root.syncPolling()
    Component.onDestruction: VpnService.releasePolling("quickSettingsVpn")
    onVisibleChanged: root.syncPolling()

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        Icon {
            color: VpnService.anyConnected ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Math.round(Appearance.fonts.size.large * 1.25)
            themedIcon: IconMap.vpnLock
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.large
                font.weight: Font.DemiBold
                text: qsTr("VPN")
            }

            StyledText {
                Layout.fillWidth: true
                color: VpnService.anyConnected ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurfaceVariant
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.small
                text: VpnService.tileStatus
            }
        }

        FloatingButton {
            size: "compact"
            backgroundRadius: Appearance.rounding.small
            color: "transparent"
            icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
            icon.themedIcon: IconMap.refresh
            tooltipText: qsTr("Refresh VPNs")
            onClicked: VpnService.refresh()
        }

        FloatingButton {
            size: "compact"
            backgroundRadius: Appearance.rounding.small
            color: "transparent"
            icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
            icon.themedIcon: IconMap.settings
            tooltipText: qsTr("Open VPN settings")
            onClicked: {
                GlobalStates.closePanel("quickSettings");
                GlobalStates.openSettingsPage("Network & Internet");
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3Error
        font.pixelSize: Appearance.fonts.size.small
        text: VpnService.lastError
        visible: VpnService.lastError !== ""
        wrapMode: Text.WordWrap
    }

    StyledText {
        Layout.fillWidth: true
        Layout.topMargin: Appearance.spacing.small
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.normal
        horizontalAlignment: Text.AlignHCenter
        text: qsTr("No VPN profiles configured.")
        visible: VpnService.profileCount === 0
        wrapMode: Text.WordWrap
    }

    ScrollView {
        id: listScroll

        Layout.fillWidth: true
        Layout.maximumHeight: root.maxListHeight
        Layout.preferredHeight: Math.min(root.maxListHeight, vpnListColumn.implicitHeight)
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ScrollBar.vertical.policy: ScrollBar.AsNeeded
        clip: true
        contentWidth: availableWidth
        visible: VpnService.profileCount > 0

        ColumnLayout {
            id: vpnListColumn

            spacing: Appearance.spacing.small * 0.75
            width: listScroll.availableWidth

            Repeater {
                model: VpnService.profiles
                delegate: VpnProfileRow {
                    compact: true
                    onToggleRequested: targetId => VpnService.toggleProfile(targetId)
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small
        visible: VpnService.warpAvailable

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.small
            text: qsTr("WARP mode")
        }

        DropdownField {
            compact: true
            currentValue: VpnService.warpMode
            model: VpnService.warpModeModel
            textRole: "display"
            valueRole: "value"
            onActivated: index => {
                const entry = VpnService.warpModeModel[index];
                if (entry)
                    VpnService.setWarpMode(entry.value);
            }
        }
    }
}
