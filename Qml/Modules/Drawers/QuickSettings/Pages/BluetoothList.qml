pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Core.Configs
import qs.Modules.Drawers.QuickSettings.Pages.Bluetooth

ColumnLayout {
    id: root

    spacing: Appearance.spacing.small

    BluetoothHeader {}

    AdapterControls {
        Layout.fillWidth: true
        isVisible: root.visible
    }

    PairedDevices {
        Layout.fillWidth: true
    }

    AvailableDevices {
        Layout.fillWidth: true
    }

    BlockedDevices {
        Layout.fillWidth: true
    }
}
