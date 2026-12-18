pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth

import qs.Components.Base
import qs.Components.Button
import qs.Components.Feedback
import qs.Core.Configs
import qs.Widgets.Shared
import qs.Services.Bluetooth
import qs.Services.Theme

import "../Components"

SettingsPageBase {
    id: root

    pageTitle: qsTr("Bluetooth")

    SettingsCard {
        title: qsTr("Adapter")

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3Error
            font.pixelSize: Appearance.fonts.size.normal
            text: qsTr("No Bluetooth adapter found. Ensure Bluetooth hardware is present and BlueZ is running.")
            visible: !BluetoothService.adapterAvailable
            wrapMode: Text.WordWrap
        }

        SettingRow {
            description: qsTr("Turn the Bluetooth adapter on or off.")
            label: qsTr("Enable Bluetooth:")
            visible: BluetoothService.adapterAvailable

            StyledSwitch {
                Layout.preferredHeight: 32
                Layout.preferredWidth: 52
                checked: BluetoothService.adapterEnabled
                enabled: BluetoothService.adapterAvailable && !BluetoothService.adapterBlocked
                onToggled: BluetoothService.setEnabled(checked)
            }
        }

        SettingRow {
            description: qsTr("Allow nearby devices to discover this machine.")
            label: qsTr("Discoverable:")
            visible: BluetoothService.adapterAvailable && BluetoothService.adapterEnabled

            StyledSwitch {
                Layout.preferredHeight: 32
                Layout.preferredWidth: 52
                checked: BluetoothService.discoverable
                onToggled: BluetoothService.setDiscoverable(checked)
            }
        }

        SettingRow {
            description: qsTr("Allow nearby devices to request pairing.")
            label: qsTr("Pairable:")
            visible: BluetoothService.adapterAvailable && BluetoothService.adapterEnabled

            StyledSwitch {
                Layout.preferredHeight: 32
                Layout.preferredWidth: 52
                checked: BluetoothService.pairable
                onToggled: BluetoothService.setPairable(checked)
            }
        }

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3Error
            font.pixelSize: Appearance.fonts.size.normal
            text: qsTr("Adapter is blocked by rfkill. Unblock it with: rfkill unblock bluetooth")
            visible: BluetoothService.adapterBlocked
            wrapMode: Text.WordWrap
        }

        StyledText {
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.normal
            text: qsTr("Enabling…")
            visible: BluetoothService.adapterAvailable && BluetoothService.adapter && BluetoothService.adapter.state === BluetoothAdapterState.Enabling // qmllint disable
        }

        StyledText {
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.normal
            text: qsTr("Disabling…")
            visible: BluetoothService.adapterAvailable && BluetoothService.adapter && BluetoothService.adapter.state === BluetoothAdapterState.Disabling // qmllint disable
        }

        GridLayout {
            columnSpacing: Appearance.spacing.normal
            columns: 2

            SettingRow {
                description: qsTr("Local Bluetooth adapter.")
                label: qsTr("Adapter")
                visible: BluetoothService.adapterAvailable

                StyledText {
                    Layout.maximumWidth: 320
                    color: ColorsService.m3Colors.m3OnSurface
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.normal
                    text: {
                        if (!BluetoothService.adapter)
                            return "—";
                        const id   = BluetoothService.adapter.adapterId || "";
                        const name = BluetoothService.adapter.name || "";
                        if (name && id)
                            return `${name} (${id})`;
                        return name || id || "—";
                    }
                }
            }

            SettingRow {
                description: qsTr("Bluetooth device address.")
                label: qsTr("Address")
                visible: BluetoothService.adapterAvailable

                StyledText {
                    Layout.maximumWidth: 320
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    elide: Text.ElideMiddle
                    font.pixelSize: Appearance.fonts.size.small
                    text: BluetoothService.adapter ? BluetoothService.adapter.dbusPath : "—"
                }
            }
        }
    }

    SettingsCard {
        title: qsTr("Paired devices")
        visible: BluetoothService.adapterEnabled

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.normal

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.normal
                text: qsTr("No paired devices")
                visible: pairedRepeater.count === 0
            }

            Repeater {
                id: pairedRepeater

                model: ScriptModel {
                    objectProp: "address"
                    values: BluetoothService.pairedDevices
                }
                delegate: BluetoothDeviceRow {
                    required property var modelData

                    device: modelData
                    showBlockAction: true
                    showForgetAction: true
                    onBlockToggled: modelData.blocked = !modelData.blocked
                    onForgetAction: modelData.forget()
                    onPrimaryAction: modelData.connected ? modelData.disconnect() : modelData.connect()
                }
            }
        }
    }

    SettingsCard {
        showTitle: false
        title: qsTr("Available devices")
        visible: BluetoothService.adapterEnabled

        Progress {
            Layout.fillWidth: true
            condition: BluetoothService.isDiscovering
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3Primary
                font.pixelSize: Appearance.fonts.size.large
                font.weight: Font.DemiBold
                text: qsTr("Available devices")
            }

            FloatingButton {
                backgroundRadius: Appearance.rounding.small
                buttonEnabled: BluetoothService.adapterAvailable && !BluetoothService.adapterBlocked
                color: "transparent"
                disabledTooltipText: !BluetoothService.adapterAvailable ? qsTr("No Bluetooth adapter available") : qsTr("Bluetooth adapter is blocked")
                icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
                icon.name: "bluetooth_searching"
                implicitHeight: 32
                implicitWidth: 32
                tooltipText: BluetoothService.isDiscovering ? qsTr("Stop scanning") : qsTr("Scan for devices")
                onClicked: {
                    if (BluetoothService.isDiscovering)
                        BluetoothService.setDiscovering(false);
                    else
                        BluetoothService.setDiscovering(true);
                }
            }
        }

        ColumnLayout {

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.normal
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("No devices found — turn on scanning to discover nearby devices.")
                visible: availableRepeater.count === 0 && !BluetoothService.isDiscovering
                wrapMode: Text.WordWrap
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.normal
                text: qsTr("Searching for devices…")
                visible: availableRepeater.count === 0 && BluetoothService.isDiscovering
            }

            Repeater {
                id: availableRepeater

                model: ScriptModel {
                    objectProp: "address"
                    values: BluetoothService.availableDevices
                }
                delegate: BluetoothDeviceRow {
                    required property var modelData

                    device: modelData
                    showPairActions: true
                    onPrimaryAction: modelData.pair()
                    onSecondaryAction: modelData.cancelPair()
                }
            }
        }
    }
}
