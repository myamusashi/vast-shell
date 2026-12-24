pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Bluetooth
import qs.Services.Theme
import qs.Widgets.Shared

ColumnLayout {
    id: root

    clip: true
    spacing: Math.round(Appearance.spacing.small * 0.5)
    visible: BluetoothService.adapterEnabled && !BluetoothService.adapterBlocked

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.small
            font.weight: Font.DemiBold
            text: BluetoothService.isDiscovering && BluetoothService.discoverySecondsLeft > 0 ? qsTr("Available devices · %1s").arg(BluetoothService.discoverySecondsLeft) : qsTr("Available devices")
        }

        FloatingButton {
            backgroundRadius: Appearance.rounding.small
            color: "transparent"
            icon.color: BluetoothService.hideUnnamedDevices ? ColorsService.m3Colors.m3OnSurfaceVariant : ColorsService.m3Colors.m3Primary
            icon.size: 16
            icon.themedIcon: BluetoothService.hideUnnamedDevices ? IconMap.visibilityOff : IconMap.visibility
            implicitHeight: 26
            implicitWidth: 26
            tooltipText: BluetoothService.hideUnnamedDevices ? qsTr("Show %1 unnamed devices").arg(BluetoothService.hiddenUnnamedCount) : qsTr("Hide unnamed devices")
            visible: BluetoothService.hiddenUnnamedCount > 0 || !BluetoothService.hideUnnamedDevices
            onClicked: BluetoothService.hideUnnamedDevices = !BluetoothService.hideUnnamedDevices
        }

        FloatingButton {
            backgroundRadius: Appearance.rounding.small
            buttonEnabled: BluetoothService.canScan
            color: "transparent"
            disabledTooltipText: !BluetoothService.adapterAvailable ? qsTr("No Bluetooth adapter available") : qsTr("Bluetooth adapter is blocked")
            icon.color: BluetoothService.isDiscovering ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurfaceVariant
            icon.size: 16
            icon.themedIcon: BluetoothService.isDiscovering ? IconMap.stop : IconMap.bluetoothSearching
            implicitHeight: 26
            implicitWidth: 26
            tooltipText: BluetoothService.isDiscovering ? qsTr("Stop scanning") : qsTr("Scan for devices")
            onClicked: BluetoothService.toggleDiscovery()
        }
    }

    Repeater {
        id: availableRepeater

        model: ScriptModel {
            objectProp: "address"
            values: BluetoothService.availableDevices
        }
        delegate: BluetoothDeviceRow {
            required property var modelData

            compact: true
            device: modelData
            showPairActions: true
            onPrimaryAction: BluetoothService.pairDevice(modelData, true)
            onSecondaryAction: BluetoothService.cancelPair(modelData)
        }
    }

    StyledText {
        Layout.alignment: Qt.AlignHCenter
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.small
        horizontalAlignment: Text.AlignHCenter
        text: {
            if (BluetoothService.isDiscovering)
                return qsTr("Searching for nearby devices…");
            if (BluetoothService.hiddenUnnamedCount > 0 && BluetoothService.hideUnnamedDevices)
                return qsTr("No named devices found (%1 unnamed hidden)").arg(BluetoothService.hiddenUnnamedCount);
            return qsTr("Tap Scan to search for nearby devices");
        }
        visible: availableRepeater.count === 0
        wrapMode: Text.WordWrap
    }
}
