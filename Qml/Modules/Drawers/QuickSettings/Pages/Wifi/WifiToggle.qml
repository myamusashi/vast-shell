pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Components.Feedback
import qs.Components.Menu
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme
import qs.Services.Wifi

ColumnLayout {
    id: root

    required property bool isVisible

    readonly property bool canScanOrJoin: WifiService.hasAdapter && WifiService.wifiEnabled && WifiService.wifiHardwareEnabled && !WifiService.isAccessPointMode && WifiService.nmManaged

    signal                 hiddenNetworkRequested

    spacing: Appearance.spacing.small

    Progress {
        Layout.fillWidth: true
        condition: WifiService.isScanning && root.isVisible
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        StyledText {
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.normal
            text: qsTr("Wi-Fi")
        }

        Item {
            Layout.fillWidth: true
        }

        FloatingButton {
            backgroundRadius: Appearance.rounding.small
            buttonEnabled: root.canScanOrJoin
            color: "transparent"
            disabledTooltipText: qsTr("Turn on Wi-Fi to join a hidden network")
            icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
            icon.size: 18
            icon.themedIcon: IconMap.wifiAdd
            implicitHeight: 28
            implicitWidth: 28
            tooltipText: qsTr("Join hidden network")
            visible: WifiService.hasAdapter && WifiService.wifiEnabled && WifiService.wifiHardwareEnabled
            onClicked: root.hiddenNetworkRequested()
        }

        FloatingButton {
            backgroundRadius: Appearance.rounding.small
            buttonEnabled: root.canScanOrJoin
            color: "transparent"
            disabledTooltipText: !WifiService.hasAdapter ? qsTr("No Wi-Fi adapter available") : !WifiService.wifiHardwareEnabled ? qsTr("Wi-Fi is disabled by hardware switch") : qsTr("Turn on Wi-Fi to scan")
            icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
            icon.size: 18
            icon.themedIcon: IconMap.refresh
            implicitHeight: 28
            implicitWidth: 28
            spinning: WifiService.isScanning && root.isVisible
            tooltipText: qsTr("Rescan networks")
            visible: WifiService.hasAdapter
            onClicked: WifiService.rescan()
        }

        StyledSwitch {
            Layout.preferredHeight: 32
            Layout.preferredWidth: 52
            checked: WifiService.wifiEnabled
            enabled: WifiService.canToggleWifi
            onToggled: WifiService.setWifiEnabled(checked)
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small
        visible: WifiService.wifiDevices.length > 1

        StyledText {
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.small
            text: qsTr("Adapter")
        }

        Item {
            Layout.fillWidth: true
        }

        DropdownField {
            currentValue: WifiService.activeDevice ? WifiService.activeDevice.name : ""
            model: WifiService.adapterModel
            textRole: "display"
            valueRole: "value"
            onActivated: index => {
                const entry = WifiService.adapterModel[index];
                if (entry)
                    WifiService.selectedDeviceName = entry.value;
            }
        }
    }
}
