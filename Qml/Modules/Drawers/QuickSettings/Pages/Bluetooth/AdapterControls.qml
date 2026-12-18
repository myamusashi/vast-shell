pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Feedback
import qs.Core.Configs
import qs.Services.Bluetooth
import qs.Services.Theme

ColumnLayout {
    id: root

    required property bool isVisible

    spacing: Appearance.spacing.small

    Progress {
        Layout.fillWidth: true
        condition: BluetoothService.isDiscovering && root.isVisible
    }

    RowLayout {
        Layout.fillWidth: true

        StyledText {
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.normal
            text: qsTr("Bluetooth")
        }

        Item {
            Layout.fillWidth: true
        }

        StyledSwitch {
            Layout.preferredHeight: 32
            Layout.preferredWidth: 52
            checked: BluetoothService.adapterEnabled
            enabled: BluetoothService.adapterAvailable && !BluetoothService.adapterBlocked
            onToggled: BluetoothService.setEnabled(checked)
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: BluetoothService.adapterAvailable && BluetoothService.adapterEnabled

        StyledText {
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.normal
            text: qsTr("Discoverable")
        }

        Item {
            Layout.fillWidth: true
        }

        StyledSwitch {
            Layout.preferredHeight: 32
            Layout.preferredWidth: 52
            checked: BluetoothService.discoverable
            onToggled: BluetoothService.setDiscoverable(checked)
        }
    }
}
