pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Vast.Bluetooth

import qs.Core.Utils
import qs.Services.Bluetooth
import qs.Services.Notifications

Singleton {
    id: root

    readonly property BluetoothAdapter adapter: {
        const list = root.adapters;
        if (root.selectedAdapterId !== "") {
            const match = list.find(item => item && item.adapterId === root.selectedAdapterId);
            if (match)
                return match;
        }
        return Bluetooth.defaultAdapter || (list.length > 0 ? list[0] : null); // qmllint disable
    }
    readonly property string           adapterAddress: BluetoothInspector.adapterAddress
    readonly property string           adapterAddressType: BluetoothInspector.adapterAddressType
    readonly property string           adapterAlias: BluetoothInspector.adapterAlias
    readonly property bool             adapterAvailable: root.adapter !== null
    readonly property bool             adapterBlocked: root.adapterState === BluetoothAdapterState.Blocked // qmllint disable
    readonly property var              adapterDevices: root.adapter ? root.adapter.devices.values : [] // qmllint disable
    readonly property bool             adapterEnabled: root.adapter ? root.adapter.enabled : false
    readonly property string           adapterModalias: BluetoothInspector.adapterModalias
    readonly property var              adapterModel: root.adapters.map(item => {
        const id   = item.adapterId || "";
        const name = item.name || "";
        return {
            display: name && id ? `${name} (${id})` : (name || id),
            value: id
        };
    })
    readonly property var              adapters: Bluetooth.adapters.values // qmllint disable
    readonly property int              adapterState: root.adapter ? root.adapter.state : BluetoothAdapterState.Disabled // qmllint disable
    readonly property string           adapterSystemName: BluetoothInspector.adapterSystemName || (root.adapter ? root.adapter.name : "")
    readonly property bool             adapterTransitioning: root.adapterState === BluetoothAdapterState.Enabling || root.adapterState === BluetoothAdapterState.Disabling // qmllint disable
    readonly property bool             agentActive: BluetoothAgentManager.active
    readonly property var              availableDevices: BluetoothDeviceIndex.availableDevices(root.adapterDevices, root.hideUnnamedDevices, root.busyActions, BluetoothInspector, root.deviceDetailsRevision)
    readonly property var              blockedDevices: BluetoothDeviceIndex.blockedDevices(root.adapterDevices)
    readonly property var              busyActions: BluetoothInspector.busyActions
    readonly property bool             canScan: root.adapterAvailable && root.adapterEnabled && !root.adapterBlocked && !root.adapterTransitioning
    readonly property bool             canToggleAdapter: root.adapterAvailable && !root.adapterBlocked && !root.adapterTransitioning
    readonly property IconPair         cardIcon: root.tileIcon
    readonly property string           cardIconName: root.tileIcon.material
    readonly property string           cardSubtitle: root.tileStatus
    readonly property int              connectedCount: root.connectedDevices.length
    readonly property var              connectedDevices: BluetoothDeviceIndex.connectedDevices(root.adapterDevices)
    readonly property var              connectingDevice: root.adapterDevices.find(d => d && !d.blocked && (d.state === BluetoothDeviceState.Connecting || root.busyActions[d.dbusPath] === "connecting")) ?? null // qmllint disable
    readonly property bool             detailsRefreshing: BluetoothInspector.refreshing
    readonly property int              deviceDetailsRevision: BluetoothInspector.deviceDetailsRevision
    readonly property var              disconnectingDevice: root.adapterDevices.find(d => d && !d.blocked && (d.state === BluetoothDeviceState.Disconnecting || root.busyActions[d.dbusPath] === "disconnecting")) ?? null // qmllint disable
    readonly property bool             discoverable: root.adapter ? root.adapter.discoverable : false
    readonly property int              discoverableTimeout: root.adapter ? root.adapter.discoverableTimeout : 0
    readonly property bool             hasAdapter: root.adapterAvailable
    readonly property bool             hasBlocked: root.blockedDevices.length > 0
    readonly property bool             hasConnected: root.connectedCount > 0
    readonly property bool             hasPaired: root.pairedDevices.length > 0
    readonly property string           headerSubtitle: BluetoothDeviceFormatter.headerSubtitle(root.adapterAvailable, root.adapterBlocked, root.adapterState, root.adapterEnabled, root.connectedDevices, root.connectingDevice, root.disconnectingDevice, root.pairingDevice, root.isDiscovering)
    readonly property int              hiddenUnnamedCount: BluetoothDeviceIndex.hiddenUnnamedCount(root.adapterDevices, root.busyActions)
    readonly property bool             isDiscovering: root.adapter ? root.adapter.discovering : false
    readonly property bool             isPowered: root.adapterEnabled
    readonly property bool             pairable: root.adapter ? root.adapter.pairable : false
    readonly property int              pairableTimeout: root.adapter ? root.adapter.pairableTimeout : 0
    readonly property var              pairedDevices: BluetoothDeviceIndex.pairedDevices(root.adapterDevices, root.busyActions)
    readonly property var              pairingDevice: root.adapterDevices.find(d => d && !d.blocked && (d.pairing || root.busyActions[d.dbusPath] === "pairing")) ?? null
    readonly property bool             tileEmphasized: root.hasConnected || root.connectingDevice !== null || root.pairingDevice !== null
    readonly property IconPair         tileIcon: BluetoothDeviceFormatter.cardIcon(root.hasAdapter, root.adapterBlocked, root.isPowered, root.hasConnected, root.isDiscovering, root.pairingDevice !== null)
    readonly property string           tileStatus: BluetoothDeviceFormatter.cardSubtitle(root.hasAdapter, root.adapterBlocked, root.adapterState, root.isPowered, root.connectedDevices, root.connectingDevice, root.pairingDevice, root.isDiscovering)

    property int                       discoveryDurationSec: 30
    property int                       discoverySecondsLeft: 0
    property bool                      hideUnnamedDevices: true
    property string                    selectedAdapterId: ""
    property var                       uiSurfaces: []

    function                           addressLine(device): string {
        return BluetoothDeviceFormatter.addressLine(device);
    }

    function                           busyActionFor(device): string {
        if (!device || !device.dbusPath)
            return "";
        return root.busyActions[device.dbusPath] ?? "";
    }

    function                           cancelPair(device): void {
        if (!device)
            return;
        if (device.dbusPath)
            BluetoothInspector.cancelPair(device.dbusPath);
        device.cancelPair();
    }

    function                           connectDevice(device): void {
        if (!device || device.blocked || device.connected)
            return;
        if (device.dbusPath)
            BluetoothInspector.connectDevice(device.dbusPath);
        else
            device.connect();
    }

    function                           deviceByPath(dbusPath: string): var {
        if (!dbusPath)
            return null;
        const all = Bluetooth.devices.values; // qmllint disable
        for (let i = 0; i < all.length; i++) {
            if (all[i] && all[i].dbusPath === dbusPath)
                return all[i];
        }
        return null;
    }

    function                           deviceDetails(device): var {
        if (!device || !device.dbusPath)
            return ({
                    hasRssi: false,
                    rssi: 0,
                    uuids: [],
                    profiles: [],
                    addressType: "",
                    modalias: "",
                    legacyPairing: false
                });
        return BluetoothInspector.deviceDetails(device.dbusPath);
    }

    function                           disconnectDevice(device): void {
        if (!device || !device.connected)
            return;
        if (device.dbusPath)
            BluetoothInspector.disconnectDevice(device.dbusPath);
        else
            device.disconnect();
    }

    function                           displayName(device): string {
        return BluetoothDeviceFormatter.displayName(device);
    }

    function                           forgetDevice(device): void {
        if (!device)
            return;
        const name = root.displayName(device);
        device.forget();
        ToastService.show(qsTr("Forgot \"%1\".").arg(name), qsTr("Bluetooth"), "delete", 3000);
    }

    function                           isDeviceBusy(device): bool {
        if (!device)
            return false;
        const action = root.busyActionFor(device);
        if (action !== "")
            return true;
        return !!device.pairing || device.state === BluetoothDeviceState.Connecting || device.state === BluetoothDeviceState.Disconnecting; // qmllint disable
    }

    function                           pairDevice(device, autoConnect): void {
        if (!device || device.blocked || device.paired)
            return;
        const shouldConnect = autoConnect !== undefined ? !!autoConnect : true;
        if (device.dbusPath)
            BluetoothInspector.pairDevice(device.dbusPath, shouldConnect);
        else
            device.pair();
    }

    function                           refreshAdapterDetails(): void {
        if (root.adapter && root.adapter.dbusPath)
            BluetoothInspector.refreshAdapter(root.adapter.dbusPath);
        else
            BluetoothInspector.clearAdapter();
    }

    function                           refreshDeviceDetails(device): void {
        if (device && device.dbusPath)
            BluetoothInspector.refreshDevice(device.dbusPath);
    }

    function                           registerUiSurface(owner: string): void {
        if (!owner || root.uiSurfaces.indexOf(owner) !== -1)
            return;
        root.uiSurfaces = root.uiSurfaces.concat([owner]);
        root.refreshAdapterDetails();
    }

    function                           renameDevice(device, newName: string): void {
        if (!device)
            return;
        const trimmed = newName.trim();
        device.name   = trimmed;
        if (trimmed === "")
            ToastService.show(qsTr("Reset name to \"%1\".").arg(device.deviceName || device.address), qsTr("Bluetooth"), "bluetooth", 3000);
        else
            ToastService.show(qsTr("Renamed device to \"%1\".").arg(trimmed), qsTr("Bluetooth"), "bluetooth", 3000);
    }

    function                           setAdapterAlias(alias: string): void {
        if (!root.adapter || !root.adapter.dbusPath)
            return;
        BluetoothInspector.setAdapterAlias(root.adapter.dbusPath, alias);
    }

    function                           setBlocked(device, blocked: bool): void {
        if (!device)
            return;
        const name = root.displayName(device);
        Qt.callLater(() => {
            if (device)
                device.blocked = blocked;
        });
        ToastService.show(blocked ? qsTr("Blocked \"%1\".").arg(name) : qsTr("Unblocked \"%1\".").arg(name), qsTr("Bluetooth"), blocked ? "block" : "bluetooth", 3000);
    }

    function                           setDiscoverable(checked: bool): void {
        if (!root.adapter)
            return;
        Qt.callLater(() => {
            if (root.adapter)
                root.adapter.discoverable = checked;
        });
    }

    function                           setDiscoverableTimeout(seconds: int): void {
        if (!root.adapter)
            return;
        Qt.callLater(() => {
            if (root.adapter)
                root.adapter.discoverableTimeout = Math.max(0, seconds);
        });
    }

    function                           setDiscovering(checked: bool): void {
        if (checked)
            root.startDiscovery();
        else
            root.stopDiscovery();
    }

    function                           setEnabled(checked: bool): void {
        if (!root.canToggleAdapter)
            return;
        if (!checked)
            root.stopDiscovery();
        Qt.callLater(() => {
            if (root.adapter)
                root.adapter.enabled = checked;
        });
    }

    function                           setPairable(checked: bool): void {
        if (!root.adapter)
            return;
        Qt.callLater(() => {
            if (root.adapter)
                root.adapter.pairable = checked;
        });
    }

    function                           setPairableTimeout(seconds: int): void {
        if (!root.adapter)
            return;
        Qt.callLater(() => {
            if (root.adapter)
                root.adapter.pairableTimeout = Math.max(0, seconds);
        });
    }

    function                           setTrusted(device, trusted: bool): void {
        if (!device)
            return;
        Qt.callLater(() => {
            if (device)
                device.trusted = trusted;
        });
    }

    function                           setWakeAllowed(device, allowed: bool): void {
        if (!device)
            return;
        Qt.callLater(() => {
            if (device)
                device.wakeAllowed = allowed;
        });
    }

    function                           startDiscovery(): void {
        if (!root.canScan || !root.adapter)
            return;
        root.discoverySecondsLeft = root.discoveryDurationSec;
        discoveryCountdownTimer.restart();
        root.adapter.discovering = true;
        root.refreshAdapterDetails();
    }

    function                           stateString(device): string {
        return BluetoothDeviceFormatter.stateString(device);
    }

    function                           stopDiscovery(): void {
        discoveryCountdownTimer.stop();
        root.discoverySecondsLeft = 0;
        const list                = root.adapters;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].discovering)
                list[i].discovering = false;
        }
    }

    function                           toggleDeviceConnection(device): void {
        if (!device || device.blocked || root.isDeviceBusy(device))
            return;
        if (device.connected)
            root.disconnectDevice(device);
        else
            root.connectDevice(device);
    }

    function                           toggleDiscovery(): void {
        if (root.isDiscovering)
            root.stopDiscovery();
        else
            root.startDiscovery();
    }

    function                           unregisterUiSurface(owner: string): void {
        const idx = root.uiSurfaces.indexOf(owner);
        if (idx === -1)
            return;
        const next = root.uiSurfaces.slice();
        next.splice(idx, 1);
        root.uiSurfaces = next;
        if (root.uiSurfaces.length === 0 && root.isDiscovering)
            root.stopDiscovery();
    }

    Component.onCompleted: root.refreshAdapterDetails()
    onAdapterChanged: {
        discoveryCountdownTimer.stop();
        root.discoverySecondsLeft = 0;
        root.refreshAdapterDetails();
    }
    onAdapterEnabledChanged: {
        if (!root.adapterEnabled) {
            discoveryCountdownTimer.stop();
            root.discoverySecondsLeft = 0;
        } else {
            root.refreshAdapterDetails();
        }
    }
    onIsDiscoveringChanged: {
        if (!root.isDiscovering) {
            discoveryCountdownTimer.stop();
            root.discoverySecondsLeft = 0;
        } else if (!discoveryCountdownTimer.running) {
            root.discoverySecondsLeft = root.discoveryDurationSec;
            discoveryCountdownTimer.restart();
        }
    }

    Timer {
        id: discoveryCountdownTimer

        interval: 1000
        repeat: true
        onTriggered: {
            if (!root.isDiscovering) {
                stop();
                root.discoverySecondsLeft = 0;
                return;
            }
            if (root.discoverySecondsLeft <= 1) {
                root.stopDiscovery();
                return;
            }
            root.discoverySecondsLeft -= 1;
        }
    }

    Connections {

        function onActionFailed(devicePath, action, errorMessage) {
            const dev   = root.deviceByPath(devicePath);
            const label = dev ? root.displayName(dev) : "";
            const text  = label !== "" ? qsTr("%1: %2").arg(label).arg(errorMessage) : errorMessage;
            ToastService.show(text, qsTr("Bluetooth"), "bluetooth_disabled", 5000);
        }

        function onAdapterAliasUpdated(adapterPath, alias) {
            void adapterPath;
            const text = alias.trim() === "" ? qsTr("Reset adapter name to system default.") : qsTr("Adapter name set to \"%1\".").arg(alias.trim());
            ToastService.show(text, qsTr("Bluetooth"), "bluetooth", 3000);
        }

        target: BluetoothInspector
    }
}
