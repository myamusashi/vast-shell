pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking

Singleton {
    id: root

    readonly property bool isLittleEndian: new Uint8Array(new Uint32Array([0x01020304]).buffer)[0] === 0x04

    function               buildIpPatch(originalConfig, editedConfig, ipv6Mode) {
        const patch            = {};
        const editedMethod     = editedConfig.method;
        const originalMethod   = originalConfig.method;
        const methodChanged    = editedMethod !== originalMethod;
        const disabledOrIgnore = editedMethod === "disabled" || editedMethod === "ignore";

        if (methodChanged)
            patch["method"] = editedMethod;

        const originalAddressesJson = JSON.stringify(originalConfig.addresses ?? []);
        const editedAddressesJson   = JSON.stringify(editedConfig.addresses ?? []);
        const addressesChanged      = originalAddressesJson !== editedAddressesJson;
        const gatewayChanged        = (originalConfig.gateway ?? "").trim() !== (editedConfig.gateway ?? "").trim();

        if (editedMethod === "manual") {
            if (methodChanged || addressesChanged) {
                patch["address-data"] = (editedConfig.addresses ?? []).map(entry => ({
                            address: String(entry.address ?? "").trim(),
                            prefix: parseInt(String(entry.prefix ?? "").trim(), 10)
                        }));
                patch["addresses"]    = null;
            }
            if (methodChanged || gatewayChanged) {
                const gatewayText = (editedConfig.gateway ?? "").trim();
                patch["gateway"]  = gatewayText.length > 0 ? gatewayText : null;
            }
        } else if (originalMethod === "manual") {
            patch["address-data"] = null;
            patch["addresses"]    = null;
            patch["gateway"]      = null;
        }

        const originalDnsList = root.parseCsvList(originalConfig.dnsText ?? "");
        const editedDnsList   = disabledOrIgnore ? [] : root.parseCsvList(editedConfig.dnsText ?? "");
        if (JSON.stringify(originalDnsList) !== JSON.stringify(editedDnsList) || (methodChanged && disabledOrIgnore)) {
            if (editedDnsList.length === 0) {
                patch["dns"]      = null;
                patch["dns-data"] = null;
            } else {
                if (ipv6Mode)
                    patch["dns"] = editedDnsList.map(ipText => root.encodeIpv6Bytes(ipText));
                else
                    patch["dns"] = editedDnsList.map(ipText => root.encodeIpv4Uint32(ipText));
                patch["dns-data"] = null;
            }
        }

        const originalSearchList = root.parseCsvList(originalConfig.dnsSearchText ?? "");
        const editedSearchList   = disabledOrIgnore ? [] : root.parseCsvList(editedConfig.dnsSearchText ?? "");
        if (JSON.stringify(originalSearchList) !== JSON.stringify(editedSearchList) || (methodChanged && disabledOrIgnore))
            patch["dns-search"] = editedSearchList.length > 0 ? editedSearchList : null;

        const supportsAutoDns = editedMethod === "auto" || editedMethod === "dhcp";
        const editedIgnoreDns = supportsAutoDns ? Boolean(editedConfig.ignoreAutoDns) : false;
        if (Boolean(originalConfig.ignoreAutoDns) !== editedIgnoreDns)
            patch["ignore-auto-dns"] = editedIgnoreDns;

        const editedNeverDefault = disabledOrIgnore ? false : Boolean(editedConfig.neverDefault);
        if (Boolean(originalConfig.neverDefault) !== editedNeverDefault)
            patch["never-default"] = editedNeverDefault;

        if (ipv6Mode) {
            const editedPrivacy = disabledOrIgnore ? -1 : Number(editedConfig.ip6Privacy);
            if (Number(originalConfig.ip6Privacy) !== editedPrivacy)
                patch["ip6-privacy"] = editedPrivacy;
        }

        return patch;
    }

    function               buildWritePatch(originalState, editedState, wirelessMode) {
        const patch           = {};
        const connectionPatch = {};

        const editedName      = (editedState.connection.id ?? "").trim();
        if (editedName !== (originalState.connection.id ?? "").trim())
            connectionPatch["id"] = editedName;

        if (Boolean(editedState.connection.autoconnect) !== Boolean(originalState.connection.autoconnect))
            connectionPatch["autoconnect"] = Boolean(editedState.connection.autoconnect);

        const editedPriority   = parseInt(String(editedState.connection.autoconnectPriority ?? "0").trim(), 10);
        const originalPriority = parseInt(String(originalState.connection.autoconnectPriority ?? "0").trim(), 10);
        if (editedPriority !== originalPriority)
            connectionPatch["autoconnect-priority"] = editedPriority;

        if (Number(editedState.connection.metered) !== Number(originalState.connection.metered))
            connectionPatch["metered"] = Number(editedState.connection.metered);

        const editedInterface   = (editedState.connection.interfaceName ?? "").trim();
        const originalInterface = (originalState.connection.interfaceName ?? "").trim();
        if (editedInterface !== originalInterface)
            connectionPatch["interface-name"] = editedInterface.length > 0 ? editedInterface : null;

        if (Object.keys(connectionPatch).length > 0)
            patch["connection"] = connectionPatch;

        if (wirelessMode) {
            const wirelessPatch = {};
            if ((editedState.wifi.band ?? "") !== (originalState.wifi.band ?? ""))
                wirelessPatch["band"] = editedState.wifi.band.length > 0 ? editedState.wifi.band : null;

            if (Boolean(editedState.wifi.hidden) !== Boolean(originalState.wifi.hidden))
                wirelessPatch["hidden"] = Boolean(editedState.wifi.hidden);

            if ((editedState.wifi.clonedMacAddress ?? "") !== (originalState.wifi.clonedMacAddress ?? ""))
                wirelessPatch["cloned-mac-address"] = editedState.wifi.clonedMacAddress.length > 0 ? editedState.wifi.clonedMacAddress : null;

            if (Object.keys(wirelessPatch).length > 0)
                patch["802-11-wireless"] = wirelessPatch;

            if (editedState.wifi.supportsPsk && (editedState.wifi.password ?? "").length > 0)
                patch["802-11-wireless-security"] = {
                    psk: editedState.wifi.password
                };
        } else {
            const ethernetPatch = {};
            if (Boolean(editedState.ethernet.autoNegotiate) !== Boolean(originalState.ethernet.autoNegotiate))
                ethernetPatch["auto-negotiate"] = Boolean(editedState.ethernet.autoNegotiate);

            const editedMtuText   = String(editedState.ethernet.mtu ?? "").trim();
            const originalMtuText = String(originalState.ethernet.mtu ?? "").trim();
            if (editedMtuText !== originalMtuText) {
                const parsedMtu      = editedMtuText.length > 0 ? parseInt(editedMtuText, 10) : 0;
                ethernetPatch["mtu"] = parsedMtu > 0 ? parsedMtu : null;
            }

            if ((editedState.ethernet.clonedMacAddress ?? "") !== (originalState.ethernet.clonedMacAddress ?? ""))
                ethernetPatch["cloned-mac-address"] = editedState.ethernet.clonedMacAddress.length > 0 ? editedState.ethernet.clonedMacAddress : null;

            if (Object.keys(ethernetPatch).length > 0)
                patch["802-3-ethernet"] = ethernetPatch;
        }

        const ipv4Patch = root.buildIpPatch(originalState.ipv4, editedState.ipv4, false);
        if (Object.keys(ipv4Patch).length > 0)
            patch["ipv4"] = ipv4Patch;

        const ipv6Patch = root.buildIpPatch(originalState.ipv6, editedState.ipv6, true);
        if (Object.keys(ipv6Patch).length > 0)
            patch["ipv6"] = ipv6Patch;

        return patch;
    }

    function               canEdit(network): bool {
        if (!root.isNetworkManagerBackend() || !network || !network.known)
            return false;
        const settingsList = network.nmSettings;
        return Boolean(settingsList && settingsList.length > 0);
    }

    function               decodeIpv4Uint32(value): string {
        if (typeof value === "string")
            return value.trim();
        if (typeof value !== "number" || !isFinite(value))
            return "";
        const unsignedValue = value >>> 0;
        if (root.isLittleEndian)
            return `${unsignedValue & 0xff}.${(unsignedValue >>> 8) & 0xff}.${(unsignedValue >>> 16) & 0xff}.${(unsignedValue >>> 24) & 0xff}`;
        return `${(unsignedValue >>> 24) & 0xff}.${(unsignedValue >>> 16) & 0xff}.${(unsignedValue >>> 8) & 0xff}.${unsignedValue & 0xff}`;
    }

    function               decodeIpv6Bytes(value): string {
        if (typeof value === "string")
            return value.trim();

        let bytes = null;
        if (value instanceof ArrayBuffer)
            bytes = new Uint8Array(value);
        else if (ArrayBuffer.isView(value))
            bytes = new Uint8Array(value.buffer, value.byteOffset, value.byteLength);
        else if (Array.isArray(value))
            bytes = value;

        if (!bytes || bytes.length !== 16)
            return "";

        const groups = [];
        for (let index = 0; index < 16; index += 2) {
            const highByte = Number(bytes[index]) & 0xff;
            const lowByte  = Number(bytes[index + 1]) & 0xff;
            groups.push((highByte << 8) | lowByte);
        }

        let bestStart    = -1;
        let bestLength   = 0;
        let currentStart = -1;
        let currentLen   = 0;

        for (let index = 0; index < groups.length; index++) {
            if (groups[index] === 0) {
                if (currentStart === -1)
                    currentStart = index;
                currentLen++;
                if (currentLen > bestLength) {
                    bestStart  = currentStart;
                    bestLength = currentLen;
                }
            } else {
                currentStart = -1;
                currentLen   = 0;
            }
        }

        if (bestLength < 2)
            return groups.map(group => group.toString(16)).join(":");

        const leftPart  = groups.slice(0, bestStart).map(group => group.toString(16)).join(":");
        const rightPart = groups.slice(bestStart + bestLength).map(group => group.toString(16)).join(":");
        return `${leftPart}::${rightPart}`;
    }

    function               encodeIpv4Uint32(ipText) {
        const octets = root.parseIpv4Octets(ipText);
        if (!octets)
            return 0;
        if (root.isLittleEndian)
            return ((octets[0]) | (octets[1] << 8) | (octets[2] << 16) | (octets[3] << 24)) >>> 0;
        return ((octets[0] << 24) | (octets[1] << 16) | (octets[2] << 8) | octets[3]) >>> 0;
    }

    function               encodeIpv6Bytes(ipText) {
        const groups = root.expandIpv6Hextets(ipText);
        if (!groups)
            return new ArrayBuffer(16);
        const bytes = new Uint8Array(16);
        for (let index = 0; index < 8; index++) {
            bytes[index * 2]     = (groups[index] >>> 8) & 0xff;
            bytes[index * 2 + 1] = groups[index] & 0xff;
        }
        return bytes.buffer;
    }

    function               expandIpv6Hextets(ipText) {
        const trimmed = String(ipText ?? "").trim();
        if (trimmed.length === 0)
            return null;

        const doubleColonParts = trimmed.split("::");
        if (doubleColonParts.length > 2)
            return null;

        function parseSection(sectionText) {
            if (sectionText.length === 0)
                return [];
            const tokens = sectionText.split(":");
            const result = [];
            for (let index = 0; index < tokens.length; index++) {
                const token = tokens[index];
                if (token.indexOf(".") !== -1) {
                    if (index !== tokens.length - 1)
                        return null;
                    const octets = root.parseIpv4Octets(token);
                    if (!octets)
                        return null;
                    result.push((octets[0] << 8) | octets[1]);
                    result.push((octets[2] << 8) | octets[3]);
                } else {
                    if (!/^[0-9a-fA-F]{1,4}$/.test(token))
                        return null;
                    result.push(parseInt(token, 16));
                }
            }
            return result;
        }

        const leftGroups = parseSection(doubleColonParts[0]);
        if (!leftGroups)
            return null;

        if (doubleColonParts.length === 1)
            return leftGroups.length === 8 ? leftGroups : null;

        const rightGroups = parseSection(doubleColonParts[1]);
        if (!rightGroups)
            return null;

        const missingZeros = 8 - (leftGroups.length + rightGroups.length);
        if (missingZeros < 1)
            return null;

        const expanded = leftGroups.slice();
        for (let index = 0; index < missingZeros; index++)
            expanded.push(0);
        return expanded.concat(rightGroups);
    }

    function               isNetworkManagerBackend(): bool {
        return Networking.backend === NetworkBackendType.NetworkManager;
    }

    function               isValidIpv4(ipText): bool {
        return root.parseIpv4Octets(ipText) !== null;
    }

    function               isValidIpv6(ipText): bool {
        return root.expandIpv6Hextets(ipText) !== null;
    }

    function               parseCsvList(text) {
        return String(text ?? "").split(/[\s,;]+/).map(item => item.trim()).filter(item => item.length > 0);
    }

    function               parseIpv4Octets(ipText) {
        const trimmed = String(ipText ?? "").trim();
        const match   = /^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/.exec(trimmed);
        if (!match)
            return null;
        const octets = [];
        for (let index = 1; index <= 4; index++) {
            const token = match[index];
            if (token.length > 1 && token.startsWith("0"))
                return null;
            const parsed = parseInt(token, 10);
            if (isNaN(parsed) || parsed < 0 || parsed > 255)
                return null;
            octets.push(parsed);
        }
        return octets;
    }

    function               profileDisplayName(nmSettings, index): string {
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

    function               readAddressList(section, defaultPrefix) {
        const addressData = section ? section["address-data"] : null;
        if (!Array.isArray(addressData))
            return [];
        const entries = [];
        for (let index = 0; index < addressData.length; index++) {
            const item = addressData[index];
            if (!item || !item.address)
                continue;
            entries.push({
                address: String(item.address),
                prefix: String(item.prefix !== undefined ? item.prefix : defaultPrefix)
            });
        }
        return entries;
    }

    function               readDnsServers(section, ipv6Mode): string {
        if (!section)
            return "";
        const dnsData = section["dns-data"];
        if (Array.isArray(dnsData) && dnsData.length > 0)
            return dnsData.map(entry => String(entry).trim()).filter(entry => entry.length > 0).join(", ");

        const dnsRaw = section["dns"];
        if (!Array.isArray(dnsRaw) || dnsRaw.length === 0)
            return "";

        const decoded = [];
        for (let index = 0; index < dnsRaw.length; index++) {
            const text = ipv6Mode ? root.decodeIpv6Bytes(dnsRaw[index]) : root.decodeIpv4Uint32(dnsRaw[index]);
            if (text.length > 0)
                decoded.push(text);
        }
        return decoded.join(", ");
    }

    function               readFormState(nmSettings, wirelessMode) {
        const raw          = nmSettings ? (nmSettings.read() ?? {}) : {};
        const connection   = raw["connection"] ?? {};
        const wireless     = raw["802-11-wireless"] ?? {};
        const wifiSecurity = raw["802-11-wireless-security"] ?? {};
        const ethernet     = raw["802-3-ethernet"] ?? {};
        const ipv4         = raw["ipv4"] ?? {};
        const ipv6         = raw["ipv6"] ?? {};
        const keyMgmt      = String(wifiSecurity["key-mgmt"] ?? "");

        return {
            connection: {
                id: String(connection["id"] ?? (nmSettings ? (nmSettings.id ?? "") : "")),
                uuid: String(connection["uuid"] ?? (nmSettings ? (nmSettings.uuid ?? "") : "")),
                autoconnect: connection["autoconnect"] !== undefined ? Boolean(connection["autoconnect"]) : true,
                autoconnectPriority: String(connection["autoconnect-priority"] !== undefined ? Number(connection["autoconnect-priority"]) : 0),
                metered: connection["metered"] !== undefined ? Number(connection["metered"]) : 0,
                interfaceName: String(connection["interface-name"] ?? "")
            },
            wifi: {
                band: String(wireless["band"] ?? ""),
                hidden: Boolean(wireless["hidden"] ?? false),
                clonedMacAddress: String(wireless["cloned-mac-address"] ?? ""),
                keyMgmt: keyMgmt,
                supportsPsk: wirelessMode && (keyMgmt === "wpa-psk" || keyMgmt === "sae"),
                password: ""
            },
            ethernet: {
                autoNegotiate: Boolean(ethernet["auto-negotiate"] ?? false),
                mtu: ethernet["mtu"] !== undefined && Number(ethernet["mtu"]) > 0 ? String(Number(ethernet["mtu"])) : "",
                clonedMacAddress: String(ethernet["cloned-mac-address"] ?? "")
            },
            ipv4: {
                method: String(ipv4["method"] ?? "auto"),
                addresses: root.readAddressList(ipv4, 24),
                gateway: String(ipv4["gateway"] ?? ""),
                dnsText: root.readDnsServers(ipv4, false),
                dnsSearchText: Array.isArray(ipv4["dns-search"]) ? ipv4["dns-search"].join(", ") : "",
                ignoreAutoDns: Boolean(ipv4["ignore-auto-dns"] ?? false),
                neverDefault: Boolean(ipv4["never-default"] ?? false)
            },
            ipv6: {
                method: String(ipv6["method"] ?? "auto"),
                addresses: root.readAddressList(ipv6, 64),
                gateway: String(ipv6["gateway"] ?? ""),
                dnsText: root.readDnsServers(ipv6, true),
                dnsSearchText: Array.isArray(ipv6["dns-search"]) ? ipv6["dns-search"].join(", ") : "",
                ignoreAutoDns: Boolean(ipv6["ignore-auto-dns"] ?? false),
                neverDefault: Boolean(ipv6["never-default"] ?? false),
                ip6Privacy: ipv6["ip6-privacy"] !== undefined ? Number(ipv6["ip6-privacy"]) : -1
            }
        };
    }

    function               statesEqual(firstState, secondState, wirelessMode): bool {
        if (!firstState || !secondState)
            return true;
        if (wirelessMode && (secondState.wifi.password ?? "").length > 0)
            return false;
        const patch = root.buildWritePatch(firstState, secondState, wirelessMode);
        return Object.keys(patch).length === 0;
    }

    function               validateFormState(state, wirelessMode) {
        if (!state)
            return {
                valid: false,
                error: qsTr("No connection profile loaded.")
            };

        const name = (state.connection.id ?? "").trim();
        if (name.length === 0)
            return {
                valid: false,
                error: qsTr("Connection name cannot be empty.")
            };

        const priorityText = String(state.connection.autoconnectPriority ?? "0").trim();
        if (!/^-?\d+$/.test(priorityText))
            return {
                valid: false,
                error: qsTr("Autoconnect priority must be an integer.")
            };

        const priority = parseInt(priorityText, 10);
        if (priority < -999 || priority > 999)
            return {
                valid: false,
                error: qsTr("Autoconnect priority must be between -999 and 999.")
            };

        if (wirelessMode) {
            const password = state.wifi.password ?? "";
            if (state.wifi.supportsPsk && password.length > 0) {
                const isHexKey = /^[0-9a-fA-F]{64}$/.test(password);
                if (!isHexKey && (password.length < 8 || password.length > 63))
                    return {
                        valid: false,
                        error: qsTr("Wi-Fi password must be 8–63 characters (or a 64-character hex key).")
                    };
            }
        } else {
            const mtuText = String(state.ethernet.mtu ?? "").trim();
            if (mtuText.length > 0) {
                if (!/^\d+$/.test(mtuText))
                    return {
                        valid: false,
                        error: qsTr("MTU must be a positive integer (or empty for automatic).")
                    };
                const mtu = parseInt(mtuText, 10);
                if (mtu !== 0 && (mtu < 68 || mtu > 9000))
                    return {
                        valid: false,
                        error: qsTr("MTU must be 0 (automatic) or between 68 and 9000.")
                    };
            }
        }

        const ipv4Validation = root.validateIpSection(state.ipv4, false);
        if (!ipv4Validation.valid)
            return ipv4Validation;

        const ipv6Validation = root.validateIpSection(state.ipv6, true);
        if (!ipv6Validation.valid)
            return ipv6Validation;

        return {
            valid: true,
            error: ""
        };
    }

    function               validateIpSection(config, ipv6Mode) {
        const label            = ipv6Mode ? "IPv6" : "IPv4";
        const maxPrefix        = ipv6Mode ? 128 : 32;
        const disabledOrIgnore = config.method === "disabled" || config.method === "ignore";

        if (config.method === "manual") {
            const addresses = config.addresses ?? [];
            if (addresses.length === 0)
                return {
                    valid: false,
                    error: qsTr("%1 manual mode requires at least one IP address.").arg(label)
                };

            for (let index = 0; index < addresses.length; index++) {
                const addressText = String(addresses[index].address ?? "").trim();
                const prefixText  = String(addresses[index].prefix ?? "").trim();
                const addressOk   = ipv6Mode ? root.isValidIpv6(addressText) : root.isValidIpv4(addressText);
                if (!addressOk)
                    return {
                        valid: false,
                        error: qsTr("Invalid %1 address: \"%2\".").arg(label).arg(addressText)
                    };

                if (!/^\d+$/.test(prefixText))
                    return {
                        valid: false,
                        error: qsTr("Invalid %1 prefix for \"%2\".").arg(label).arg(addressText)
                    };

                const prefix = parseInt(prefixText, 10);
                if (prefix < 1 || prefix > maxPrefix)
                    return {
                        valid: false,
                        error: qsTr("%1 prefix must be between 1 and %2.").arg(label).arg(maxPrefix)
                    };
            }

            const gatewayText = String(config.gateway ?? "").trim();
            if (gatewayText.length > 0) {
                const gatewayOk = ipv6Mode ? root.isValidIpv6(gatewayText) : root.isValidIpv4(gatewayText);
                if (!gatewayOk)
                    return {
                        valid: false,
                        error: qsTr("Invalid %1 gateway address: \"%2\".").arg(label).arg(gatewayText)
                    };
            }
        }

        if (!disabledOrIgnore) {
            const dnsList = root.parseCsvList(config.dnsText ?? "");
            for (let index = 0; index < dnsList.length; index++) {
                const dnsIp = dnsList[index];
                const dnsOk = ipv6Mode ? root.isValidIpv6(dnsIp) : root.isValidIpv4(dnsIp);
                if (!dnsOk)
                    return {
                        valid: false,
                        error: qsTr("Invalid %1 DNS server: \"%2\".").arg(label).arg(dnsIp)
                    };
            }
        }

        return {
            valid: true,
            error: ""
        };
    }
}
