pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Components.Dialog
import qs.Components.Input
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Bluetooth
import qs.Services.Theme

DialogBox {
    id: root

    property var device: null

    function     show(targetDevice): void {
        root.device = targetDevice;
    }

    acceptedText: qsTr("Save")
    active: root.device !== null
    needKeyboardFocus: true
    rejectedText: qsTr("Cancel")
    body: ColumnLayout {
        id: renameBody

        function submit(): void {
            if (!root.device)
                return;
            BluetoothService.renameDevice(root.device, aliasField.text);
            root.device = null;
        }

        implicitWidth: parent.width
        spacing: Appearance.spacing.normal
        Component.onCompleted: {
            aliasField.text = root.device ? (root.device.name || root.device.deviceName || "") : "";
            // Focus the text field on open so keyboard entry starts immediately.
            Qt.callLater(() => {
                aliasField.forceActiveFocus();
                aliasField.selectAll();
            });
        }

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.medium
            text: root.device?.deviceName ? qsTr("Hardware name: %1 (%2)").arg(root.device.deviceName).arg(root.device.address || "") : qsTr("Address: %1").arg(root.device?.address || "—")
            wrapMode: Text.Wrap
        }

        MaterialTextField {
            id: aliasField

            Layout.fillWidth: true
            compact: true
            outlined: true
            placeholderText: qsTr("Leave blank to use default device name")
            onAccepted: renameBody.submit()
        }

        ExtendedFloatingButton {
            Layout.alignment: Qt.AlignRight
            color: ColorsService.m3Colors.m3SurfaceContainerHigh
            icon.color: ColorsService.m3Colors.m3OnSurface
            icon.themedIcon: IconMap.restartAlt
            outlined: true
            text: qsTr("Reset to default")
            textColor: ColorsService.m3Colors.m3OnSurface
            visible: BluetoothDeviceFormatter.hasCustomAlias(root.device)
            onClicked: {
                if (!root.device)
                    return;
                BluetoothService.renameDevice(root.device, "");
                root.device = null;
            }
        }

        Connections {

            function onAccepted() {
                renameBody.submit();
            }

            function onRejected() {
                root.device = null;
            }

            target: root
        }
    }
    header: StyledText {
        color: ColorsService.m3Colors.m3OnSurface
        elide: Text.ElideMiddle
        font.bold: true
        font.pixelSize: Appearance.fonts.size.extraLarge
        text: qsTr("Rename Bluetooth Device")
    }
}
