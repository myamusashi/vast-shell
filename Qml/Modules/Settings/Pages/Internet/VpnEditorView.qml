pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Components.Input
import qs.Components.Menu
import qs.Core.Configs
import qs.Core.Utils
import qs.Services
import qs.Services.Theme

import "../../Components"

Item {
    id: root

    readonly property bool isEditingExisting: root.editingProfileId !== ""
    readonly property var  protocolOptions: [
        {
            display: qsTr("WireGuard (Native)"),
            value: "wireguard"
        },
        {
            display: VpnService.hasNmPlugin("openvpn") ? qsTr("OpenVPN") : qsTr("OpenVPN (plugin not detected)"),
            value: "openvpn"
        },
        {
            display: VpnService.hasNmPlugin("openconnect") ? qsTr("OpenConnect") : qsTr("OpenConnect (plugin not detected)"),
            value: "openconnect"
        },
        {
            display: VpnService.hasNmPlugin("strongswan") ? qsTr("strongSwan (IKEv2/IPsec)") : qsTr("strongSwan (plugin not detected)"),
            value: "strongswan"
        },
        {
            display: VpnService.hasNmPlugin("l2tp") ? qsTr("L2TP") : qsTr("L2TP (plugin not detected)"),
            value: "l2tp"
        },
        {
            display: VpnService.hasNmPlugin("vpnc") ? qsTr("VPNC (Cisco)") : qsTr("VPNC (plugin not detected)"),
            value: "vpnc"
        }
    ]

    property bool          autoconnectEnabled: false
    property string        connectionName: ""
    property string        connectionUuid: ""
    property string        editingProfileId: ""
    property string        errorText: ""
    property string        selectedProtocol: "wireguard"

    signal                 backRequested

    function               loadFromFormData(profileId: string, protocolKey: string, data: var): void {
        root.editingProfileId   = profileId;
        root.selectedProtocol   = protocolKey || "wireguard";
        root.errorText          = "";
        root.connectionName     = data.name ?? "";
        root.connectionUuid     = data.uuid ?? "";
        root.autoconnectEnabled = data.autoconnect ?? false;

        if (root.selectedProtocol === "wireguard")
            wireGuardForm.loadForm(data);
        else if (root.selectedProtocol === "openvpn")
            openVpnForm.loadForm(data);
        else
            genericForm.loadForm(data);
    }

    function               resetForCreate(): void {
        root.editingProfileId   = "";
        root.selectedProtocol   = "wireguard";
        root.errorText          = "";
        root.connectionName     = "";
        root.connectionUuid     = "";
        root.autoconnectEnabled = false;
        wireGuardForm.reset();
        openVpnForm.reset();
        genericForm.reset();
    }

    function               saveProfile(): void {
        root.errorText = "";
        const baseForm = {
            name: root.connectionName,
            uuid: root.connectionUuid,
            autoconnect: root.autoconnectEnabled
        };

        let form       = baseForm;
        if (root.selectedProtocol === "wireguard")
            form = wireGuardForm.toForm(baseForm);
        else if (root.selectedProtocol === "openvpn")
            form = openVpnForm.toForm(baseForm);
        else
            form = genericForm.toForm(baseForm, root.selectedProtocol);

        if (root.isEditingExisting)
            VpnService.updateProfile(root.editingProfileId, root.selectedProtocol, form);
        else if (root.selectedProtocol === "wireguard")
            VpnService.createWireGuardProfile(form);
        else if (root.selectedProtocol === "openvpn")
            VpnService.createOpenVpnProfile(form);
        else
            VpnService.createGenericVpnProfile(form);
    }

    Layout.fillHeight: true
    Layout.fillWidth: true

    Connections {

        function onLastErrorChanged(): void {
            if (VpnService.lastError !== "")
                root.errorText = VpnService.lastError;
        }

        target: VpnService
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Appearance.spacing.normal

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.normal

            FloatingButton {
                size: "compact"
                backgroundRadius: Appearance.rounding.normal
                color: ColorsService.m3Colors.m3SurfaceContainerHigh
                icon.color: ColorsService.m3Colors.m3OnSurface
                icon.themedIcon: IconMap.arrowBack
                tooltipText: qsTr("Back to Network & Internet")
                onClicked: root.backRequested()
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurface
                    elide: Text.ElideRight
                    font.bold: true
                    font.pixelSize: Math.round(22 * Appearance.fonts.size.scale)
                    text: root.isEditingExisting ? (root.connectionName || qsTr("Edit VPN Profile")) : qsTr("New VPN Profile")
                }

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.small
                    text: root.isEditingExisting ? qsTr("Saved in NetworkManager") : qsTr("Create a new NetworkManager VPN connection")
                }
            }
        }

        Flickable {
            id: editorFlickable

            Layout.fillHeight: true
            Layout.fillWidth: true
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            contentHeight: editorColumn.implicitHeight
            contentWidth: width
            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
            }

            ColumnLayout {
                id: editorColumn

                spacing: Appearance.spacing.normal
                width: editorFlickable.width

                SettingsCard {
                    title: qsTr("General")

                    SettingRow {
                        description: qsTr("VPN protocol handled by NetworkManager.")
                        label: qsTr("VPN type")
                        visible: !root.isEditingExisting

                        DropdownField {
                            compact: true
                            currentValue: root.selectedProtocol
                            model: root.protocolOptions
                            textRole: "display"
                            valueRole: "value"
                            onActivated: index => {
                                const entry = root.protocolOptions[index];
                                if (entry)
                                    root.selectedProtocol = entry.value;
                            }
                        }
                    }

                    SettingRow {
                        description: qsTr("Display name of this VPN profile.")
                        label: qsTr("Profile name")

                        MaterialTextField {
                            Layout.preferredWidth: 280
                            compact: true
                            outlined: true
                            placeholderText: qsTr("Work VPN")
                            text: root.connectionName
                            onTextEdited: root.connectionName = text
                        }
                    }

                    SettingRow {
                        description: qsTr("Automatically connect this VPN profile when available.")
                        label: qsTr("Connect automatically")

                        SettingsSwitch {
                            checked: root.autoconnectEnabled
                            onToggled: root.autoconnectEnabled = checked
                        }
                    }
                }

                WireGuardFormCard {
                    id: wireGuardForm

                    visible: root.selectedProtocol === "wireguard"
                }

                OpenVpnFormCard {
                    id: openVpnForm

                    visible: root.selectedProtocol === "openvpn"
                }

                GenericVpnFormCard {
                    id: genericForm

                    visible: root.selectedProtocol !== "wireguard" && root.selectedProtocol !== "openvpn"
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3Error
            font.pixelSize: Appearance.fonts.size.small
            text: root.errorText
            visible: root.errorText !== ""
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            Item {
                Layout.fillWidth: true
            }

            ExtendedFloatingButton {
                compact: true
                color: ColorsService.m3Colors.m3SurfaceContainerHigh
                icon.color: ColorsService.m3Colors.m3OnSurface
                icon.themedIcon: IconMap.close
                outlined: true
                text: qsTr("Cancel")
                textColor: ColorsService.m3Colors.m3OnSurface
                onClicked: root.backRequested()
            }

            ExtendedFloatingButton {
                compact: true
                color: ColorsService.m3Colors.m3Primary
                icon.color: ColorsService.m3Colors.m3OnPrimary
                icon.themedIcon: IconMap.check
                text: root.isEditingExisting ? qsTr("Save") : qsTr("Create")
                textColor: ColorsService.m3Colors.m3OnPrimary
                onClicked: root.saveProfile()
            }
        }
    }
}
