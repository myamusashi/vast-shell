pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Input
import qs.Core.Configs

import "../../Components"

SettingsCard {
    id: root

    property string gateway: ""
    property string password: ""
    property string serviceType: ""
    property string username: ""

    function        loadForm(data: var): void {
        root.serviceType = data.serviceType ?? "";
        root.gateway     = data.gateway ?? "";
        root.username    = data.username ?? "";
        root.password    = data.password ?? "";
    }

    function        reset(): void {
        root.serviceType = "";
        root.gateway     = "";
        root.username    = "";
        root.password    = "";
    }

    function        toForm(baseForm: var, protocolKey: string): var {
        return Object.assign({}, baseForm, {
            protocolKey: protocolKey,
            serviceType: root.serviceType,
            gateway: root.gateway,
            username: root.username,
            password: root.password
        });
    }

    title: qsTr("NetworkManager VPN Settings")

    SettingRow {
        description: qsTr("VPN server hostname or IP address.")
        label: qsTr("Gateway")

        MaterialTextField {
            Layout.preferredWidth: 280
            compact: true
            outlined: true
            placeholderText: "vpn.example.com"
            text: root.gateway
            onTextEdited: root.gateway = text
        }
    }

    SettingRow {
        label: qsTr("Username (optional)")

        MaterialTextField {
            Layout.preferredWidth: 260
            compact: true
            outlined: true
            text: root.username
            onTextEdited: root.username = text
        }
    }

    SettingRow {
        label: qsTr("Password (optional)")

        StyledTextInput {
            Layout.preferredHeight: 32
            Layout.preferredWidth: 260
            autoFocus: false
            fontSize: Appearance.fonts.size.medium
            passwordMode: true
            text: root.password
            toggleButtonVisible: true
            onTextChanged: root.password = text
        }
    }
}
