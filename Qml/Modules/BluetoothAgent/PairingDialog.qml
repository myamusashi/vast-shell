pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Vast.Bluetooth

import qs.Components.Base
import qs.Components.Dialog
import qs.Components.Input
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Bluetooth
import qs.Services.Theme

Scope {
    id: root

    property string currentDeviceName: ""
    property string currentDevicePath: ""
    property string currentMethod: ""
    property string currentPasskey: ""
    property string currentUuid: ""
    property bool   displayActive: false
    property int    displayEntered: 0
    property bool   displayIsPin: false
    property string displayPasskeyValue: ""
    property string validationError: ""

    function        clearState(): void {
        root.currentMethod   = "";
        root.currentPasskey  = "";
        root.currentUuid     = "";
        root.validationError = "";
    }

    function        nameForDisplay(): string {
        const liveDevice = BluetoothService.deviceByPath(root.currentDevicePath);
        if (liveDevice)
            return BluetoothService.displayName(liveDevice);
        if (root.currentDeviceName && root.currentDeviceName.length > 0)
            return root.currentDeviceName;
        if (root.currentDevicePath.length > 0) {
            const tail = root.currentDevicePath.split("/").pop();
            if (tail.startsWith("dev_"))
                return tail.substring(4).replace(/_/g, ":");
            return tail;
        }
        return qsTr("Unknown device");
    }

    function        serviceLabel(): string {
        if (!root.currentUuid)
            return "";
        const friendly = BluetoothInspector.profileNameForUuid(root.currentUuid);
        return friendly !== "" ? `${friendly} (${root.currentUuid})` : root.currentUuid;
    }

    DialogBox {
        id: dialog

        activeAsync: BluetoothAgentManager.busy || root.displayActive
        cardPaddingHeight: 24
        cardPaddingWidth: 36
        contentMinWidth: 340
        contentSpacing: Appearance.spacing.normal
        needKeyboardFocus: true
        body: Component {

            ColumnLayout {
                id: bodyRoot

                property alias pinInput: pinField

                function       cancel(): void {
                    if (root.currentMethod === "passkey")
                        BluetoothAgentManager.confirmPairing(root.currentDevicePath, false);
                    else if (root.currentMethod === "pin")
                        BluetoothAgentManager.providePinCode(root.currentDevicePath, "");
                    else if (root.currentMethod === "confirmation" || root.currentMethod === "pairingAuthorization")
                        BluetoothAgentManager.confirmPairing(root.currentDevicePath, false);
                    else if (root.currentMethod === "authorization")
                        BluetoothAgentManager.authorizeService(root.currentDevicePath, false);
                    else if (root.currentMethod !== "")
                        BluetoothAgentManager.confirmPairing(root.currentDevicePath, false);
                    pinField.text = "";
                    root.clearState();
                }

                function       submit(): void {
                    if (root.currentMethod === "passkey") {
                        const raw = pinField.text.trim();
                        if (!/^\d{1,6}$/.test(raw)) {
                            root.validationError = qsTr("Enter a valid numeric passkey (up to 6 digits).");
                            pinField.forceActiveFocus();
                            return;
                        }
                        const n = parseInt(raw, 10);
                        BluetoothAgentManager.providePasskey(root.currentDevicePath, n);
                        pinField.text = "";
                        root.clearState();
                        return;
                    }
                    if (root.currentMethod === "pin") {
                        const raw = pinField.text.trim();
                        if (raw.length === 0) {
                            root.validationError = qsTr("Enter a PIN code before confirming.");
                            pinField.forceActiveFocus();
                            return;
                        }
                        BluetoothAgentManager.providePinCode(root.currentDevicePath, raw);
                        pinField.text = "";
                        root.clearState();
                        return;
                    }
                    if (root.currentMethod === "confirmation" || root.currentMethod === "pairingAuthorization") {
                        BluetoothAgentManager.confirmPairing(root.currentDevicePath, true);
                        root.clearState();
                        return;
                    }
                    if (root.currentMethod === "authorization") {
                        BluetoothAgentManager.authorizeService(root.currentDevicePath, true);
                        root.clearState();
                    }
                }

                spacing: Appearance.spacing.normal

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.fillWidth: true
                    Layout.maximumWidth: 360
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.normal
                    horizontalAlignment: Text.AlignHCenter
                    text: {
                        if (root.displayActive) {
                            if (root.displayIsPin)
                                return qsTr("Enter PIN %1 on %2").arg(root.displayPasskeyValue).arg(root.nameForDisplay());
                            return qsTr("Enter passkey %1 on %2 (%3 of 6 digits entered)").arg(root.displayPasskeyValue).arg(root.nameForDisplay()).arg(root.displayEntered);
                        }
                        if (root.currentMethod === "confirmation")
                            return qsTr("Passkey %1 — does this match %2?").arg(root.currentPasskey).arg(root.nameForDisplay());
                        if (root.currentMethod === "pairingAuthorization")
                            return qsTr("Allow %1 to pair with this computer?").arg(root.nameForDisplay());
                        if (root.currentMethod === "authorization")
                            return qsTr("Allow %1 to use %2?").arg(root.nameForDisplay()).arg(root.serviceLabel());
                        if (root.currentMethod === "passkey")
                            return qsTr("Enter 6-digit passkey for %1").arg(root.nameForDisplay());
                        if (root.currentMethod === "pin")
                            return qsTr("Enter PIN for %1").arg(root.nameForDisplay());
                        return qsTr("Passkey: %1").arg(root.currentPasskey);
                    }
                    wrapMode: Text.Wrap
                }

                MaterialTextField {
                    id: pinField

                    Layout.fillWidth: true
                    placeholderText: root.currentMethod === "pin" ? qsTr("Enter PIN") : qsTr("Enter 6-digit passkey")
                    visible: root.currentMethod === "passkey" || root.currentMethod === "pin"
                    Component.onCompleted: {
                        if (visible)
                            forceActiveFocus();
                    }
                    onAccepted: bodyRoot.submit()
                    onTextEdited: {
                        if (root.validationError !== "")
                            root.validationError = "";
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3Error
                    font.pixelSize: Appearance.fonts.size.small
                    horizontalAlignment: Text.AlignHCenter
                    text: root.validationError
                    visible: root.validationError !== ""
                    wrapMode: Text.Wrap
                }

                Connections {

                    function onAccepted() {
                        if (root.currentMethod === "confirmation" || root.currentMethod === "pairingAuthorization" || root.currentMethod === "authorization" || root.currentMethod === "passkey" || root.currentMethod === "pin")
                            bodyRoot.submit();
                        else if (root.displayActive)
                            root.displayActive = false;
                    }

                    function onRejected() {
                        if (root.displayActive) {
                            root.displayActive = false;
                            return;
                        }
                        bodyRoot.cancel();
                    }

                    target: dialog
                }

                Connections {

                    function onActiveChanged() {
                        if (!dialog.active)
                            return;
                        if (root.currentMethod === "passkey" || root.currentMethod === "pin")
                            pinField.forceActiveFocus();
                    }

                    target: dialog
                }
            }
        }
        header: Component {

            RowLayout {
                implicitWidth: parent.width

                StyledRect {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredHeight: 48
                    Layout.preferredWidth: 48
                    color: Qt.alpha(ColorsService.m3Colors.m3Primary, 0.12)
                    radius: Appearance.rounding.full

                    Icon {
                        anchors.centerIn: parent
                        color: ColorsService.m3Colors.m3Primary
                        font.pixelSize: 28
                        themedIcon: IconMap.bluetoothConnected
                    }
                }

                ColumnLayout {
                    Layout.fillHeight: true
                    Layout.fillWidth: true

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.larger
                        font.weight: Font.Bold
                        horizontalAlignment: Text.AlignHCenter
                        text: qsTr("Bluetooth Pairing Request")
                    }

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.normal
                        horizontalAlignment: Text.AlignHCenter
                        text: {
                            if (root.displayActive)
                                return root.displayIsPin ? qsTr("Type this PIN on your Bluetooth device") : qsTr("Type this passkey on your Bluetooth device");
                            if (root.currentMethod === "confirmation")
                                return qsTr("Confirm the passkey matches your device");
                            if (root.currentMethod === "passkey" || root.currentMethod === "pin")
                                return qsTr("Enter a passkey / PIN to pair");
                            if (root.currentMethod === "pairingAuthorization")
                                return qsTr("Confirm incoming pairing request");
                            if (root.currentMethod === "authorization")
                                return qsTr("Allow this device to connect?");
                            return qsTr("Pairing requested");
                        }
                        wrapMode: Text.Wrap
                    }
                }
            }
        }
    }

    Connections {

        function onAuthorizationRequested(devicePath, deviceName, uuid) {
            root.currentDevicePath = devicePath;
            root.currentDeviceName = deviceName;
            root.currentMethod     = "authorization";
            root.currentUuid       = uuid;
            root.validationError   = "";
            root.displayActive     = false;
        }

        function onConfirmationRequested(devicePath, deviceName, passkey) {
            root.currentDevicePath = devicePath;
            root.currentDeviceName = deviceName;
            root.currentMethod     = "confirmation";
            root.currentPasskey    = String(passkey).padStart(6, "0");
            root.validationError   = "";
            root.displayActive     = false;
        }

        function onPairingAuthorizationRequested(devicePath, deviceName) {
            root.currentDevicePath = devicePath;
            root.currentDeviceName = deviceName;
            root.currentMethod     = "pairingAuthorization";
            root.currentPasskey    = "";
            root.currentUuid       = "";
            root.validationError   = "";
            root.displayActive     = false;
        }

        function onPairingCancelled(devicePath) {
            if (root.currentDevicePath === devicePath)
                root.clearState();
            root.displayActive = false;
            displayTimer.stop();
        }

        function onPasskeyDisplayed(devicePath, passkey, entered) {
            root.currentDevicePath   = devicePath;
            root.displayPasskeyValue = String(passkey).padStart(6, "0");
            root.displayEntered      = entered;
            root.displayIsPin        = false;
            root.displayActive       = true;
            displayTimer.restart();
        }

        function onPasskeyRequested(devicePath, deviceName) {
            root.currentDevicePath = devicePath;
            root.currentDeviceName = deviceName;
            root.currentMethod     = "passkey";
            root.currentPasskey    = "";
            root.currentUuid       = "";
            root.validationError   = "";
            root.displayActive     = false;
        }

        function onPinCodeDisplayed(devicePath, deviceName, pincode) {
            root.currentDevicePath   = devicePath;
            root.currentDeviceName   = deviceName;
            root.displayPasskeyValue = pincode;
            root.displayEntered      = 0;
            root.displayIsPin        = true;
            root.displayActive       = true;
            displayTimer.restart();
        }

        function onPinCodeRequested(devicePath, deviceName) {
            root.currentDevicePath = devicePath;
            root.currentDeviceName = deviceName;
            root.currentMethod     = "pin";
            root.currentPasskey    = "";
            root.currentUuid       = "";
            root.validationError   = "";
            root.displayActive     = false;
        }

        target: BluetoothAgentManager
    }

    Timer {
        id: displayTimer

        interval: 20000
        repeat: false
        onTriggered: root.displayActive = false
    }
}
