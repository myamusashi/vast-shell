pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    function availableDevices(devices, hideUnnamed: bool, busyActions, inspector, detailsRevision: int): var {
        if (!devices || devices.length === 0)
            return [];
        // Touch detailsRevision so QML re-evaluates sorting when RSSI updates arrive.
        void detailsRevision;
        const busy = busyActions || ({});
        const list = [];
        for (let i = 0; i < devices.length; i++) {
            const d = devices[i];
            if (!d || d.blocked || d.paired)
                continue;
            const pairing = !!d.pairing || busy[d.dbusPath] === "pairing";
            if (hideUnnamed && !pairing && root.isUnnamed(d))
                continue;
            list.push(d);
        }

        return list.sort((a, b) => {
            const aPairing = (!!a.pairing || busy[a.dbusPath] === "pairing") ? 1 : 0;
            const bPairing = (!!b.pairing || busy[b.dbusPath] === "pairing") ? 1 : 0;
            if (aPairing !== bPairing)
                return bPairing - aPairing;

            const aUnnamed = root.isUnnamed(a) ? 1 : 0;
            const bUnnamed = root.isUnnamed(b) ? 1 : 0;
            if (aUnnamed !== bUnnamed)
                return aUnnamed - bUnnamed;

            if (inspector) {
                const aHasRssi = inspector.hasDeviceRssi(a.dbusPath);
                const bHasRssi = inspector.hasDeviceRssi(b.dbusPath);
                if (aHasRssi !== bHasRssi)
                    return bHasRssi ? 1 : -1;
                if (aHasRssi && bHasRssi) {
                    const aRssi = inspector.deviceRssi(a.dbusPath);
                    const bRssi = inspector.deviceRssi(b.dbusPath);
                    if (aRssi !== bRssi)
                        return bRssi - aRssi;
                }
            }

            return root.sortKey(a).localeCompare(root.sortKey(b));
        });
    }

    function blockedDevices(devices): var {
        if (!devices || devices.length === 0)
            return [];
        return [...devices].filter(d => d && d.blocked).sort((a, b) => root.sortKey(a).localeCompare(root.sortKey(b)));
    }

    function connectedDevices(devices): var {
        if (!devices || devices.length === 0)
            return [];
        return [...devices].filter(d => d && !d.blocked && d.connected).sort((a, b) => root.sortKey(a).localeCompare(root.sortKey(b)));
    }

    function hiddenUnnamedCount(devices, busyActions): int {
        if (!devices || devices.length === 0)
            return 0;
        const busy = busyActions || ({});
        let count  = 0;
        for (let i = 0; i < devices.length; i++) {
            const d = devices[i];
            if (!d || d.blocked || d.paired)
                continue;
            const pairing = !!d.pairing || busy[d.dbusPath] === "pairing";
            if (!pairing && root.isUnnamed(d))
                count++;
        }
        return count;
    }

    function isUnnamed(device): bool {
        if (!device)
            return true;
        const hwName = (device.deviceName || "").trim();
        if (hwName.length > 0)
            return false;
        const alias = (device.name || "").trim();
        if (alias.length === 0)
            return true;
        return root.normalizeMac(alias) === root.normalizeMac(device.address);
    }

    function normalizeMac(value): string {
        return String(value || "").replace(/[:\-\s]/g, "").toLowerCase();
    }

    function pairedDevices(devices, busyActions): var {
        if (!devices || devices.length === 0)
            return [];
        const busy = busyActions || ({});
        return [...devices].filter(d => d && !d.blocked && d.paired).sort((a, b) => {
            if (a.connected !== b.connected)
                return b.connected ? 1 : -1;
            const aBusy = busy[a.dbusPath] ? 1 : 0;
            const bBusy = busy[b.dbusPath] ? 1 : 0;
            if (aBusy !== bBusy)
                return bBusy - aBusy;
            return root.sortKey(a).localeCompare(root.sortKey(b));
        });
    }

    function sortKey(device): string {
        if (!device)
            return "";
        return String(device.name || device.deviceName || device.address || "").toLowerCase();
    }
}
