pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Components.Dialog
import qs.Components.Dialog.FileDialog
import qs.Core.Configs
import qs.Core.Utils
import qs.Services
import qs.Services.Theme

import "../../Components"

SettingsCard {
    id: root

    property string pendingDeleteId: ""
    property string pendingDeleteName: ""

    signal          createRequested
    signal          editRequested(string profileId)

    searchKeywords: ["VPN", "WireGuard", "OpenVPN", "WARP", "1.1.1.1", "Tailscale", "Tunnel", "Import", "OpenConnect", "strongSwan"]
    summary: VpnService.anyConnected ? VpnService.tileStatus : qsTr("Off")
    title: qsTr("VPN")

    FileDialog {
        id: importFileDialog

        nameFilters: ["VPN Configs (*.conf *.ovpn)", "WireGuard (*.conf)", "OpenVPN (*.ovpn)", "All Files (*)"]
        title: qsTr("Import VPN Configuration")
        onFileSelected: path => {
            if (path !== "")
                VpnService.importProfileFile(path, "");
        }
    }

    ConfirmDialog {
        active: root.pendingDeleteId !== ""
        bodyText: qsTr("Delete VPN profile \"%1\" from NetworkManager? This cannot be undone.").arg(root.pendingDeleteName)
        cancelText: qsTr("Cancel")
        confirmText: qsTr("Delete")
        title: qsTr("Delete VPN Profile?")
        onAccepted: {
            const targetId         = root.pendingDeleteId;
            root.pendingDeleteId   = "";
            root.pendingDeleteName = "";
            if (targetId !== "")
                VpnService.deleteProfile(targetId);
        }
        onRejected: {
            root.pendingDeleteId   = "";
            root.pendingDeleteName = "";
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.small
            text: qsTr("Manage NetworkManager VPNs, NixOS declarative WireGuard units, Cloudflare 1.1.1.1 WARP, and Tailscale.")
            wrapMode: Text.WordWrap
        }

        ExtendedFloatingButton {
            compact: true
            color: ColorsService.m3Colors.m3SurfaceContainerHigh
            enabled: VpnService.nmAvailable
            icon.color: ColorsService.m3Colors.m3OnSurface
            icon.themedIcon: IconMap.folderOpen
            outlined: true
            text: qsTr("Import")
            textColor: ColorsService.m3Colors.m3OnSurface
            onClicked: importFileDialog.openFileDialog()
        }

        ExtendedFloatingButton {
            compact: true
            color: ColorsService.m3Colors.m3Primary
            enabled: VpnService.nmAvailable
            icon.color: ColorsService.m3Colors.m3OnPrimary
            icon.themedIcon: IconMap.add
            text: qsTr("Add VPN")
            textColor: ColorsService.m3Colors.m3OnPrimary
            onClicked: root.createRequested()
        }

        FloatingButton {
            size: "compact"
            backgroundRadius: Appearance.rounding.small
            color: ColorsService.m3Colors.m3SurfaceContainerHigh
            icon.color: ColorsService.m3Colors.m3OnSurface
            icon.themedIcon: IconMap.refresh
            tooltipText: qsTr("Refresh VPN profiles")
            onClicked: VpnService.refresh()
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
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.normal
        horizontalAlignment: Text.AlignHCenter
        text: qsTr("No VPN profiles detected. Import a WireGuard (.conf) or OpenVPN (.ovpn) file, or click Add VPN to create one.")
        visible: VpnService.profileCount === 0
        wrapMode: Text.WordWrap
    }

    Repeater {
        model: VpnService.profiles
        delegate: VpnProfileRow {
            onAutostartToggled: (targetId, enabled) => VpnService.setAutostart(targetId, enabled)
            onDeleteRequested: (targetId, targetName) => {
                root.pendingDeleteId   = targetId;
                root.pendingDeleteName = targetName;
            }
            onEditRequested: targetId => root.editRequested(targetId)
            onMaskToggled: (targetId, masked) => VpnService.setRuntimeMasked(targetId, masked)
            onToggleRequested: targetId => VpnService.toggleProfile(targetId)
            onWarpModeSelected: mode => VpnService.setWarpMode(mode)
        }
    }
}
