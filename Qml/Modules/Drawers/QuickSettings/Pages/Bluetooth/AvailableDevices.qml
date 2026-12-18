pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Widgets.Shared
import qs.Services.Bluetooth
import qs.Services.Theme

ColumnLayout {
    spacing: Math.round(Appearance.spacing.small * 0.5)
    visible: BluetoothService.adapterEnabled
    clip: true

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.normal
            font.weight: Font.DemiBold
            text: qsTr("Available devices")
        }

        FloatingButton {
            backgroundRadius: Appearance.rounding.small
            buttonEnabled: BluetoothService.adapterAvailable && !BluetoothService.adapterBlocked
            color: "transparent"
            disabledTooltipText: !BluetoothService.adapterAvailable ? qsTr("No Bluetooth adapter available") : qsTr("Bluetooth adapter is blocked")
            icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
            icon.name: "refresh"
            implicitHeight: 28
            implicitWidth: 28
            spinning: BluetoothService.isDiscovering
            tooltipText: BluetoothService.isDiscovering ? qsTr("Stop scanning") : qsTr("Scan for devices")
            onClicked: {
                if (BluetoothService.isDiscovering)
                    BluetoothService.setDiscovering(false);
                else
                    BluetoothService.setDiscovering(true);
            }
        }
    }

    Repeater {
        id: availableRepeater

        model: BluetoothService.availableDevices
        delegate: BluetoothDeviceRow {
            required property var modelData

            device: modelData
            showPairActions: true
            onPrimaryAction: modelData.pair()
            onSecondaryAction: modelData.cancelPair()
        }
    }

    StyledText {
        Layout.alignment: Qt.AlignHCenter
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.normal
        horizontalAlignment: Text.AlignHCenter
        text: qsTr("Searching for devices…")
        visible: availableRepeater.count === 0 && BluetoothService.isDiscovering
        wrapMode: Text.WordWrap
    }

    StyledText {
        Layout.alignment: Qt.AlignHCenter
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.normal
        horizontalAlignment: Text.AlignHCenter
        text: qsTr("No new devices — turn on scanning")
        visible: availableRepeater.count === 0 && !BluetoothService.isDiscovering && BluetoothService.hasPaired
        wrapMode: Text.WordWrap
    }
}
