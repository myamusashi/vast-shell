pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking
import Vast.Network

import qs.Core.Utils
import qs.Services
import qs.Services.Notifications

Singleton {
    id: root

    readonly property WifiDevice  activeDevice: {
        const list = root.wifiDevices;
        if (list.length === 0)
            return null;
        if (root.selectedDeviceName !== "") {
            const match = list.find(device => device.name === root.selectedDeviceName);
            if (match)
                return match;
        }
        return list[0];
    }
    readonly property var         adapterModel: root.wifiDevices.map(device => ({
                display: device.address ? `${device.name} (${device.address})` : device.name,
                value: device.name
            }))
    readonly property var         allNetworks: root.activeDevice && root.wifiEnabled && root.wifiHardwareEnabled && !root.isAccessPointMode ? WifiUtils.sorted([...root.activeDevice.networks.values]) : []
    readonly property var         availableNetworks: root.allNetworks.filter(network => !network.connected && !network.known)
    readonly property string      band: NetworkDeviceInspector.band
    readonly property int         bitrateMbps: NetworkDeviceInspector.bitrateMbps > 0 ? NetworkDeviceInspector.bitrateMbps : SystemUsageService.wirelessLinkSpeed
    readonly property string      bssid: NetworkDeviceInspector.bssid
    readonly property bool        canCheckConnectivity: Networking.canCheckConnectivity
    readonly property bool        canToggleWifi: root.hasAdapter && root.wifiHardwareEnabled
    readonly property int         channel: NetworkDeviceInspector.channel
    readonly property WifiNetwork connectedNetwork: root.wifiEnabled && root.wifiHardwareEnabled && root.activeDevice ? root.activeDevice.networks.values.find(network => network.connected) ?? null : null
    readonly property bool        connectingHidden: NetworkDeviceInspector.connectingHidden
    readonly property WifiNetwork connectingNetwork: root.wifiEnabled && root.wifiHardwareEnabled && root.activeDevice ? root.activeDevice.networks.values.find(network => network.state === ConnectionState.Connecting) ?? null : null
    readonly property int         connectivity: Networking.connectivity
    readonly property bool        connectivityCheckEnabled: Networking.connectivityCheckEnabled
    readonly property bool        detailsRefreshing: NetworkDeviceInspector.refreshing
    readonly property WifiNetwork disconnectingNetwork: root.wifiEnabled && root.wifiHardwareEnabled && root.activeDevice ? root.activeDevice.networks.values.find(network => network.state === ConnectionState.Disconnecting) ?? null : null
    readonly property int         frequencyMhz: NetworkDeviceInspector.frequencyMhz
    readonly property bool        hasAdapter: root.activeDevice !== null
    readonly property bool        hasConnectivityIssue: root.connectedNetwork !== null && (root.connectivity === NetworkConnectivity.Limited || root.connectivity === NetworkConnectivity.Portal || root.connectivity === NetworkConnectivity.None)
    readonly property string      headerSubtitle: {
        if (Networking.backend === NetworkBackendType.None)
            return qsTr("NetworkManager backend unavailable");
        if (!root.hasAdapter)
            return qsTr("No Wi-Fi adapter found");
        if (!root.wifiHardwareEnabled)
            return qsTr("Blocked by hardware switch (rfkill)");
        if (!root.nmManaged)
            return qsTr("Adapter is not managed by NetworkManager");
        if (root.isAccessPointMode)
            return qsTr("Hotspot active on %1").arg(root.activeDevice.name);
        if (!root.wifiEnabled)
            return qsTr("Wi-Fi is off");
        if (root.connectingNetwork)
            return qsTr("Connecting to %1…").arg(WifiUtils.displayName(root.connectingNetwork));
        if (root.disconnectingNetwork)
            return qsTr("Disconnecting from %1…").arg(WifiUtils.displayName(root.disconnectingNetwork));
        if (root.connectedNetwork) {
            const issue = WifiUtils.connectivityShortIssue(root.connectivity);
            const ssid  = WifiUtils.displayName(root.connectedNetwork);
            return issue !== "" ? qsTr("%1 · %2").arg(ssid).arg(issue) : qsTr("Connected to %1").arg(ssid);
        }
        return root.isScanning ? qsTr("Scanning for networks…") : qsTr("Tap a network to connect");
    }
    readonly property string      hiddenConnectError: WifiUtils.hiddenErrorMessage(NetworkDeviceInspector.hiddenConnectError)
    readonly property string      ipv4Address: NetworkDeviceInspector.ipv4Address
    readonly property var         ipv4Dns: NetworkDeviceInspector.ipv4Dns
    readonly property string      ipv4Gateway: NetworkDeviceInspector.ipv4Gateway
    readonly property string      ipv6Address: NetworkDeviceInspector.ipv6Address
    readonly property var         ipv6Dns: NetworkDeviceInspector.ipv6Dns
    readonly property string      ipv6Gateway: NetworkDeviceInspector.ipv6Gateway
    readonly property bool        isAccessPointMode: root.activeDevice !== null && root.activeDevice.mode === WifiDeviceMode.AccessPoint
    readonly property bool        isScanning: root.activeDevice !== null && root.wifiEnabled && root.wifiHardwareEnabled && !root.isAccessPointMode && (root.activeDevice.scannerEnabled || root.rescanPulseActive)
    readonly property bool        nmManaged: root.activeDevice ? root.activeDevice.nmManaged : true
    readonly property var         savedNetworks: root.allNetworks.filter(network => !network.connected && network.known)
    readonly property bool        scannerRequested: root.scannerOwners.length > 0
    readonly property bool        tileEmphasized: root.connectedNetwork !== null || root.connectingNetwork !== null
    readonly property IconPair    tileIcon: {
        if (!root.hasAdapter || !root.wifiHardwareEnabled || !root.wifiEnabled)
            return IconMap.wifiOff;
        if (root.hasConnectivityIssue)
            return IconMap.warning;
        if (root.connectedNetwork)
            return WifiUtils.themedIconFor(root.connectedNetwork.signalStrength, false);
        return IconMap.wifi;
    }
    readonly property string      tileStatus: {
        if (!root.hasAdapter)
            return qsTr("No adapter");
        if (!root.wifiHardwareEnabled)
            return qsTr("Hardware off");
        if (!root.wifiEnabled)
            return qsTr("Off");
        if (root.isAccessPointMode)
            return qsTr("Hotspot active");
        if (root.connectingNetwork)
            return qsTr("Connecting…");
        if (root.connectedNetwork) {
            const ssid  = WifiUtils.displayName(root.connectedNetwork);
            const issue = WifiUtils.connectivityShortIssue(root.connectivity);
            return issue !== "" ? qsTr("%1 · %2").arg(ssid).arg(issue) : ssid;
        }
        return qsTr("Disconnected");
    }
    readonly property var         wifiDevices: Networking.devices.values.filter(device => device.type === DeviceType.Wifi)
    readonly property bool        wifiEnabled: Networking.wifiEnabled
    readonly property bool        wifiHardwareEnabled: Networking.wifiHardwareEnabled

    property bool                 checkingConnectivity: false
    property bool                 rescanPulseActive: false
    property var                  scannerOwners: []
    property string               selectedDeviceName: ""

    function                      acquireScanner(owner: string): void {
        if (!owner || root.scannerOwners.indexOf(owner) !== -1)
            return;
        root.scannerOwners = root.scannerOwners.concat([owner]);
        root.syncScanner();
    }

    function                      checkConnectivity(): void {
        if (!root.canCheckConnectivity)
            return;
        root.checkingConnectivity = true;
        connectivityCheckTimer.restart();
        Networking.checkConnectivity();
    }

    function                      clearHiddenConnectError(): void {
        NetworkDeviceInspector.clearHiddenConnectError();
    }

    function                      connectHiddenNetwork(ssid: string, securityMode: string, password: string): void {
        const iface = root.activeDevice ? root.activeDevice.name : "";
        NetworkDeviceInspector.connectHiddenNetwork(iface, ssid, securityMode, password);
    }

    function                      connectNetwork(network, showPsk): void {
        if (!network || network.connected || network.stateChanging)
            return;
        if (network.known || network.security === WifiSecurityType.Open || network.security === WifiSecurityType.Owe) {
            network.connect();
            return;
        }
        if (WifiUtils.isEapSecurity(network.security)) {
            ToastService.show(qsTr("\"%1\" uses %2 authentication. Configure 802.1X profiles in NetworkManager (e.g. nm-connection-editor or nmtui).").arg(WifiUtils.displayName(network)).arg(WifiUtils.securityLabel(network.security)), qsTr("Wi-Fi"), "security", 5000);
            return;
        }
        if (showPsk)
            showPsk(network);
    }

    function                      notifyConnectionFailed(network, reason: int, showPsk, dialogOwnsNetwork: bool): void {
        if (!network)
            return;
        if (reason === ConnectionFailReason.NoSecrets) {
            if (!dialogOwnsNetwork && showPsk)
                showPsk(network);
            return;
        }
        if (!dialogOwnsNetwork)
            ToastService.show(WifiUtils.failReasonMessage(reason, WifiUtils.displayName(network)), qsTr("Wi-Fi"), "wifi_off", 4500);
    }

    function                      openCaptivePortal(): void {
        Quickshell.execDetached(["xdg-open", "http://nmcheck.gnome.org/check_network_status.txt"]);
    }

    function                      refreshDetails(): void {
        if (root.connectedNetwork && root.activeDevice && root.activeDevice.name)
            NetworkDeviceInspector.refresh(root.activeDevice.name);
        else
            NetworkDeviceInspector.clear();
    }

    function                      releaseScanner(owner: string): void {
        const idx = root.scannerOwners.indexOf(owner);
        if (idx === -1)
            return;
        const next = root.scannerOwners.slice();
        next.splice(idx, 1);
        root.scannerOwners = next;
        root.syncScanner();
    }

    function                      rescan(): void {
        if (!root.activeDevice || !root.wifiEnabled || !root.wifiHardwareEnabled || root.isAccessPointMode)
            return;
        root.rescanPulseActive = true;
        rescanPulseTimer.restart();
        // Pulse scannerEnabled so NetworkManager requests a fresh AP scan immediately.
        root.activeDevice.scannerEnabled = false;
        Qt.callLater(() => {
            if (root.activeDevice && root.wifiEnabled && root.wifiHardwareEnabled && !root.isAccessPointMode)
                root.activeDevice.scannerEnabled = true;
        });
    }

    function                      setAutoconnect(enabled: bool): void {
        if (!root.activeDevice)
            return;
        Qt.callLater(() => {
            // Defer device D-Bus write past the switch animation frame.
            if (root.activeDevice)
                root.activeDevice.autoconnect = enabled;
        });
    }

    function                      setConnectivityCheckEnabled(enabled: bool): void {
        Qt.callLater(() => {
            Networking.connectivityCheckEnabled = enabled;
        });
    }

    function                      setWifiEnabled(enabled: bool): void {
        if (!root.canToggleWifi)
            return;
        Qt.callLater(() => {
            Networking.wifiEnabled = enabled;
        });
    }

    function                      syncScanner(): void {
        const devices   = root.wifiDevices;
        const allowScan = root.wifiEnabled && root.wifiHardwareEnabled && !root.isAccessPointMode && (root.scannerRequested || root.rescanPulseActive);
        for (let i = 0; i < devices.length; i++) {
            const dev        = devices[i];
            const shouldScan = allowScan && dev === root.activeDevice;
            if (dev.scannerEnabled !== shouldScan)
                dev.scannerEnabled = shouldScan;
        }
    }

    onActiveDeviceChanged: {
        root.syncScanner();
        detailsSettleTimer.restart();
    }
    onConnectedNetworkChanged: {
        if (root.connectedNetwork) {
            detailsSettleTimer.restart();
            detailsRetryTimer.restart();
        } else {
            detailsSettleTimer.stop();
            detailsRetryTimer.stop();
            NetworkDeviceInspector.clear();
        }
    }
    onConnectivityChanged: {
        root.checkingConnectivity = false;
        connectivityCheckTimer.stop();
        if (root.connectedNetwork)
            detailsSettleTimer.restart();
    }
    onIsAccessPointModeChanged: root.syncScanner()
    onWifiEnabledChanged: root.syncScanner()
    onWifiHardwareEnabledChanged: root.syncScanner()

    Timer {
        id: rescanPulseTimer

        interval: 2500
        repeat: false
        onTriggered: {
            root.rescanPulseActive = false;
            root.syncScanner();
        }
    }

    Timer {
        id: connectivityCheckTimer

        interval: 2000
        repeat: false
        onTriggered: root.checkingConnectivity = false
    }

    Timer {
        id: detailsSettleTimer

        interval: 350
        repeat: false
        onTriggered: root.refreshDetails()
    }

    Timer {
        id: detailsRetryTimer

        interval: 2500
        repeat: false
        onTriggered: {
            if (root.connectedNetwork && root.ipv4Address === "" && root.ipv6Address === "")
                root.refreshDetails();
        }
    }

    Connections {

        function onHiddenNetworkConnected(ssid) {
            ToastService.show(qsTr("Connecting to hidden network \"%1\".").arg(ssid), qsTr("Wi-Fi"), "wifi", 3500);
            detailsSettleTimer.restart();
            detailsRetryTimer.restart();
        }

        function onHiddenNetworkFailed(ssid, errorMessage) {
            ToastService.show(qsTr("Hidden network \"%1\" failed: %2").arg(ssid).arg(WifiUtils.hiddenErrorMessage(errorMessage)), qsTr("Wi-Fi"), "wifi_off", 4500);
        }

        target: NetworkDeviceInspector
    }
}
