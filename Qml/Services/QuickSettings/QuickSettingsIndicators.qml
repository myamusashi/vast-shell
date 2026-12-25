pragma ComponentBehavior: Bound
pragma Singleton

import Quickshell
import Quickshell.Networking

import qs.Core.Utils
import qs.Services
import qs.Services.Wifi

Singleton {
    id: root

    readonly property WifiNetwork connectedWifiNetwork: WifiService.connectedNetwork
    readonly property bool        ethernetConnected: wiredDevice?.connected ?? false
    readonly property bool        vpnEmphasized: VpnService.tileEmphasized
    readonly property IconPair    vpnIcon: VpnService.tileIcon
    readonly property string      vpnStatus: VpnService.tileStatus
    readonly property WifiDevice  wifiDevice: WifiService.activeDevice
    readonly property bool        wifiEmphasized: WifiService.tileEmphasized
    readonly property bool        wifiEnabled: WifiService.wifiEnabled
    readonly property IconPair    wifiIcon: WifiService.tileIcon
    readonly property string      wifiStatus: WifiService.tileStatus
    readonly property WiredDevice wiredDevice: SystemUsageService.ethernetDevice as WiredDevice
}
