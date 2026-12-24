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
    visible: BluetoothService.adapterEnabled && !BluetoothService.adapterBlocked

    StyledText {
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.small
        font.weight: Font.DemiBold
        text: qsTr("Paired devices")
    }

    Repeater {
        id: pairedRepeater

        model: ScriptModel {
            objectProp: "address"
            values: BluetoothService.pairedDevices
        }
        delegate: BluetoothDeviceRow {
            required property var modelData

            compact: true
            device: modelData
            showForgetAction: true
            onForgetAction: root.forgetRequested(modelData)
            onPrimaryAction: BluetoothService.toggleDeviceConnection(modelData)
        }
    }

    StyledText {
        Layout.alignment: Qt.AlignHCenter
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.small
        horizontalAlignment: Text.AlignHCenter
        text: qsTr("No paired devices yet")
        visible: pairedRepeater.count === 0
        wrapMode: Text.WordWrap
    }
}
