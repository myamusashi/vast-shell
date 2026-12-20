pragma ComponentBehavior: Bound
pragma Singleton

import Quickshell
import Quickshell.Networking

import qs.Core.States
import qs.Core.Utils
import qs.Services

Singleton {
    id: root

    readonly property WifiNetwork connectedWifiNetwork: wifiEnabled ? wifiDevice?.networks.values.find(network => network.connected) ?? null : null
    readonly property bool        ethernetConnected: wiredDevice?.connected ?? false
    readonly property WifiDevice  wifiDevice: Networking.devices.values.find(device => device.type === DeviceType.Wifi) ?? null
    readonly property bool        wifiEnabled: Networking.wifiEnabled
    readonly property IconPair    wifiIcon: !wifiEnabled ? IconMap.wifiOff : connectedWifiNetwork ? WifiUtils.themedIconFor(connectedWifiNetwork.signalStrength, false) : IconMap.wifi
    readonly property string      wifiStatus: connectedWifiNetwork?.name || (wifiEnabled ? qsTr("Disconnected") : qsTr("Off"))
    readonly property WiredDevice wiredDevice: SystemUsageService.ethernetDevice as WiredDevice

    function                      sortedWifiNetworks(): var {
        return root.wifiDevice?.networks ? WifiUtils.sorted([...root.wifiDevice.networks.values]) : [];
    }

    function                      syncWifiScanner(): void {
        if (root.wifiDevice)
            root.wifiDevice.scannerEnabled = GlobalStates.isWifiScannerOpen;
    }
}
