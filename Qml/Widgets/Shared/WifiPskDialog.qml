pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Networking

import qs.Components.Base
import qs.Components.Dialog
import qs.Components.Feedback
import qs.Components.Input
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

DialogBox {
    id: root

    property WifiNetwork network: null

    function             show(target) {
        network = target;
    }

    acceptedText: qsTr("Connect")
    active: network !== null
    needKeyboardFocus: true
    rejectedText: qsTr("Cancel")
    body: ColumnLayout {
        id: passwordBody

        readonly property bool   isBusy: passwordBody.submitting || (root.network !== null && root.network.state === ConnectionState.Connecting)
        readonly property string securityLabel: root.network ? WifiUtils.securityLabel(root.network.security) : ""

        property string          errorText: ""
        property bool            submitting: false

        function                 markFailed(message: string, clearInput: bool): void {
            passwordBody.submitting = false;
            passwordBody.errorText  = message;
            if (clearInput)
                passwordField.text = "";
            passwordField.forceActiveFocus();
        }

        function                 submit(): void {
            if (!root.network || passwordBody.isBusy)
                return;

            const psk = passwordField.text;
            if (psk.length === 0) {
                passwordBody.markFailed(qsTr("Enter the Wi-Fi password to continue."), false);
                return;
            }
            if (!WifiUtils.isValidPsk(psk)) {
                passwordBody.markFailed(qsTr("Password must be 8–63 characters (or a 64-character hex key)."), false);
                return;
            }

            passwordBody.errorText  = "";
            passwordBody.submitting = true;
            root.network.connectWithPsk(psk);
        }

        implicitWidth: parent.width
        spacing: Appearance.spacing.normal
        Component.onCompleted: {
            // Override DialogBox default button focus so the user can type immediately.
            Qt.callLater(() => passwordField.forceActiveFocus());
        }

        Progress {
            Layout.fillWidth: true
            condition: passwordBody.isBusy
        }

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.medium
            text: {
                if (!root.network)
                    return qsTr("Enter the Wi-Fi password");
                const name = WifiUtils.displayName(root.network);
                if (passwordBody.securityLabel !== "")
                    return qsTr("Enter the %1 password for \"%2\"").arg(passwordBody.securityLabel).arg(name);
                return qsTr("Enter the password for \"%1\"").arg(name);
            }
            wrapMode: Text.Wrap
        }

        StyledTextInput {
            id: passwordField

            Layout.fillWidth: true
            Layout.preferredHeight: 56
            enabled: !passwordBody.isBusy
            passwordMode: true
            placeholderText: passwordBody.errorText !== "" ? qsTr("Enter Wi-Fi password") : qsTr("Wi-Fi password")
            toggleButtonVisible: true
            onAccepted: passwordBody.submit()
            onTextChanged: {
                if (passwordBody.errorText !== "" && text.length > 0)
                    passwordBody.errorText = "";
            }
        }

        StyledText {
            Layout.fillWidth: true
            color: passwordBody.errorText !== "" ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.small
            text: passwordBody.errorText !== "" ? passwordBody.errorText : passwordBody.isBusy ? qsTr("Connecting to \"%1\"…").arg(WifiUtils.displayName(root.network)) : qsTr("8–63 characters, or a 64-character hex key.")
            wrapMode: Text.Wrap
        }

        Connections {

            function onAccepted() {
                passwordBody.submit();
            }

            function onNetworkChanged() {
                passwordBody.submitting = false;
                passwordBody.errorText  = "";
                passwordField.text      = "";
                if (root.network !== null)
                    Qt.callLater(() => passwordField.forceActiveFocus());
            }

            function onRejected() {
                if (passwordBody.isBusy && root.network && root.network.state === ConnectionState.Connecting)
                    root.network.disconnect();
                passwordBody.submitting = false;
                passwordBody.errorText  = "";
                root.network            = null;
            }

            target: root
        }

        Connections {

            function onConnectedChanged() {
                if (root.network?.connected) {
                    passwordBody.submitting = false;
                    root.network            = null;
                }
            }

            function onConnectionFailed(reason) {
                const ssid = WifiUtils.displayName(root.network);
                if (reason === ConnectionFailReason.NoSecrets)
                    passwordBody.markFailed(qsTr("Incorrect password for \"%1\". Check it and try again.").arg(ssid), true);
                else
                    passwordBody.markFailed(WifiUtils.failReasonMessage(reason, ssid), false);
            }

            enabled: root.network !== null
            target: root.network
        }
    }
    header: StyledText {
        color: ColorsService.m3Colors.m3OnSurface
        elide: Text.ElideMiddle
        font.bold: true
        font.pixelSize: Appearance.fonts.size.extraLarge
        text: qsTr("Connect to Wi-Fi")
    }
}
