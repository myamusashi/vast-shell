pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Services

ColumnLayout {
    spacing: Math.round(Appearance.spacing.small * 0.5)
    visible: BluetoothServices.adapterEnabled
    clip: true

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        StyledText {
            Layout.fillWidth: true
            color: Colours.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.normal
            font.weight: Font.DemiBold
            text: qsTr("Available devices")
        }

        FloatingButton {
            backgroundRadius: Appearance.rounding.small
            buttonEnabled: BluetoothServices.adapterAvailable && !BluetoothServices.adapterBlocked
            color: "transparent"
            disabledTooltipText: !BluetoothServices.adapterAvailable ? qsTr("No Bluetooth adapter available") : qsTr("Bluetooth adapter is blocked")
            icon.color: Colours.m3Colors.m3OnSurfaceVariant
            icon.name: "refresh"
            implicitHeight: 28
            implicitWidth: 28
            spinning: BluetoothServices.isDiscovering
            tooltipText: BluetoothServices.isDiscovering ? qsTr("Stop scanning") : qsTr("Scan for devices")
            onClicked: {
                if (BluetoothServices.isDiscovering)
                    BluetoothServices.setDiscovering(false);
                else
                    BluetoothServices.setDiscovering(true);
            }
        }
    }

    Repeater {
        id: availableRepeater

        model: BluetoothServices.availableDevices
        delegate: BluetoothDeviceDelegate {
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
        color: Colours.m3Colors.m3OnSurfaceVariant
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.normal
        horizontalAlignment: Text.AlignHCenter
        text: qsTr("Searching for devices…")
        visible: availableRepeater.count === 0 && BluetoothServices.isDiscovering
        wrapMode: Text.WordWrap
    }

    StyledText {
        Layout.alignment: Qt.AlignHCenter
        Layout.fillWidth: true
        color: Colours.m3Colors.m3OnSurfaceVariant
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.normal
        horizontalAlignment: Text.AlignHCenter
        text: qsTr("No new devices — turn on scanning")
        visible: availableRepeater.count === 0 && !BluetoothServices.isDiscovering && BluetoothServices.hasPaired
        wrapMode: Text.WordWrap
    }
}
