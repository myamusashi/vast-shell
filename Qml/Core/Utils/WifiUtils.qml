pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking

import qs.Core.Utils

Singleton {
    id: root

    function connectivityLabel(connectivity: int): string {
        switch (connectivity) {
        case NetworkConnectivity.Full:
            return qsTr("Full internet");
        case NetworkConnectivity.Limited:
            return qsTr("Limited connectivity");
        case NetworkConnectivity.Portal:
            return qsTr("Sign-in required");
        case NetworkConnectivity.None:
            return qsTr("No internet");
        default:
            return qsTr("Checking connectivity…");
        }
    }

    function connectivityShortIssue(connectivity: int): string {
        switch (connectivity) {
        case NetworkConnectivity.Limited:
            return qsTr("Limited");
        case NetworkConnectivity.Portal:
            return qsTr("Sign-in required");
        case NetworkConnectivity.None:
            return qsTr("No internet");
        default:
            return "";
        }
    }

    function displayName(network): string {
        if (!network || !network.name || network.name.length === 0)
            return qsTr("Hidden network");
        return network.name;
    }

    function failReasonMessage(reason: int, ssid: string): string {
        const label = ssid && ssid.length > 0 ? ssid : qsTr("this network");
        switch (reason) {
        case ConnectionFailReason.NoSecrets:
            return qsTr("Incorrect password or authentication required for \"%1\".").arg(label);
        case ConnectionFailReason.WifiAuthTimeout:
            return qsTr("Authentication timed out for \"%1\".").arg(label);
        case ConnectionFailReason.WifiClientFailed:
            return qsTr("Could not connect to \"%1\".").arg(label);
        case ConnectionFailReason.WifiClientDisconnected:
            return qsTr("Connection to \"%1\" was interrupted.").arg(label);
        case ConnectionFailReason.WifiNetworkLost:
            return qsTr("Network \"%1\" is no longer in range.").arg(label);
        default:
            return qsTr("Failed to connect to \"%1\".").arg(label);
        }
    }

    function handleConnectionFailed(network, reason, showPsk) {
        if (reason === ConnectionFailReason.NoSecrets && showPsk)
            showPsk(network);
    }

    function hiddenErrorMessage(code: string): string {
        switch (code) {
        case "noInterface":
            return qsTr("No Wi-Fi adapter is available.");
        case "emptySsid":
            return qsTr("Enter the hidden network name (SSID).");
        case "ssidTooLong":
            return qsTr("Network name must be 32 bytes or fewer.");
        case "unsupportedSecurity":
            return qsTr("Unsupported Wi-Fi security mode.");
        case "invalidPsk":
            return qsTr("Password must be 8–63 characters (or a 64-character hex key).");
        case "dbusUnavailable":
            return qsTr("System D-Bus / NetworkManager is unavailable.");
        case "deviceNotFound":
            return qsTr("Could not locate the Wi-Fi device in NetworkManager.");
        case "activationFailed":
            return qsTr("Could not activate the hidden Wi-Fi connection.");
        default:
            return code;
        }
    }

    function iconFor(strength, locked) {
        return root.themedIconFor(Number(strength ?? 0), !!locked).material;
    }

    function isEapSecurity(security: int): bool {
        return security === WifiSecurityType.WpaEap || security === WifiSecurityType.Wpa2Eap || security === WifiSecurityType.Wpa3SuiteB192 || security === WifiSecurityType.DynamicWep || security === WifiSecurityType.Leap;
    }

    function isSecured(network): bool {
        if (!network)
            return false;
        const sec = network.security;
        return sec !== WifiSecurityType.Open && sec !== WifiSecurityType.Owe && sec !== WifiSecurityType.Unknown;
    }

    function isValidPsk(password: string): bool {
        const len = password.length;
        if (len >= 8 && len <= 63)
            return true;
        if (len === 64)
            return /^[0-9a-fA-F]{64}$/.test(password);
        return false;
    }

    function securityLabel(security: int): string {
        switch (security) {
        case WifiSecurityType.Open:
            return qsTr("Open");
        case WifiSecurityType.Owe:
            return qsTr("OWE");
        case WifiSecurityType.StaticWep:
            return qsTr("WEP");
        case WifiSecurityType.DynamicWep:
            return qsTr("Dynamic WEP");
        case WifiSecurityType.Leap:
            return qsTr("LEAP");
        case WifiSecurityType.WpaPsk:
            return qsTr("WPA");
        case WifiSecurityType.Wpa2Psk:
            return qsTr("WPA2");
        case WifiSecurityType.Sae:
            return qsTr("WPA3");
        case WifiSecurityType.WpaEap:
            return qsTr("WPA Enterprise");
        case WifiSecurityType.Wpa2Eap:
            return qsTr("WPA2 Enterprise");
        case WifiSecurityType.Wpa3SuiteB192:
            return qsTr("WPA3 Enterprise");
        default:
            return "";
        }
    }

    function signalPercent(strength: real): int {
        return Math.max(0, Math.min(100, Math.round(Number(strength ?? 0) * 100)));
    }

    function signalQualityLabel(strength: real): string {
        const value = Number(strength ?? 0);
        if (value >= 0.75)
            return qsTr("Excellent");
        if (value >= 0.5)
            return qsTr("Good");
        if (value >= 0.25)
            return qsTr("Fair");
        return qsTr("Weak");
    }

    function sorted(networks) {
        return [...(networks ?? [])].sort((a, b) => {
            if (a.connected !== b.connected)
                return b.connected - a.connected;
            const aConnecting = a.state === ConnectionState.Connecting;
            const bConnecting = b.state === ConnectionState.Connecting;
            if (aConnecting !== bConnecting)
                return bConnecting - aConnecting;
            if (a.known !== b.known)
                return b.known - a.known;
            if (b.signalStrength !== a.signalStrength)
                return b.signalStrength - a.signalStrength;
            return (a.name ?? "").localeCompare(b.name ?? "");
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
        if (!network || network.connected || network.stateChanging)
            return;
        if (network.known || network.security === WifiSecurityType.Open || network.security === WifiSecurityType.Owe)
            network.connect();
        else if (showPsk)
            showPsk(network);
    }
}
