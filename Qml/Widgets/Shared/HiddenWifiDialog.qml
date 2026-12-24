pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Vast.Network

import qs.Components.Base
import qs.Components.Dialog
import qs.Components.Feedback
import qs.Components.Input
import qs.Components.Menu
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme
import qs.Services.Wifi

DialogBox {
    id: root

    property bool open: false

    function      show(): void {
        WifiService.clearHiddenConnectError();
        root.open = true;
    }

    acceptedText: qsTr("Connect")
    active: root.open
    needKeyboardFocus: true
    rejectedText: qsTr("Cancel")
    body: ColumnLayout {
        id: hiddenBody

        readonly property var securityModel: [
            {
                display: qsTr("WPA / WPA2 Personal"),
                value: "wpa-psk"
            },
            {
                display: qsTr("WPA3 Personal (SAE)"),
                value: "sae"
            },
            {
                display: qsTr("None (Open)"),
                value: "none"
            }
        ]

        property string       localError: ""
        property string       securityMode: "wpa-psk"

        function              submit(): void {
            if (WifiService.connectingHidden)
                return;

            const ssid = ssidField.text.trim();
            if (ssid.length === 0) {
                hiddenBody.localError = qsTr("Enter the hidden network name (SSID).");
                ssidField.forceActiveFocus();
                return;
            }
            if (hiddenBody.securityMode !== "none" && !WifiUtils.isValidPsk(passwordField.text)) {
                hiddenBody.localError = qsTr("Password must be 8–63 characters (or a 64-character hex key).");
                passwordField.forceActiveFocus();
                return;
            }

            hiddenBody.localError = "";
            WifiService.connectHiddenNetwork(ssid, hiddenBody.securityMode, hiddenBody.securityMode === "none" ? "" : passwordField.text);
        }

        implicitWidth: parent.width
        spacing: Appearance.spacing.normal
        Component.onCompleted: {
            // Focus the SSID field on open so keyboard entry starts immediately.
            Qt.callLater(() => ssidField.forceActiveFocus());
        }

        Progress {
            Layout.fillWidth: true
            condition: WifiService.connectingHidden
        }

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.medium
            text: WifiService.activeDevice ? qsTr("Connect to an access point on %1 that does not broadcast its SSID.").arg(WifiService.activeDevice.name) : qsTr("Connect to an access point that does not broadcast its SSID.")
            wrapMode: Text.Wrap
        }

        MaterialTextField {
            id: ssidField

            Layout.fillWidth: true
            compact: true
            enabled: !WifiService.connectingHidden
            outlined: true
            placeholderText: qsTr("Network name (SSID)")
            onTextEdited: {
                if (hiddenBody.localError !== "")
                    hiddenBody.localError = "";
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.normal
                text: qsTr("Security")
            }

            DropdownField {
                currentValue: hiddenBody.securityMode
                enabled: !WifiService.connectingHidden
                model: hiddenBody.securityModel
                textRole: "display"
                valueRole: "value"
                onActivated: index => {
                    hiddenBody.securityMode = hiddenBody.securityModel[index].value;
                    hiddenBody.localError   = "";
                }
            }
        }

        StyledTextInput {
            id: passwordField

            Layout.fillWidth: true
            Layout.preferredHeight: 56
            autoFocus: false
            enabled: !WifiService.connectingHidden
            passwordMode: true
            placeholderText: qsTr("Wi-Fi password")
            toggleButtonVisible: true
            visible: hiddenBody.securityMode !== "none"
            onAccepted: hiddenBody.submit()
            onTextChanged: {
                if (hiddenBody.localError !== "" && text.length > 0)
                    hiddenBody.localError = "";
            }
        }

        StyledText {
            Layout.fillWidth: true
            color: (hiddenBody.localError !== "" || WifiService.hiddenConnectError !== "") ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.small
            text: hiddenBody.localError !== "" ? hiddenBody.localError : WifiService.hiddenConnectError !== "" ? WifiService.hiddenConnectError : WifiService.connectingHidden ? qsTr("Creating profile and connecting…") : qsTr("The hidden profile will be saved in NetworkManager.")
            wrapMode: Text.Wrap
        }

        Connections {

            function onAccepted() {
                hiddenBody.submit();
            }

            function onRejected() {
                WifiService.clearHiddenConnectError();
                root.open = false;
            }

            target: root
        }

        Connections {

            function onHiddenNetworkConnected() {
                root.open = false;
            }

            function onHiddenNetworkFailed(ssid, errorMessage) {
                hiddenBody.localError = WifiUtils.hiddenErrorMessage(errorMessage);
            }

            target: NetworkDeviceInspector
        }
    }
    header: StyledText {
        color: ColorsService.m3Colors.m3OnSurface
        elide: Text.ElideMiddle
        font.bold: true
        font.pixelSize: Appearance.fonts.size.extraLarge
        text: qsTr("Join Hidden Network")
    }
}
