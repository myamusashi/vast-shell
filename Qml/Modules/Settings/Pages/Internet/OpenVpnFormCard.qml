pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Button
import qs.Components.Dialog.FileDialog
import qs.Components.Input
import qs.Components.Menu
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

import "../../Components"

SettingsCard {
    id: root

    readonly property var authModel: [
        {
            display: qsTr("Certificates (TLS)"),
            value: "tls"
        },
        {
            display: qsTr("Password"),
            value: "password"
        },
        {
            display: qsTr("Password with Certificates (TLS)"),
            value: "password-tls"
        },
        {
            display: qsTr("Static Key"),
            value: "static-key"
        }
    ]
    readonly property var transportModel: [
        {
            display: "UDP",
            value: "udp"
        },
        {
            display: "TCP",
            value: "tcp"
        }
    ]

    property string       authDigest: ""
    property string       authType: "tls"
    property string       caPath: ""
    property string       certPassword: ""
    property string       certPath: ""
    property string       certPickerTarget: ""
    property string       cipher: ""
    property string       keyPath: ""
    property string       password: ""
    property string       port: "1194"
    property string       remote: ""
    property string       taDir: ""
    property string       taPath: ""
    property string       tlsCryptPath: ""
    property string       transportProtocol: "udp"
    property string       username: ""

    function              loadForm(data: var): void {
        root.remote            = data.remote ?? "";
        root.port              = data.port ?? "1194";
        root.transportProtocol = data.protocolMode ?? "udp";
        root.authType          = data.connectionType ?? "tls";
        root.caPath            = data.ca ?? "";
        root.certPath          = data.cert ?? "";
        root.keyPath           = data.key ?? "";
        root.taPath            = data.ta ?? "";
        root.taDir             = data.taDir ?? "";
        root.tlsCryptPath      = data.tlsCrypt ?? "";
        root.cipher            = data.cipher ?? "";
        root.authDigest        = data.auth ?? "";
        root.username          = data.username ?? "";
        root.password          = data.password ?? "";
        root.certPassword      = data.certPassword ?? "";
    }

    function              openCertPicker(targetKey: string, pickerTitle: string): void {
        root.certPickerTarget = targetKey;
        certFileDialog.title  = pickerTitle;
        certFileDialog.openFileDialog();
    }

    function              reset(): void {
        root.remote            = "";
        root.port              = "1194";
        root.transportProtocol = "udp";
        root.authType          = "tls";
        root.caPath            = "";
        root.certPath          = "";
        root.keyPath           = "";
        root.taPath            = "";
        root.taDir             = "";
        root.tlsCryptPath      = "";
        root.cipher            = "";
        root.authDigest        = "";
        root.username          = "";
        root.password          = "";
        root.certPassword      = "";
    }

    function              toForm(baseForm: var): var {
        return Object.assign({}, baseForm, {
            remote: root.remote,
            port: root.port,
            protocol: root.transportProtocol,
            connectionType: root.authType,
            ca: root.caPath,
            cert: root.certPath,
            key: root.keyPath,
            ta: root.taPath,
            taDir: root.taDir,
            tlsCrypt: root.tlsCryptPath,
            cipher: root.cipher,
            auth: root.authDigest,
            username: root.username,
            password: root.password,
            certPassword: root.certPassword
        });
    }

    title: qsTr("OpenVPN Settings")

    FileDialog {
        id: certFileDialog

        nameFilters: ["Certificates & Keys (*.crt *.pem *.key *.p12)", "All Files (*)"]
        title: qsTr("Select Certificate or Key")
        onFileSelected: path => {
            if (path === "")
                return;
            if (root.certPickerTarget === "ca")
                root.caPath = path;
            else if (root.certPickerTarget === "cert")
                root.certPath = path;
            else if (root.certPickerTarget === "key")
                root.keyPath = path;
            else if (root.certPickerTarget === "ta")
                root.taPath = path;
            else if (root.certPickerTarget === "tlsCrypt")
                root.tlsCryptPath = path;
        }
    }

    SettingRow {
        label: qsTr("Gateway / Remote host")

        MaterialTextField {
            Layout.preferredWidth: 280
            compact: true
            outlined: true
            placeholderText: "vpn.example.com"
            text: root.remote
            onTextEdited: root.remote = text
        }
    }

    SettingRow {
        label: qsTr("Port")

        MaterialTextField {
            Layout.preferredWidth: 140
            compact: true
            outlined: true
            placeholderText: "1194"
            text: root.port
            onTextEdited: root.port = text
        }
    }

    SettingRow {
        label: qsTr("Transport protocol")

        DropdownField {
            compact: true
            currentValue: root.transportProtocol
            model: root.transportModel
            textRole: "display"
            valueRole: "value"
            onActivated: index => {
                root.transportProtocol = root.transportModel[index].value;
            }
        }
    }

    SettingRow {
        label: qsTr("Authentication")

        DropdownField {
            compact: true
            currentValue: root.authType
            model: root.authModel
            textRole: "display"
            valueRole: "value"
            onActivated: index => {
                root.authType = root.authModel[index].value;
            }
        }
    }

    SettingRow {
        label: qsTr("Username")
        visible: root.authType === "password" || root.authType === "password-tls"

        MaterialTextField {
            Layout.preferredWidth: 260
            compact: true
            outlined: true
            text: root.username
            onTextEdited: root.username = text
        }
    }

    SettingRow {
        label: qsTr("Password")
        visible: root.authType === "password" || root.authType === "password-tls"

        StyledTextInput {
            Layout.preferredHeight: 32
            Layout.preferredWidth: 260
            autoFocus: false
            fontSize: Appearance.fonts.size.medium
            passwordMode: true
            placeholderText: qsTr("Optional (prompt on connect if blank)")
            text: root.password
            toggleButtonVisible: true
            onTextChanged: root.password = text
        }
    }

    FilePickerRow {
        label: qsTr("CA Certificate")
        pathText: root.caPath
        onBrowseRequested: root.openCertPicker("ca", qsTr("Select CA Certificate"))
        onTextChangedValue: value => root.caPath = value
    }

    FilePickerRow {
        label: qsTr("Client Certificate")
        pathText: root.certPath
        visible: root.authType === "tls" || root.authType === "password-tls"
        onBrowseRequested: root.openCertPicker("cert", qsTr("Select Client Certificate"))
        onTextChangedValue: value => root.certPath = value
    }

    FilePickerRow {
        label: qsTr("Private Key")
        pathText: root.keyPath
        visible: root.authType === "tls" || root.authType === "password-tls"
        onBrowseRequested: root.openCertPicker("key", qsTr("Select Private Key"))
        onTextChangedValue: value => root.keyPath = value
    }

    FilePickerRow {
        label: qsTr("TLS-Auth Key (optional)")
        pathText: root.taPath
        onBrowseRequested: root.openCertPicker("ta", qsTr("Select TLS-Auth Key"))
        onTextChangedValue: value => root.taPath = value
    }

    FilePickerRow {
        label: qsTr("TLS-Crypt Key (optional)")
        pathText: root.tlsCryptPath
        onBrowseRequested: root.openCertPicker("tlsCrypt", qsTr("Select TLS-Crypt Key"))
        onTextChangedValue: value => root.tlsCryptPath = value
    }

    component FilePickerRow: SettingRow {
        id: pickerRow

        required property string pathText

        signal                   browseRequested
        signal                   textChangedValue(string value)

        RowLayout {
            spacing: Appearance.spacing.small * 0.5

            MaterialTextField {
                Layout.preferredWidth: 220
                compact: true
                outlined: true
                placeholderText: "/path/to/file"
                text: pickerRow.pathText
                onTextEdited: pickerRow.textChangedValue(text)
            }

            FloatingButton {
                size: "compact"
                backgroundRadius: Appearance.rounding.small
                color: ColorsService.m3Colors.m3SurfaceContainerHigh
                icon.color: ColorsService.m3Colors.m3OnSurface
                icon.themedIcon: IconMap.folderOpen
                tooltipText: qsTr("Browse file")
                onClicked: pickerRow.browseRequested()
            }
        }
    }
}
