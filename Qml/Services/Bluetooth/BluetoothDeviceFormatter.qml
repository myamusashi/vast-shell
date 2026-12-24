pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth

import qs.Core.Utils

Singleton {
    id: root

    function addressLine(device): string {
        if (!device)
            return "";
        return device.address || "";
    }

    function batteryIcon(level: real): IconPair {
        if (level <= 0.15)
            return IconMap.batteryAlert;
        if (level <= 0.30)
            return IconMap.batteryLow;
        if (level <= 0.65)
            return IconMap.batteryStd;
        if (level <= 0.90)
            return IconMap.battery6Bar;
        return IconMap.batteryFull;
    }

    function batteryPercent(device): int {
        if (!device || !device.batteryAvailable)
            return -1;
        return Math.max(0, Math.min(100, Math.round(device.battery * 100)));
    }

    function cardIcon(hasAdapter: bool, adapterBlocked: bool, isPowered: bool, hasConnected: bool, discovering: bool, isPairing: bool): IconPair {
        if (!hasAdapter || adapterBlocked || !isPowered)
            return IconMap.bluetoothDisabled;
        if (hasConnected)
            return IconMap.bluetoothConnected;
        if (discovering || isPairing)
            return IconMap.bluetoothSearching;
        return IconMap.bluetooth;
    }

    function cardIconName(hasAdapter, isPowered, hasConnected, discovering): string {
        return root.cardIcon(!!hasAdapter, false, !!isPowered, !!hasConnected, !!discovering, false).material;
    }

    function cardSubtitle(hasAdapter: bool, adapterBlocked: bool, adapterState: int, isPowered: bool, connectedDevices, connectingDevice, pairingDevice, discovering: bool): string {
        if (!hasAdapter)
            return qsTr("No adapter");
        if (adapterBlocked)
            return qsTr("Blocked (rfkill)");
        if (adapterState === BluetoothAdapterState.Enabling) // qmllint disable
            return qsTr("Enabling…");
        if (adapterState === BluetoothAdapterState.Disabling) // qmllint disable
            return qsTr("Disabling…");
        if (!isPowered)
            return qsTr("Off");
        if (pairingDevice)
            return qsTr("Pairing %1…").arg(root.displayName(pairingDevice));
        if (connectingDevice)
            return qsTr("Connecting %1…").arg(root.displayName(connectingDevice));

        const count = connectedDevices ? connectedDevices.length : 0;
        if (count === 1) {
            const dev = connectedDevices[0];
            const pct = root.batteryPercent(dev);
            return pct >= 0 ? qsTr("%1 · %2%").arg(root.displayName(dev)).arg(pct) : root.displayName(dev);
        }
        if (count > 1)
            return qsTr("%1 connected").arg(count);
        if (discovering)
            return qsTr("Scanning…");
        return qsTr("On — not connected");
    }

    function deviceIcon(device, isBusyPairing: bool): IconPair {
        if (!device)
            return IconMap.bluetooth;
        if (device.blocked)
            return IconMap.block;

        const iconName = String(device.icon || "").toLowerCase();
        if (iconName === "audio-headphones" || iconName.indexOf("headphone") !== -1)
            return IconMap.headphones;
        if (iconName === "audio-headset" || iconName.indexOf("headset") !== -1)
            return IconMap.headsetMic;
        if (iconName.indexOf("earbud") !== -1)
            return IconMap.earbuds;
        if (iconName === "audio-speakers" || iconName === "audio-card" || iconName === "multimedia-player" || iconName.indexOf("speaker") !== -1)
            return IconMap.speaker;
        if (iconName === "input-keyboard" || iconName.indexOf("keyboard") !== -1)
            return IconMap.keyboard;
        if (iconName === "input-mouse" || iconName.indexOf("mouse") !== -1)
            return IconMap.mouse;
        if (iconName === "input-gaming" || iconName.indexOf("gaming") !== -1 || iconName.indexOf("joystick") !== -1)
            return IconMap.videogameAsset;
        if (iconName === "input-tablet" || iconName.indexOf("tablet") !== -1)
            return IconMap.tablet;
        if (iconName === "phone" || iconName.indexOf("phone") !== -1)
            return IconMap.smartphone;
        if (iconName === "computer" || iconName === "network-wireless" || iconName.indexOf("computer") !== -1)
            return IconMap.computer;
        if (iconName.indexOf("camera") !== -1)
            return IconMap.photoCamera;
        if (iconName === "printer" || iconName.indexOf("print") !== -1)
            return IconMap.printIcon;
        if (iconName === "video-display" || iconName.indexOf("display") !== -1 || iconName.indexOf("tv") !== -1)
            return IconMap.tv;
        if (iconName.indexOf("watch") !== -1)
            return IconMap.watch;
        if (iconName.indexOf("audio") !== -1)
            return IconMap.bluetoothAudio;

        if (device.connected)
            return IconMap.bluetoothConnected;
        if (device.pairing || isBusyPairing)
            return IconMap.bluetoothSearching;
        return IconMap.bluetooth;
    }

    function deviceSubtitle(device, busyAction: string, hasRssi: bool, rssi: int, compact: bool): string {
        if (!device)
            return "";
        if (device.pairing || busyAction === "pairing")
            return qsTr("Pairing…");
        if (device.state === BluetoothDeviceState.Connecting || busyAction === "connecting") // qmllint disable
            return qsTr("Connecting…");
        if (device.state === BluetoothDeviceState.Disconnecting || busyAction === "disconnecting") // qmllint disable
            return qsTr("Disconnecting…");

        if (device.blocked)
            return device.paired ? qsTr("Blocked · Paired") : qsTr("Blocked");

        const parts = [];
        if (device.connected) {
            parts.push(qsTr("Connected"));
            if (!compact && device.trusted)
                parts.push(qsTr("Trusted"));
            if (!compact && device.wakeAllowed)
                parts.push(qsTr("Wake"));
            return parts.join(" · ");
        }

        if (device.paired) {
            parts.push(qsTr("Paired"));
            if (!compact && device.trusted)
                parts.push(qsTr("Trusted"));
            if (!compact && device.wakeAllowed)
                parts.push(qsTr("Wake"));
            return parts.join(" · ");
        }

        parts.push(qsTr("Available"));
        if (hasRssi)
            parts.push(qsTr("%1 (%2 dBm)").arg(root.rssiQualityLabel(rssi)).arg(rssi));
        return parts.join(" · ");
    }

    function displayName(device): string {
        if (!device)
            return "";
        return device.name || device.deviceName || device.address || qsTr("Unknown device");
    }

    function hasCustomAlias(device): bool {
        if (!device)
            return false;
        const alias  = (device.name || "").trim();
        const hwName = (device.deviceName || "").trim();
        return alias.length > 0 && hwName.length > 0 && alias !== hwName;
    }

    function headerSubtitle(adapterAvailable: bool, adapterBlocked: bool, adapterState: int, adapterEnabled: bool, connectedDevices, connectingDevice, disconnectingDevice, pairingDevice, isDiscovering: bool): string {
        if (!adapterAvailable)
            return qsTr("No Bluetooth adapter found");
        if (adapterBlocked)
            return qsTr("Adapter blocked by rfkill");
        if (adapterState === BluetoothAdapterState.Enabling) // qmllint disable
            return qsTr("Enabling Bluetooth…");
        if (adapterState === BluetoothAdapterState.Disabling) // qmllint disable
            return qsTr("Disabling Bluetooth…");
        if (!adapterEnabled)
            return qsTr("Bluetooth is off");
        if (pairingDevice)
            return qsTr("Pairing with %1…").arg(root.displayName(pairingDevice));
        if (connectingDevice)
            return qsTr("Connecting to %1…").arg(root.displayName(connectingDevice));
        if (disconnectingDevice)
            return qsTr("Disconnecting from %1…").arg(root.displayName(disconnectingDevice));

        const count = connectedDevices ? connectedDevices.length : 0;
        if (count === 1)
            return qsTr("Connected to %1").arg(root.displayName(connectedDevices[0]));
        if (count > 1)
            return qsTr("%1 devices connected").arg(count);
        return isDiscovering ? qsTr("Scanning for nearby devices…") : qsTr("Tap a device to connect");
    }

    function isLowBattery(device): bool {
        return !!(device && device.batteryAvailable && device.battery <= 0.2);
    }

    function rssiQualityLabel(rssi: int): string {
        if (rssi >= -55)
            return qsTr("Strong");
        if (rssi >= -70)
            return qsTr("Good");
        if (rssi >= -82)
            return qsTr("Fair");
        return qsTr("Weak");
    }

    function stateString(device): string {
        return root.deviceSubtitle(device, "", false, 0, true);
    }

    function timeoutLabel(seconds: int): string {
        if (seconds <= 0)
            return qsTr("Always");
        if (seconds < 60)
            return qsTr("%1 sec").arg(seconds);
        if (seconds % 60 === 0) {
            const mins = seconds / 60;
            return mins === 1 ? qsTr("1 min") : qsTr("%1 min").arg(mins);
        }
        return qsTr("%1 sec").arg(seconds);
    }
}
