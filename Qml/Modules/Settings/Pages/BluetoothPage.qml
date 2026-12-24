pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth

import qs.Components.Base
import qs.Components.Button
import qs.Components.Dialog
import qs.Components.Feedback
import qs.Components.Input
import qs.Components.Menu
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Bluetooth
import qs.Services.Theme
import qs.Widgets.Shared

import "../Components"

SettingsPageBase {
    id: root

    readonly property var    filteredAvailableDevices: root.filterDevices(BluetoothService.availableDevices)
    readonly property var    filteredBlockedDevices: root.filterDevices(BluetoothService.blockedDevices)
    readonly property var    filteredPairedDevices: root.filterDevices(BluetoothService.pairedDevices)
    readonly property string normalizedFilter: root.deviceFilterText.trim().toLowerCase()
    readonly property var    timeoutOptions: [
        {
            display: qsTr("Always (no timeout)"),
            value: 0
        },
        {
            display: qsTr("1 minute"),
            value: 60
        },
        {
            display: qsTr("3 minutes"),
            value: 180
        },
        {
            display: qsTr("5 minutes"),
            value: 300
        },
        {
            display: qsTr("10 minutes"),
            value: 600
        }
    ]

    property string          deviceFilterText: ""
    property string          expandedAddress: ""
    property var             pendingForgetDevice: null

    function                 filterDevices(list): var {
        if (!list)
            return [];
        if (root.normalizedFilter === "")
            return list;
        return list.filter(device => {
            if (!device)
                return false;
            const hay = `${device.name || ""} ${device.deviceName || ""} ${device.address || ""}`.toLowerCase();
            return hay.indexOf(root.normalizedFilter) !== -1;
        });
    }

    function                 syncUiSurface(): void {
        if (root.visible)
            BluetoothService.registerUiSurface("settingsBluetooth");
        else
            BluetoothService.unregisterUiSurface("settingsBluetooth");
    }

    pageTitle: qsTr("Bluetooth")
    Component.onCompleted: root.syncUiSurface()
    Component.onDestruction: BluetoothService.unregisterUiSurface("settingsBluetooth")
    onVisibleChanged: root.syncUiSurface()

    BluetoothRenameDialog {
        id: renameDialog
    }

    ConfirmDialog {
        active: root.pendingForgetDevice !== null
        bodyText: root.pendingForgetDevice ? qsTr("Forget \"%1\"? You will need to pair it again before reconnecting.").arg(BluetoothService.displayName(root.pendingForgetDevice)) : ""
        cancelText: qsTr("Cancel")
        confirmText: qsTr("Forget")
        title: qsTr("Forget Bluetooth Device?")
        onAccepted: {
            const target             = root.pendingForgetDevice;
            root.pendingForgetDevice = null;
            if (target) {
                if (root.expandedAddress === target.address)
                    root.expandedAddress = "";
                BluetoothService.forgetDevice(target);
            }
        }
        onRejected: root.pendingForgetDevice = null
    }

    SettingsCard {
        searchKeywords: ["MAC", "Alias", "Discoverable", "Pairable", "Timeout", "rfkill", "Adapter", "Agent"]
        title: qsTr("Adapter")

        Progress {
            Layout.fillWidth: true
            condition: BluetoothService.adapterTransitioning
        }

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3Error
            font.pixelSize: Appearance.fonts.size.normal
            text: qsTr("No Bluetooth adapter found. Ensure Bluetooth hardware is present and BlueZ is running.")
            visible: !BluetoothService.adapterAvailable
            wrapMode: Text.WordWrap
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
            text: BluetoothService.adapterState === BluetoothAdapterState.Enabling ? qsTr("Enabling Bluetooth…") : qsTr("Disabling Bluetooth…") // qmllint disable
            visible: BluetoothService.adapterAvailable && BluetoothService.adapterTransitioning
        }

        SettingRow {
            description: qsTr("Turn the Bluetooth adapter on or off.")
            label: qsTr("Enable Bluetooth:")
            visible: BluetoothService.adapterAvailable

            StyledSwitch {
                Layout.preferredHeight: 32
                Layout.preferredWidth: 52
                checked: BluetoothService.adapterEnabled
                enabled: BluetoothService.canToggleAdapter
                onToggled: BluetoothService.setEnabled(checked)
            }
        }

        SettingRow {
            description: qsTr("Choose which Bluetooth controller to manage.")
            label: qsTr("Bluetooth adapter:")
            visible: BluetoothService.adapters.length > 1

            DropdownField {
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

        SettingRow {
            description: qsTr("Broadcast name shown to nearby Bluetooth devices.")
            label: qsTr("Device name:")
            visible: BluetoothService.adapterAvailable && BluetoothService.adapterEnabled && !BluetoothService.adapterBlocked

            RowLayout {
                spacing: Appearance.spacing.small

                MaterialTextField {
                    id: adapterAliasField

                    Layout.preferredWidth: 220
                    compact: true
                    outlined: true
                    placeholderText: BluetoothService.adapterSystemName || qsTr("System default")
                    text: BluetoothService.adapterAlias || BluetoothService.adapterSystemName
                    onAccepted: BluetoothService.setAdapterAlias(text)
                }

                FloatingButton {
                    backgroundRadius: Appearance.rounding.small
                    buttonEnabled: adapterAliasField.text.trim() !== (BluetoothService.adapterAlias || BluetoothService.adapterSystemName).trim()
                    color: ColorsService.m3Colors.m3SurfaceContainerHigh
                    icon.color: ColorsService.m3Colors.m3OnSurface
                    icon.size: 18
                    icon.themedIcon: IconMap.check
                    implicitHeight: 32
                    implicitWidth: 32
                    tooltipText: qsTr("Apply adapter name")
                    onClicked: BluetoothService.setAdapterAlias(adapterAliasField.text)
                }

                FloatingButton {
                    backgroundRadius: Appearance.rounding.small
                    color: "transparent"
                    icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
                    icon.size: 18
                    icon.themedIcon: IconMap.restartAlt
                    implicitHeight: 32
                    implicitWidth: 32
                    tooltipText: qsTr("Reset to system default")
                    visible: BluetoothService.adapterAlias !== "" && BluetoothService.adapterSystemName !== "" && BluetoothService.adapterAlias !== BluetoothService.adapterSystemName
                    onClicked: BluetoothService.setAdapterAlias("")
                }
            }
        }

        SettingRow {
            description: qsTr("Allow nearby devices to discover this machine.")
            label: qsTr("Discoverable:")
            visible: BluetoothService.adapterAvailable && BluetoothService.adapterEnabled && !BluetoothService.adapterBlocked

            StyledSwitch {
                Layout.preferredHeight: 32
                Layout.preferredWidth: 52
                checked: BluetoothService.discoverable
                enabled: !BluetoothService.adapterTransitioning
                onToggled: BluetoothService.setDiscoverable(checked)
            }
        }

        SettingRow {
            description: qsTr("Automatically turn off discoverability after this duration.")
            label: qsTr("Discoverable timeout:")
            visible: BluetoothService.adapterAvailable && BluetoothService.adapterEnabled && !BluetoothService.adapterBlocked

            DropdownField {
                compact: true
                currentValue: BluetoothService.discoverableTimeout
                model: root.timeoutOptions
                placeholderText: BluetoothDeviceFormatter.timeoutLabel(BluetoothService.discoverableTimeout)
                textRole: "display"
                valueRole: "value"
                onActivated: index => {
                    const entry = root.timeoutOptions[index];
                    if (entry)
                        BluetoothService.setDiscoverableTimeout(entry.value);
                }
            }
        }

        SettingRow {
            description: qsTr("Allow nearby devices to request pairing.")
            label: qsTr("Pairable:")
            visible: BluetoothService.adapterAvailable && BluetoothService.adapterEnabled && !BluetoothService.adapterBlocked

            StyledSwitch {
                Layout.preferredHeight: 32
                Layout.preferredWidth: 52
                checked: BluetoothService.pairable
                enabled: !BluetoothService.adapterTransitioning
                onToggled: BluetoothService.setPairable(checked)
            }
        }

        SettingRow {
            description: qsTr("Automatically disable incoming pairing after this duration.")
            label: qsTr("Pairable timeout:")
            visible: BluetoothService.adapterAvailable && BluetoothService.adapterEnabled && !BluetoothService.adapterBlocked

            DropdownField {
                compact: true
                currentValue: BluetoothService.pairableTimeout
                model: root.timeoutOptions
                placeholderText: BluetoothDeviceFormatter.timeoutLabel(BluetoothService.pairableTimeout)
                textRole: "display"
                valueRole: "value"
                onActivated: index => {
                    const entry = root.timeoutOptions[index];
                    if (entry)
                        BluetoothService.setPairableTimeout(entry.value);
                }
            }
        }

        StyledRect {
            Layout.fillWidth: true
            color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHigh, 0.6)
            implicitHeight: adapterDetailsLayout.implicitHeight + Appearance.margin.normal * 2
            radius: Appearance.rounding.normal
            visible: BluetoothService.adapterAvailable

            ColumnLayout {
                id: adapterDetailsLayout

                anchors.fill: parent
                anchors.margins: Appearance.margin.normal
                spacing: Appearance.spacing.small

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.spacing.small

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.small
                        font.weight: Font.DemiBold
                        text: qsTr("Adapter details")
                    }

                    FloatingButton {
                        backgroundRadius: Appearance.rounding.small
                        buttonEnabled: !BluetoothService.detailsRefreshing
                        color: "transparent"
                        icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
                        icon.size: 16
                        icon.themedIcon: IconMap.refresh
                        implicitHeight: 24
                        implicitWidth: 24
                        spinning: BluetoothService.detailsRefreshing
                        tooltipText: qsTr("Refresh adapter details")
                        onClicked: BluetoothService.refreshAdapterDetails()
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columnSpacing: Appearance.spacing.large
                    columns: 2
                    rowSpacing: Math.round(Appearance.spacing.small * 0.6)

                    DetailCell {
                        label: qsTr("Adapter ID")
                        value: BluetoothService.adapter?.adapterId || "—"
                    }

                    DetailCell {
                        label: qsTr("Hardware address")
                        value: BluetoothService.adapterAddress || "—"
                    }

                    DetailCell {
                        label: qsTr("System name")
                        value: BluetoothService.adapterSystemName || "—"
                    }

                    DetailCell {
                        label: qsTr("Pairing agent")
                        value: BluetoothService.agentActive ? qsTr("Active (KeyboardDisplay)") : qsTr("Inactive")
                    }

                    DetailCell {
                        label: qsTr("Address type")
                        value: BluetoothService.adapterAddressType || "—"
                        visible: BluetoothService.adapterAddressType !== ""
                    }

                    DetailCell {
                        label: qsTr("D-Bus path")
                        value: BluetoothService.adapter?.dbusPath || "—"
                    }
                }
            }
        }
    }

    SettingsCard {
        searchKeywords: ["Trust", "Wake", "Rename", "Battery", "Profiles", "Forget", "Connect"]
        title: qsTr("Paired devices")
        visible: BluetoothService.adapterEnabled && !BluetoothService.adapterBlocked

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            MaterialTextField {
                Layout.fillWidth: true
                compact: true
                outlined: true
                placeholderText: qsTr("Filter Bluetooth devices by name or address…")
                text: root.deviceFilterText
                onTextEdited: root.deviceFilterText = text
            }

            FloatingButton {
                backgroundRadius: Appearance.rounding.small
                color: "transparent"
                icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
                icon.size: 18
                icon.themedIcon: IconMap.close
                implicitHeight: 32
                implicitWidth: 32
                tooltipText: qsTr("Clear filter")
                visible: root.deviceFilterText !== ""
                onClicked: root.deviceFilterText = ""
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.normal
                horizontalAlignment: Text.AlignHCenter
                text: root.normalizedFilter !== "" ? qsTr("No paired devices match \"%1\".").arg(root.deviceFilterText.trim()) : qsTr("No paired devices")
                visible: pairedRepeater.count === 0
                wrapMode: Text.WordWrap
            }

            Repeater {
                id: pairedRepeater

                model: ScriptModel {
                    objectProp: "address"
                    values: root.filteredPairedDevices
                }
                delegate: ColumnLayout {
                    id: pairedItem

                    required property var  modelData

                    readonly property var  deviceDetails: {
                        void BluetoothService.deviceDetailsRevision;
                        return BluetoothService.deviceDetails(pairedItem.modelData);
                    }
                    readonly property bool expanded: root.expandedAddress === (pairedItem.modelData?.address ?? "")

                    Layout.fillWidth: true
                    spacing: Appearance.spacing.small

                    BluetoothDeviceRow {
                        detailsExpanded: pairedItem.expanded
                        device: pairedItem.modelData
                        showDetailsAction: true
                        showForgetAction: true
                        onDetailsToggled: {
                            const addr = pairedItem.modelData?.address ?? "";
                            if (root.expandedAddress === addr) {
                                root.expandedAddress = "";
                            } else {
                                root.expandedAddress = addr;
                                BluetoothService.refreshDeviceDetails(pairedItem.modelData);
                            }
                        }
                        onForgetAction: root.pendingForgetDevice = pairedItem.modelData
                        onPrimaryAction: BluetoothService.toggleDeviceConnection(pairedItem.modelData)
                    }

                    Loader {
                        Layout.fillWidth: true
                        active: pairedItem.expanded
                        visible: active
                        sourceComponent: StyledRect {
                            color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHigh, 0.55)
                            implicitHeight: optionsLayout.implicitHeight + Appearance.margin.normal * 2
                            radius: Appearance.rounding.normal

                            ColumnLayout {
                                id: optionsLayout

                                anchors.fill: parent
                                anchors.margins: Appearance.margin.normal
                                spacing: Appearance.spacing.small

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Appearance.spacing.small

                                    StyledText {
                                        Layout.fillWidth: true
                                        color: ColorsService.m3Colors.m3OnSurface
                                        font.pixelSize: Appearance.fonts.size.small
                                        font.weight: Font.DemiBold
                                        text: qsTr("Device options & details")
                                    }

                                    ExtendedFloatingButton {
                                        color: ColorsService.m3Colors.m3SurfaceContainerHighest
                                        icon.color: ColorsService.m3Colors.m3OnSurface
                                        icon.themedIcon: IconMap.edit
                                        outlined: true
                                        text: qsTr("Rename")
                                        textColor: ColorsService.m3Colors.m3OnSurface
                                        onClicked: renameDialog.show(pairedItem.modelData)
                                    }
                                }

                                SettingRow {
                                    description: qsTr("Allow this device to reconnect automatically without authorization prompts.")
                                    label: qsTr("Trusted:")

                                    StyledSwitch {
                                        Layout.preferredHeight: 30
                                        Layout.preferredWidth: 48
                                        checked: !!(pairedItem.modelData?.trusted)
                                        onToggled: BluetoothService.setTrusted(pairedItem.modelData, checked)
                                    }
                                }

                                SettingRow {
                                    description: qsTr("Allow this Bluetooth device to wake the computer from suspend.")
                                    label: qsTr("Wake from suspend:")

                                    StyledSwitch {
                                        Layout.preferredHeight: 30
                                        Layout.preferredWidth: 48
                                        checked: !!(pairedItem.modelData?.wakeAllowed)
                                        onToggled: BluetoothService.setWakeAllowed(pairedItem.modelData, checked)
                                    }
                                }

                                SettingRow {
                                    description: qsTr("Reject incoming and outgoing connections for this device.")
                                    label: qsTr("Block device:")

                                    StyledSwitch {
                                        Layout.preferredHeight: 30
                                        Layout.preferredWidth: 48
                                        checked: !!(pairedItem.modelData?.blocked)
                                        onToggled: {
                                            if (checked)
                                                root.expandedAddress = "";
                                            BluetoothService.setBlocked(pairedItem.modelData, checked);
                                        }
                                    }
                                }

                                GridLayout {
                                    Layout.fillWidth: true
                                    Layout.topMargin: Math.round(Appearance.spacing.small * 0.5)
                                    columnSpacing: Appearance.spacing.large
                                    columns: 2
                                    rowSpacing: Math.round(Appearance.spacing.small * 0.6)

                                    DetailCell {
                                        label: qsTr("MAC address")
                                        value: pairedItem.modelData?.address || "—"
                                    }

                                    DetailCell {
                                        label: qsTr("Hardware name")
                                        value: pairedItem.modelData?.deviceName || "—"
                                    }

                                    DetailCell {
                                        label: qsTr("Bonded")
                                        value: pairedItem.modelData?.bonded ? qsTr("Yes") : qsTr("No")
                                    }

                                    DetailCell {
                                        label: qsTr("Battery")
                                        value: pairedItem.modelData?.batteryAvailable ? `${BluetoothDeviceFormatter.batteryPercent(pairedItem.modelData)}%` : qsTr("Not reported")
                                    }

                                    DetailCell {
                                        label: qsTr("Signal (RSSI)")
                                        value: pairedItem.deviceDetails?.hasRssi ? qsTr("%1 (%2 dBm)").arg(BluetoothDeviceFormatter.rssiQualityLabel(pairedItem.deviceDetails.rssi)).arg(pairedItem.deviceDetails.rssi) : "—"
                                        visible: !!(pairedItem.deviceDetails?.hasRssi)
                                    }

                                    DetailCell {
                                        label: qsTr("Address type")
                                        value: pairedItem.deviceDetails?.addressType || "—"
                                        visible: !!(pairedItem.deviceDetails?.addressType)
                                    }
                                }

                                DetailCell {
                                    Layout.fillWidth: true
                                    label: qsTr("Supported profiles")
                                    value: {
                                        const profiles = pairedItem.deviceDetails?.profiles || [];
                                        return profiles.length > 0 ? profiles.join(" · ") : qsTr("None reported");
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    SettingsCard {
        searchKeywords: ["Scan", "Discover", "Pair", "Nearby", "Unnamed", "RSSI"]
        showTitle: false
        title: qsTr("Available devices")
        visible: BluetoothService.adapterEnabled && !BluetoothService.adapterBlocked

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
                text: BluetoothService.isDiscovering && BluetoothService.discoverySecondsLeft > 0 ? qsTr("Available devices · %1s").arg(BluetoothService.discoverySecondsLeft) : qsTr("Available devices")
            }

            ExtendedFloatingButton {
                color: ColorsService.m3Colors.m3SurfaceContainerHigh
                icon.color: BluetoothService.hideUnnamedDevices ? ColorsService.m3Colors.m3OnSurfaceVariant : ColorsService.m3Colors.m3Primary
                icon.themedIcon: BluetoothService.hideUnnamedDevices ? IconMap.visibilityOff : IconMap.visibility
                outlined: true
                text: BluetoothService.hideUnnamedDevices ? qsTr("Show unnamed (%1)").arg(BluetoothService.hiddenUnnamedCount) : qsTr("Hide unnamed")
                textColor: ColorsService.m3Colors.m3OnSurface
                visible: BluetoothService.hiddenUnnamedCount > 0 || !BluetoothService.hideUnnamedDevices
                onClicked: BluetoothService.hideUnnamedDevices = !BluetoothService.hideUnnamedDevices
            }

            ExtendedFloatingButton {
                color: BluetoothService.isDiscovering ? ColorsService.m3Colors.m3PrimaryContainer : ColorsService.m3Colors.m3SurfaceContainerHigh
                enabled: BluetoothService.canScan
                icon.color: BluetoothService.isDiscovering ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurface
                icon.themedIcon: BluetoothService.isDiscovering ? IconMap.stop : IconMap.bluetoothSearching
                outlined: !BluetoothService.isDiscovering
                text: BluetoothService.isDiscovering ? qsTr("Stop scan") : qsTr("Scan")
                textColor: BluetoothService.isDiscovering ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurface
                onClicked: BluetoothService.toggleDiscovery()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.normal
                horizontalAlignment: Text.AlignHCenter
                text: {
                    if (root.normalizedFilter !== "")
                        return qsTr("No available devices match \"%1\".").arg(root.deviceFilterText.trim());
                    if (BluetoothService.isDiscovering)
                        return qsTr("Searching for nearby devices…");
                    if (BluetoothService.hiddenUnnamedCount > 0 && BluetoothService.hideUnnamedDevices)
                        return qsTr("No named devices found (%1 unnamed hidden). Click \"Show unnamed\" or scan again.").arg(BluetoothService.hiddenUnnamedCount);
                    return qsTr("No devices found — click Scan to discover nearby devices.");
                }
                visible: availableRepeater.count === 0
                wrapMode: Text.WordWrap
            }

            Repeater {
                id: availableRepeater

                model: ScriptModel {
                    objectProp: "address"
                    values: root.filteredAvailableDevices
                }
                delegate: BluetoothDeviceRow {
                    required property var modelData

                    device: modelData
                    showBlockAction: true
                    showPairActions: true
                    onBlockToggled: BluetoothService.setBlocked(modelData, true)
                    onPrimaryAction: BluetoothService.pairDevice(modelData, true)
                    onSecondaryAction: BluetoothService.cancelPair(modelData)
                }
            }
        }
    }

    SettingsCard {
        searchKeywords: ["Blocked", "Unblock"]
        title: qsTr("Blocked devices")
        visible: BluetoothService.hasBlocked

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.normal
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("No blocked devices match \"%1\".").arg(root.deviceFilterText.trim())
                visible: blockedRepeater.count === 0
                wrapMode: Text.WordWrap
            }

            Repeater {
                id: blockedRepeater

                model: ScriptModel {
                    objectProp: "address"
                    values: root.filteredBlockedDevices
                }
                delegate: BluetoothDeviceRow {
                    required property var modelData

                    device: modelData
                    showForgetAction: true
                    onBlockToggled: BluetoothService.setBlocked(modelData, false)
                    onForgetAction: root.pendingForgetDevice = modelData
                }
            }
        }
    }

    component DetailCell: ColumnLayout {
        id: detailCell

        required property string label
        required property string value

        Layout.fillWidth: true
        spacing: 2

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.small
            text: detailCell.label
        }

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurface
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.normal
            font.weight: Font.Medium
            text: detailCell.value
            wrapMode: Text.WordWrap
        }
    }
}
