pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking
import Vast.Network

Singleton {
    id: root

    function buildWritePatch(originalState, editedState, wirelessMode) {
        return NetworkSettingsCodec.buildWritePatch(originalState, editedState, wirelessMode);
    }

    function canEdit(network): bool {
        if (!root.isNetworkManagerBackend() || !network || !network.known)
            return false;
        const settingsList = network.nmSettings;
        return Boolean(settingsList && settingsList.length > 0);
    }

    function formatValidationError(result): string {
        switch (result.code) {
        case "noProfile":
            return qsTr("No connection profile loaded.");
        case "emptyName":
            return qsTr("Connection name cannot be empty.");
        case "priorityNotInt":
            return qsTr("Autoconnect priority must be an integer.");
        case "priorityOutOfRange":
            return qsTr("Autoconnect priority must be between -999 and 999.");
        case "invalidPsk":
            return qsTr("Wi-Fi password must be 8–63 characters (or a 64-character hex key).");
        case "mtuNotPositiveInt":
            return qsTr("MTU must be a positive integer (or empty for automatic).");
        case "mtuOutOfRange":
            return qsTr("MTU must be 0 (automatic) or between 68 and 9000.");
        case "manualRequiresAddress":
            return qsTr("%1 manual mode requires at least one IP address.").arg(result.label);
        case "invalidIpAddress":
            return qsTr("Invalid %1 address: \"%2\".").arg(result.label).arg(result.value);
        case "invalidIpPrefix":
            return qsTr("Invalid %1 prefix for \"%2\".").arg(result.label).arg(result.value);
        case "prefixOutOfRange":
            return qsTr("%1 prefix must be between 1 and %2.").arg(result.label).arg(result.maxPrefix);
        case "invalidGateway":
            return qsTr("Invalid %1 gateway address: \"%2\".").arg(result.label).arg(result.value);
        case "invalidDns":
            return qsTr("Invalid %1 DNS server: \"%2\".").arg(result.label).arg(result.value);
        default:
            return "";
        }
    }

    function isNetworkManagerBackend(): bool {
        return Networking.backend === NetworkBackendType.NetworkManager;
    }

    function profileDisplayName(nmSettings, index): string {
        if (!nmSettings)
            return qsTr("Profile %1").arg(index + 1);
        if (nmSettings.id && nmSettings.id.length > 0)
            return nmSettings.id;
        const raw = nmSettings.read ? nmSettings.read() : null;
        if (raw && raw.connection && raw.connection.id)
            return String(raw.connection.id);
        if (nmSettings.uuid && nmSettings.uuid.length > 0)
            return nmSettings.uuid;
        return qsTr("Profile %1").arg(index + 1);
    }

    function readFormState(nmSettings, wirelessMode) {
        const raw          = nmSettings ? (nmSettings.read() ?? {}) : {};
        const fallbackId   = nmSettings ? (nmSettings.id ?? "") : "";
        const fallbackUuid = nmSettings ? (nmSettings.uuid ?? "") : "";
        return NetworkSettingsCodec.readFormState(raw, fallbackId, fallbackUuid, wirelessMode);
    }

    function statesEqual(firstState, secondState, wirelessMode): bool {
        return NetworkSettingsCodec.statesEqual(firstState, secondState, wirelessMode);
    }

    function validateFormState(state, wirelessMode) {
        const result = NetworkSettingsCodec.validateFormState(state ?? {}, wirelessMode);
        return {
            valid: Boolean(result.valid),
            error: result.valid ? "" : root.formatValidationError(result)
        };
    }

    function writePatch(nmSettings, originalState, editedState, wirelessMode): bool {
        return NetworkSettingsCodec.writePatch(nmSettings, originalState ?? {}, editedState ?? {}, wirelessMode);
    }
}
