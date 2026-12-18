pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Menu
import qs.Components.Input

import "../../Components"

SettingsCard {
    id: root

    readonly property bool isDisabled: addressMethod === "disabled" || addressMethod === "ignore"
    readonly property var  methodModel: ipv6Mode ? [
        {
            display: qsTr("Automatic"),
            value: "auto"
        },
        {
            display: qsTr("DHCP Only"),
            value: "dhcp"
        },
        {
            display: qsTr("Manual (Static)"),
            value: "manual"
        },
        {
            display: qsTr("Link-Local Only"),
            value: "link-local"
        },
        {
            display: qsTr("Shared to Other Computers"),
            value: "shared"
        },
        {
            display: qsTr("Ignore"),
            value: "ignore"
        },
        {
            display: qsTr("Disabled"),
            value: "disabled"
        }
    ] : [
        {
            display: qsTr("Automatic (DHCP)"),
            value: "auto"
        },
        {
            display: qsTr("Manual (Static)"),
            value: "manual"
        },
        {
            display: qsTr("Link-Local Only"),
            value: "link-local"
        },
        {
            display: qsTr("Shared to Other Computers"),
            value: "shared"
        },
        {
            display: qsTr("Disabled"),
            value: "disabled"
        }
    ]
    readonly property var  privacyModel: [
        {
            display: qsTr("Default"),
            value: -1
        },
        {
            display: qsTr("Disabled"),
            value: 0
        },
        {
            display: qsTr("Enabled (Prefer Public)"),
            value: 1
        },
        {
            display: qsTr("Enabled (Prefer Temporary)"),
            value: 2
        }
    ]
    readonly property bool supportsAutomaticDns: addressMethod === "auto" || addressMethod === "dhcp"

    property string        addressMethod: "auto"
    property string        dnsSearchText: ""
    property string        dnsServersText: ""
    property string        gatewayAddress: ""
    property bool          ignoreAutomaticDns: false
    property bool          ipv6Mode: false
    property bool          neverDefaultRoute: false
    property int           privacyMode: -1

    signal                 configEdited

    function               loadConfig(config): void {
        if (!config)
            return;
        root.addressMethod      = String(config.method ?? "auto");
        root.gatewayAddress     = String(config.gateway ?? "");
        root.dnsServersText     = String(config.dnsText ?? "");
        root.dnsSearchText      = String(config.dnsSearchText ?? "");
        root.ignoreAutomaticDns = Boolean(config.ignoreAutoDns ?? false);
        root.neverDefaultRoute  = Boolean(config.neverDefault ?? false);
        if (root.ipv6Mode)
            root.privacyMode = config.ip6Privacy !== undefined ? Number(config.ip6Privacy) : -1;
        addressListEditor.loadAddresses(config.addresses ?? []);
    }

    function               toConfig() {
        const result = {
            method: root.addressMethod,
            addresses: addressListEditor.toAddresses(),
            gateway: root.gatewayAddress,
            dnsText: root.dnsServersText,
            dnsSearchText: root.dnsSearchText,
            ignoreAutoDns: root.ignoreAutomaticDns,
            neverDefault: root.neverDefaultRoute
        };
        if (root.ipv6Mode)
            result.ip6Privacy = root.privacyMode;
        return result;
    }

    title: root.ipv6Mode ? qsTr("IPv6") : qsTr("IPv4")

    SettingRow {
        description: qsTr("How %1 addresses are assigned for this connection.").arg(root.ipv6Mode ? "IPv6" : "IPv4")
        label: qsTr("Method:")

        DropdownField {
            currentValue: root.addressMethod
            model: root.methodModel
            textRole: "display"
            valueRole: "value"
            onActivated: index => {
                root.addressMethod = root.methodModel[index].value;
                root.configEdited();
            }
        }
    }

    IpAddressListEditor {
        id: addressListEditor

        ipv6Mode: root.ipv6Mode
        visible: root.addressMethod === "manual"
        onAddressesEdited: root.configEdited()
    }

    SettingRow {
        description: qsTr("Optional default gateway for static addressing.")
        label: qsTr("Gateway:")
        visible: root.addressMethod === "manual"

        MaterialTextField {
            Layout.preferredWidth: 280
            compact: true
            outlined: true
            placeholderText: root.ipv6Mode ? "2001:db8::1" : "192.168.1.1"
            text: root.gatewayAddress
            onTextEdited: {
                root.gatewayAddress = text;
                root.configEdited();
            }
        }
    }

    SettingRow {
        description: qsTr("Comma-separated DNS server IP addresses.")
        label: qsTr("DNS servers:")
        visible: !root.isDisabled

        MaterialTextField {
            Layout.preferredWidth: 280
            compact: true
            outlined: true
            placeholderText: root.ipv6Mode ? "2606:4700:4700::1111, 2001:4860:4860::8888" : "1.1.1.1, 8.8.8.8"
            text: root.dnsServersText
            onTextEdited: {
                root.dnsServersText = text;
                root.configEdited();
            }
        }
    }

    SettingRow {
        description: qsTr("Comma-separated DNS search domains.")
        label: qsTr("Search domains:")
        visible: !root.isDisabled

        MaterialTextField {
            Layout.preferredWidth: 280
            compact: true
            outlined: true
            placeholderText: "home.arpa, local"
            text: root.dnsSearchText
            onTextEdited: {
                root.dnsSearchText = text;
                root.configEdited();
            }
        }
    }

    SettingRow {
        description: qsTr("Use only manually specified DNS servers instead of DHCP-provided DNS.")
        label: qsTr("Ignore automatic DNS:")
        visible: root.supportsAutomaticDns

        StyledSwitch {
            Layout.preferredHeight: 32
            Layout.preferredWidth: 52
            checked: root.ignoreAutomaticDns
            onToggled: {
                root.ignoreAutomaticDns = checked;
                root.configEdited();
            }
        }
    }

    SettingRow {
        description: qsTr("Use this connection only for resources on its own network.")
        label: qsTr("Never use as default route:")
        visible: !root.isDisabled

        StyledSwitch {
            Layout.preferredHeight: 32
            Layout.preferredWidth: 52
            checked: root.neverDefaultRoute
            onToggled: {
                root.neverDefaultRoute = checked;
                root.configEdited();
            }
        }
    }

    SettingRow {
        description: qsTr("Controls RFC 4941 IPv6 temporary address generation.")
        label: qsTr("IPv6 privacy extensions:")
        visible: root.ipv6Mode && !root.isDisabled

        DropdownField {
            currentValue: root.privacyMode
            model: root.privacyModel
            textRole: "display"
            valueRole: "value"
            onActivated: index => {
                root.privacyMode = root.privacyModel[index].value;
                root.configEdited();
            }
        }
    }
}
