pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Dialog
import qs.Core.Configs
import qs.Modules.Drawers.QuickSettings.Pages.Bluetooth
import qs.Services.Bluetooth
import qs.Services.Theme

ColumnLayout {
    id: root

    readonly property alias forgetDialog: bluetoothForgetDialog

    property int            maxListHeight: 320
    property var            pendingForgetDevice: null

    function                dismissDialogs(): void {
        root.pendingForgetDevice = null;
    }

    function                syncUiSurface(): void {
        if (root.visible)
            BluetoothService.registerUiSurface("quickSettings");
        else
            BluetoothService.unregisterUiSurface("quickSettings");
    }

    spacing: Appearance.spacing.small
    Component.onCompleted: root.syncUiSurface()
    Component.onDestruction: BluetoothService.unregisterUiSurface("quickSettings")
    onVisibleChanged: root.syncUiSurface()

    BluetoothHeader {}

    AdapterControls {
        Layout.fillWidth: true
        isVisible: root.visible
    }

    StyledText {
        Layout.alignment: Qt.AlignHCenter
        Layout.fillWidth: true
        Layout.topMargin: Appearance.spacing.small
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.normal
        horizontalAlignment: Text.AlignHCenter
        text: qsTr("Turn on Bluetooth to manage paired devices and scan nearby.")
        visible: BluetoothService.adapterAvailable && !BluetoothService.adapterBlocked && !BluetoothService.adapterEnabled && !BluetoothService.adapterTransitioning
        wrapMode: Text.WordWrap
    }

    Flickable {
        id: devicesFlickable

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(devicesColumn.implicitHeight, root.maxListHeight)
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        contentHeight: devicesColumn.implicitHeight
        contentWidth: width
        implicitHeight: devicesColumn.implicitHeight
        interactive: contentHeight > height
        visible: (BluetoothService.adapterEnabled && !BluetoothService.adapterBlocked) || BluetoothService.hasBlocked
        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
        }

        ColumnLayout {
            id: devicesColumn

            spacing: Appearance.spacing.normal
            width: devicesFlickable.width

            PairedDevices {
                Layout.fillWidth: true
                onForgetRequested: target => root.pendingForgetDevice = target
            }

            AvailableDevices {
                Layout.fillWidth: true
            }

            BlockedDevices {
                Layout.fillWidth: true
                onForgetRequested: target => root.pendingForgetDevice = target
            }
        }
    }

    ConfirmDialog {
        id: bluetoothForgetDialog

        active: root.pendingForgetDevice !== null
        bodyText: root.pendingForgetDevice ? qsTr("Forget \"%1\"? You will need to pair it again before reconnecting.").arg(BluetoothService.displayName(root.pendingForgetDevice)) : ""
        cancelText: qsTr("Cancel")
        confirmText: qsTr("Forget")
        title: qsTr("Forget Bluetooth Device?")
        onAccepted: {
            const target             = root.pendingForgetDevice;
            root.pendingForgetDevice = null;
            if (target)
                BluetoothService.forgetDevice(target);
        }
        onRejected: root.pendingForgetDevice = null
    }
}
