pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking

import qs.Core.Utils

Singleton {
    id: root

    function handleConnectionFailed(network, reason, showPsk) {
        if (reason === ConnectionFailReason.NoSecrets && showPsk)
            showPsk(network);
    }

    function iconFor(strength, locked) {
        return root.themedIconFor(Number(strength ?? 0), !!locked).material;
    }

    function sorted(networks) {
        return [...(networks ?? [])].sort((a, b) => {
            if (a.connected !== b.connected)
                return b.connected - a.connected;
            if (a.known !== b.known)
                return b.known - a.known;
            return b.signalStrength - a.signalStrength;
        });
    }

    function themedIconFor(strength: real, locked: bool): IconPair {
        if (strength >= 0.8)
            return locked ? IconMap.networkWifiLocked : IconMap.networkWifi;
        if (strength >= 0.5)
            return locked ? IconMap.networkWifi3BarLocked : IconMap.networkWifi3Bar;
        if (strength >= 0.3)
            return locked ? IconMap.networkWifi2BarLocked : IconMap.networkWifi2Bar;
        if (strength >= 0.15)
            return locked ? IconMap.networkWifi1BarLocked : IconMap.networkWifi1Bar;
        return IconMap.signalWifi0Bar;
    }

    function tryConnect(network, showPsk) {
        if (!network || network.connected)
            return;
        if (network.known || network.security === WifiSecurityType.Open)
            network.connect();
        else if (showPsk)
            showPsk(network);
    }
}
