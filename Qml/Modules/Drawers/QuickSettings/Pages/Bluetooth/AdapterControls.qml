pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Components.Feedback
import qs.Components.Menu
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Bluetooth
import qs.Services.Theme

ColumnLayout {
    id: root

    required property bool isVisible

    spacing: Appearance.spacing.small

    Progress {
        Layout.fillWidth: true
        condition: (BluetoothService.isDiscovering || BluetoothService.adapterTransitioning) && root.isVisible
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        StyledText {
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.normal
            text: qsTr("Bluetooth")
        }

        Item {
            Layout.fillWidth: true
        }

        FloatingButton {
            backgroundRadius: Appearance.rounding.small
            buttonEnabled: BluetoothService.canScan
            color: "transparent"
            disabledTooltipText: !BluetoothService.adapterAvailable ? qsTr("No Bluetooth adapter available") : BluetoothService.adapterBlocked ? qsTr("Bluetooth adapter is blocked by rfkill") : qsTr("Turn on Bluetooth to scan")
            icon.color: BluetoothService.isDiscovering ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurfaceVariant
            icon.size: 18
            icon.themedIcon: IconMap.refresh
            implicitHeight: 28
            implicitWidth: 28
            spinning: BluetoothService.isDiscovering && root.isVisible
            tooltipText: BluetoothService.isDiscovering ? (BluetoothService.discoverySecondsLeft > 0 ? qsTr("Stop scanning (%1s left)").arg(BluetoothService.discoverySecondsLeft) : qsTr("Stop scanning")) : qsTr("Scan for devices")
            visible: BluetoothService.adapterAvailable
            onClicked: BluetoothService.toggleDiscovery()
        }

        StyledSwitch {
            Layout.preferredHeight: 32
            Layout.preferredWidth: 52
            checked: BluetoothService.adapterEnabled
            enabled: BluetoothService.canToggleAdapter
            onToggled: BluetoothService.setEnabled(checked)
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small
        visible: BluetoothService.adapters.length > 1

        StyledText {
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.small
            text: qsTr("Adapter")
        }

        Item {
            Layout.fillWidth: true
        }

        DropdownField {
            compact: true
            currentValue: BluetoothService.adapter ? BluetoothService.adapter.adapterId : ""
            model: BluetoothService.adapterModel
            textRole: "display"
            valueRole: "value"
            onActivated: index => {
                const entry = BluetoothService.adapterModel[index];
                if (entry)
                    BluetoothService.selectedAdapterId = entry.value;
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: BluetoothService.adapterAvailable && BluetoothService.adapterEnabled && !BluetoothService.adapterBlocked

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.normal
                text: qsTr("Discoverable")
            }

            StyledText {
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                text: BluetoothService.discoverableTimeout > 0 ? qsTr("Visible for %1").arg(BluetoothDeviceFormatter.timeoutLabel(BluetoothService.discoverableTimeout)) : qsTr("Visible to nearby devices")
                visible: BluetoothService.discoverable
            }
        }

        StyledSwitch {
            Layout.preferredHeight: 32
            Layout.preferredWidth: 52
            checked: BluetoothService.discoverable
            enabled: !BluetoothService.adapterTransitioning
            onToggled: BluetoothService.setDiscoverable(checked)
        }
    }

    StyledRect {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3ErrorContainer
        implicitHeight: errorBannerLayout.implicitHeight + Appearance.margin.small * 2
        radius: Appearance.rounding.normal
        visible: !BluetoothService.adapterAvailable || BluetoothService.adapterBlocked

        RowLayout {
            id: errorBannerLayout

            anchors.fill: parent
            anchors.margins: Appearance.margin.small
            spacing: Appearance.spacing.small

            Icon {
                color: ColorsService.m3Colors.m3OnErrorContainer
                font.pixelSize: Appearance.fonts.size.large
                themedIcon: IconMap.warning
            }

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnErrorContainer
                font.pixelSize: Appearance.fonts.size.small
                font.weight: Font.Medium
                text: !BluetoothService.adapterAvailable ? qsTr("No Bluetooth adapter detected. Ensure hardware is present and BlueZ is running.") : qsTr("Bluetooth is blocked by rfkill. Run: rfkill unblock bluetooth")
                wrapMode: Text.WordWrap
            }
        }
    }
}
