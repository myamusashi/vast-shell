pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Vast.Network

import qs.Core.Utils
import qs.Services.Notifications

Singleton {
    id: root

    readonly property int      activeCount: VpnManager.activeCount
    readonly property var      activeNames: VpnManager.activeNames
    readonly property bool     anyConnected: VpnManager.anyConnected
    readonly property var      availableNmPlugins: VpnManager.availableNmPlugins
    readonly property string   lastError: VpnManager.lastError
    readonly property bool     nmAvailable: VpnManager.nmAvailable
    readonly property string   primaryActiveName: VpnManager.primaryActiveName
    readonly property int      profileCount: VpnManager.profileCount
    readonly property var      profiles: VpnManager.profiles
    readonly property bool     systemdAvailable: VpnManager.systemdAvailable
    readonly property bool     tailscaleAvailable: VpnManager.tailscaleAvailable
    readonly property bool     tileEmphasized: root.anyConnected
    readonly property IconPair tileIcon: IconMap.vpnLock
    readonly property string   tileStatus: {
        if (root.activeCount === 1)
            return root.primaryActiveName || qsTr("Connected");
        if (root.activeCount > 1)
            return qsTr("%1 active").arg(root.activeCount);
        if (root.profileCount > 0)
            return qsTr("Disconnected");
        return qsTr("No VPNs");
    }
    readonly property bool     warpAvailable: VpnManager.warpAvailable
    readonly property string   warpMode: VpnManager.warpMode
    readonly property var      warpModeModel: [
        {
            display: qsTr("WARP (Full VPN)"),
            value: "warp"
        },
        {
            display: qsTr("WARP + DoH"),
            value: "warp+doh"
        },
        {
            display: qsTr("1.1.1.1 DNS only (DoH)"),
            value: "doh"
        },
        {
            display: qsTr("Local Proxy"),
            value: "proxy"
        }
    ]

    property var               pollingSurfaces: ({})

    signal                     profileCreated(string name)
    signal                     profileLoadedForEdit(string profileId, string protocolKey, var formData)
    signal                     profileUpdated(string profileId)
    signal                     vpnStateChanged(string profileId, string profileName, bool connected)

    function                   acquirePolling(surfaceId: string): void {
        const next               = Object.assign({}, root.pollingSurfaces);
        next[surfaceId]          = true;
        root.pollingSurfaces     = next;
        VpnManager.pollingActive = Object.keys(next).length > 0;
    }

    function                   clearError(): void {
        VpnManager.clearError();
    }

    function                   connectProfile(profileId: string): void {
        VpnManager.connectProfile(profileId);
    }

    function                   createGenericVpnProfile(form: var): void {
        VpnManager.createGenericVpnProfile(form);
    }

    function                   createOpenVpnProfile(form: var): void {
        VpnManager.createOpenVpnProfile(form);
    }

    function                   createWireGuardProfile(form: var): void {
        VpnManager.createWireGuardProfile(form);
    }

    function                   deleteProfile(profileId: string): void {
        VpnManager.deleteProfile(profileId);
    }

    function                   disconnectProfile(profileId: string): void {
        VpnManager.disconnectProfile(profileId);
    }

    function                   hasNmPlugin(protocolKey: string): bool {
        return VpnManager.hasNmPlugin(protocolKey);
    }

    function                   importProfileFile(filePath: string, preferredType: string): void {
        VpnManager.importProfileFile(filePath, preferredType);
    }

    function                   loadProfileForEdit(profileId: string): void {
        VpnManager.loadProfileForEdit(profileId);
    }

    function                   refresh(): void {
        VpnManager.refresh();
    }

    function                   releasePolling(surfaceId: string): void {
        const next = Object.assign({}, root.pollingSurfaces);
        delete next[surfaceId];
        root.pollingSurfaces     = next;
        VpnManager.pollingActive = Object.keys(next).length > 0;
    }

    function                   setAutostart(profileId: string, enabled: bool): void {
        VpnManager.setAutostart(profileId, enabled);
    }

    function                   setRuntimeMasked(profileId: string, masked: bool): void {
        VpnManager.setRuntimeMasked(profileId, masked);
    }

    function                   setWarpMode(mode: string): void {
        VpnManager.setWarpMode(mode);
    }

    function                   stateLabel(stateKey: string): string {
        switch (stateKey) {
        case "connected":
            return qsTr("Connected");
        case "connecting":
            return qsTr("Connecting…");
        case "needAuth":
            return qsTr("Authentication required");
        case "disconnecting":
            return qsTr("Disconnecting…");
        case "failed":
            return qsTr("Failed");
        default:
            return qsTr("Disconnected");
        }
    }

    function                   toggleProfile(profileId: string): void {
        VpnManager.toggleProfile(profileId);
    }

    function                   updateProfile(profileId: string, protocolKey: string, form: var): void {
        VpnManager.updateProfile(profileId, protocolKey, form);
    }

    Connections {

        function onOperationFailed(action: string, profileId: string, errorMessage: string): void {
            ToastService.show(errorMessage || qsTr("VPN operation \"%1\" failed.").arg(action), qsTr("VPN"), "vpn_lock", 4500);
        }

        function onProfileCreated(name: string): void {
            ToastService.show(qsTr("Added VPN profile \"%1\".").arg(name), qsTr("VPN"), "vpn_lock", 3000);
            root.profileCreated(name);
        }

        function onProfileDeleted(profileId: string): void {
            ToastService.show(qsTr("Deleted VPN profile."), qsTr("VPN"), "delete", 3000);
        }

        function onProfileLoadedForEdit(profileId: string, protocolKey: string, formData: var): void {
            root.profileLoadedForEdit(profileId, protocolKey, formData);
        }

        function onProfileStateChanged(profileId: string, profileName: string, connected: bool): void {
            root.vpnStateChanged(profileId, profileName, connected);
        }

        function onProfileUpdated(profileId: string): void {
            ToastService.show(qsTr("Saved VPN profile."), qsTr("VPN"), "vpn_lock", 3000);
            root.profileUpdated(profileId);
        }

        target: VpnManager
    }
}
