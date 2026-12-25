pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Components.Input
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

import "../../Components"

ColumnLayout {
    id: root

    property string addresses: ""
    property string dnsServers: ""
    property string interfaceName: ""
    property string listenPort: ""
    property string mtu: ""
    property var    peers: [
        {
            publicKey: "",
            presharedKey: "",
            endpoint: "",
            allowedIps: "0.0.0.0/0",
            persistentKeepalive: "25"
        }
    ]
    property string privateKey: ""

    function        addPeer(): void {
        const next = root.peers.slice();
        next.push({
            publicKey: "",
            presharedKey: "",
            endpoint: "",
            allowedIps: "0.0.0.0/0",
            persistentKeepalive: "25"
        });
        root.peers = next;
    }

    function        loadForm(data: var): void {
        root.interfaceName = data.interfaceName ?? "";
        root.privateKey    = data.privateKey ?? "";
        root.listenPort    = data.listenPort ?? "";
        root.mtu           = data.mtu ?? "";
        root.addresses     = data.addresses ?? "";
        root.dnsServers    = data.dns ?? "";
        const loadedPeers  = data.peers ?? [];
        root.peers         = loadedPeers.length > 0 ? loadedPeers : [
            {
                publicKey: "",
                presharedKey: "",
                endpoint: "",
                allowedIps: "0.0.0.0/0",
                persistentKeepalive: "25"
            }
        ];
    }

    function        removePeer(index: int): void {
        if (root.peers.length <= 1)
            return;
        const next = root.peers.slice();
        next.splice(index, 1);
        root.peers = next;
    }

    function        reset(): void {
        root.interfaceName = "";
        root.privateKey    = "";
        root.listenPort    = "";
        root.mtu           = "";
        root.addresses     = "";
        root.dnsServers    = "";
        root.peers         = [
            {
                publicKey: "",
                presharedKey: "",
                endpoint: "",
                allowedIps: "0.0.0.0/0",
                persistentKeepalive: "25"
            }
        ];
    }

    function        toForm(baseForm: var): var {
        return Object.assign({}, baseForm, {
            interfaceName: root.interfaceName,
            privateKey: root.privateKey,
            listenPort: root.listenPort,
            mtu: root.mtu,
            addresses: root.addresses,
            dns: root.dnsServers,
            peers: root.peers
        });
    }

    function        updatePeerField(index: int, field: string, value: string): void {
        if (index < 0 || index >= root.peers.length)
            return;
        const next    = root.peers.slice();
        const cloned  = Object.assign({}, next[index]);
        cloned[field] = value;
        next[index]   = cloned;
        root.peers    = next;
    }

    Layout.fillWidth: true
    spacing: Appearance.spacing.normal

    SettingsCard {
        title: qsTr("WireGuard Interface")

        SettingRow {
            description: qsTr("Linux network interface name (max 15 chars, e.g. wg0).")
            label: qsTr("Interface name")

            MaterialTextField {
                Layout.preferredWidth: 220
                compact: true
                outlined: true
                placeholderText: "wg0"
                text: root.interfaceName
                onTextEdited: root.interfaceName = text
            }
        }

        SettingRow {
            description: qsTr("Base64-encoded 32-byte WireGuard private key.")
            label: qsTr("Private key")

            StyledTextInput {
                Layout.preferredHeight: 32
                Layout.preferredWidth: 280
                autoFocus: false
                fontSize: Appearance.fonts.size.medium
                passwordMode: true
                placeholderText: qsTr("Base64 private key")
                text: root.privateKey
                toggleButtonVisible: true
                onTextChanged: root.privateKey = text
            }
        }

        SettingRow {
            description: qsTr("Comma-separated CIDR addresses (e.g. 10.0.0.2/32, fd00::2/128).")
            label: qsTr("Addresses")

            MaterialTextField {
                Layout.preferredWidth: 280
                compact: true
                outlined: true
                placeholderText: "10.0.0.2/32"
                text: root.addresses
                onTextEdited: root.addresses = text
            }
        }

        SettingRow {
            description: qsTr("Optional comma-separated DNS servers (e.g. 1.1.1.1, 1.0.0.1).")
            label: qsTr("DNS servers")

            MaterialTextField {
                Layout.preferredWidth: 280
                compact: true
                outlined: true
                placeholderText: "1.1.1.1"
                text: root.dnsServers
                onTextEdited: root.dnsServers = text
            }
        }

        SettingRow {
            description: qsTr("Optional UDP listen port (leave blank for automatic).")
            label: qsTr("Listen port")

            MaterialTextField {
                Layout.preferredWidth: 160
                compact: true
                outlined: true
                placeholderText: qsTr("Automatic")
                text: root.listenPort
                onTextEdited: root.listenPort = text
            }
        }

        SettingRow {
            description: qsTr("Optional interface MTU in bytes (e.g. 1280 or 1420).")
            label: qsTr("MTU")

            MaterialTextField {
                Layout.preferredWidth: 160
                compact: true
                outlined: true
                placeholderText: qsTr("Automatic")
                text: root.mtu
                onTextEdited: root.mtu = text
            }
        }
    }

    SettingsCard {
        title: qsTr("WireGuard Peers")

        Repeater {
            model: root.peers.length
            delegate: ColumnLayout {
                id: peerBlock

                required property int index

                readonly property var peerData: root.peers[index] ?? ({})

                Layout.fillWidth: true
                spacing: Appearance.spacing.small

                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.normal
                        font.weight: Font.DemiBold
                        text: qsTr("Peer %1").arg(peerBlock.index + 1)
                    }

                    FloatingButton {
                        size: "compact"
                        backgroundRadius: Appearance.rounding.small
                        color: "transparent"
                        icon.color: ColorsService.m3Colors.m3Error
                        icon.themedIcon: IconMap.deleteIcon
                        tooltipText: qsTr("Remove peer")
                        visible: root.peers.length > 1
                        onClicked: root.removePeer(peerBlock.index)
                    }
                }

                SettingRow {
                    label: qsTr("Public key")

                    MaterialTextField {
                        Layout.preferredWidth: 280
                        compact: true
                        outlined: true
                        placeholderText: qsTr("Peer Base64 public key")
                        text: peerBlock.peerData.publicKey ?? ""
                        onTextEdited: root.updatePeerField(peerBlock.index, "publicKey", text)
                    }
                }

                SettingRow {
                    label: qsTr("Preshared key (optional)")

                    StyledTextInput {
                        Layout.preferredHeight: 32
                        Layout.preferredWidth: 280
                        autoFocus: false
                        fontSize: Appearance.fonts.size.medium
                        passwordMode: true
                        placeholderText: qsTr("Optional preshared key")
                        text: peerBlock.peerData.presharedKey ?? ""
                        toggleButtonVisible: true
                        onTextChanged: root.updatePeerField(peerBlock.index, "presharedKey", text)
                    }
                }

                SettingRow {
                    label: qsTr("Endpoint")

                    MaterialTextField {
                        Layout.preferredWidth: 280
                        compact: true
                        outlined: true
                        placeholderText: "vpn.example.com:51820"
                        text: peerBlock.peerData.endpoint ?? ""
                        onTextEdited: root.updatePeerField(peerBlock.index, "endpoint", text)
                    }
                }

                SettingRow {
                    label: qsTr("Allowed IPs")

                    MaterialTextField {
                        Layout.preferredWidth: 280
                        compact: true
                        outlined: true
                        placeholderText: "0.0.0.0/0, ::/0"
                        text: peerBlock.peerData.allowedIps ?? ""
                        onTextEdited: root.updatePeerField(peerBlock.index, "allowedIps", text)
                    }
                }

                SettingRow {
                    label: qsTr("Persistent keepalive (sec)")

                    MaterialTextField {
                        Layout.preferredWidth: 140
                        compact: true
                        outlined: true
                        placeholderText: "25"
                        text: peerBlock.peerData.persistentKeepalive ?? ""
                        onTextEdited: root.updatePeerField(peerBlock.index, "persistentKeepalive", text)
                    }
                }
            }
        }

        ExtendedFloatingButton {
            Layout.alignment: Qt.AlignLeft
            compact: true
            color: ColorsService.m3Colors.m3SurfaceContainerHigh
            icon.color: ColorsService.m3Colors.m3OnSurface
            icon.themedIcon: IconMap.add
            outlined: true
            text: qsTr("Add Peer")
            textColor: ColorsService.m3Colors.m3OnSurface
            onClicked: root.addPeer()
        }
    }
}
