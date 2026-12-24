pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Bluetooth

import qs.Services.Notifications

Scope {
    id: root

    readonly property var connectedDevices: root.devices.filter(device => device.connected)
    readonly property var devices: Bluetooth.devices.values // qmllint disable
    readonly property var pairedDevices: root.devices.filter(device => device.paired)
    readonly property var pairingDevices: root.devices.filter(device => device.pairing)

    property bool         sampled: false
    property var          snapshot: ({})

    function              announce(before, after): void {
        if (after.pairing && !before.pairing)
            StatusNotificationsService.notify("bluetooth_searching", qsTr("Pairing with %1").arg(after.name), "", "primary");
        else if (after.paired && !before.paired)
            StatusNotificationsService.notify("bluetooth", qsTr("%1 paired").arg(after.name), "", "success");
        else if (after.connected && !before.connected)
            StatusNotificationsService.notify("bluetooth_connected", qsTr("Bluetooth connected"), root.connectedBody(after), "success");
        else if (!after.connected && before.connected)
            StatusNotificationsService.notify("bluetooth_disabled", qsTr("Bluetooth disconnected"), after.name, "error");
    }

    function              buildSnapshot(): var {
        const map = {};
        for (const device of root.devices) {
            map[device.address] = {
                battery: device.batteryAvailable ? Math.max(0, Math.min(100, Math.round(device.battery * 100))) : -1,
                connected: device.connected,
                name: device.name || device.deviceName || device.address,
                paired: device.paired,
                pairing: device.pairing
            };
        }
        return map;
    }

    function              connectedBody(entry): string {
        return entry.battery >= 0 ? qsTr("%1 · %2%").arg(entry.name).arg(entry.battery) : entry.name;
    }

    function              sample(): void {
        root.snapshot = root.buildSnapshot();
        root.sampled  = true;
    }

    function              sync(): void {
        if (!root.sampled) {
            if (root.devices.length > 0)
                root.sample();
            return;
        }

        const next     = root.buildSnapshot();
        const previous = root.snapshot;
        root.snapshot  = next;

        for (const address of Object.keys(next)) {
            const before = previous[address];
            if (before === undefined) {
                if (next[address].connected)
                    StatusNotificationsService.notify("bluetooth_connected", qsTr("Bluetooth connected"), root.connectedBody(next[address]), "success");
                continue;
            }
            root.announce(before, next[address]);
        }
        // A device dropped out of the model entirely while connected.
        for (const address of Object.keys(previous)) {
            if (next[address] !== undefined || !previous[address].connected)
                continue;
            StatusNotificationsService.notify("bluetooth_disabled", qsTr("Bluetooth disconnected"), previous[address].name, "error");
        }
    }

    Component.onCompleted: graceTimer.start()

    Timer {
        id: graceTimer

        interval: 1500
        repeat: false
        onTriggered: {
            if (!root.sampled)
                root.sample();
            else
                root.sync();
        }
    }

    Connections {

        function onConnectedDevicesChanged() {
            root.sync();
        }

        function onPairedDevicesChanged() {
            root.sync();
        }

        function onPairingDevicesChanged() {
            root.sync();
        }

        target: root
    }
}
