pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Bluetooth
import qs.Services.Theme
import qs.Widgets.Shared

ColumnLayout {
    id: root

    signal forgetRequested(var targetDevice)

    clip: true
    spacing: Math.round(Appearance.spacing.small * 0.5)
    visible: BluetoothService.hasBlocked

    StyledText {
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.small
        font.weight: Font.DemiBold
        text: qsTr("Blocked devices")
    }

    Repeater {
        model: ScriptModel {
            objectProp: "address"
            values: BluetoothService.blockedDevices
        }
        delegate: BluetoothDeviceRow {
            required property var modelData

            compact: true
            device: modelData
            showForgetAction: true
            onBlockToggled: BluetoothService.setBlocked(modelData, false)
            onForgetAction: root.forgetRequested(modelData)
        }
    }
}
