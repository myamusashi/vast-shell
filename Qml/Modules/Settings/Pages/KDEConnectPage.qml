pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Core.Configs
import qs.Core.Utils
import qs.Components.Base
import qs.Components.Dialog.FileDialog
import qs.Components.Input
import qs.Widgets.Shared
import qs.Services.KdeConnect
import qs.Services.Theme

import "../Components"

SettingsPageBase {
    id: page

    property string deviceIdToTransfer: ""

    fillViewport: true

    SettingsStatusRow {
        heading: qsTr("%1 paired · %2 available").arg(KdeConnectService.allDevices.length).arg(KdeConnectService.availableDevices.length)
        themedIcon: IconMap.devices
    }

    SettingsCard {
        title: qsTr("Paired Devices")

        ColumnLayout {
            spacing: Appearance.spacing.normal

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.normal
                text: qsTr("No devices paired")
                visible: KdeConnectService.allDevices.length === 0
            }

            Repeater {
                model: ScriptModel {
                    objectProp: "id"
                    values: KdeConnectService.allDevices
                }
                delegate: KdeDeviceRow {
                    required property var modelData

                    actionText: qsTr("Transfer")
                    device: modelData
                    onActionTriggered: {
                        page.deviceIdToTransfer = modelData.id;
                        transferFileDialog.openFileDialog();
                    }
                }
            }
        }
    }

    SettingsCard {
        Layout.fillHeight: true
        title: qsTr("Available Devices")

        ColumnLayout {
            spacing: Appearance.spacing.normal

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.normal
                text: qsTr("No devices available")
                visible: KdeConnectService.availableDevices.length === 0
            }

            Repeater {
                model: ScriptModel {
                    objectProp: "id"
                    values: KdeConnectService.availableDevices
                }
                delegate: KdeDeviceRow {
                    required property var modelData

                    actionText: qsTr("Pair")
                    device: modelData
                    onActionTriggered: KdeConnectService.pair(modelData.id)
                }
            }
        }
    }

    SettingsCard {
        collapsible: true
        summary: Configs.kdeConnect.pollingEnabled ? qsTr("Every %1 s").arg(Configs.kdeConnect.pollInterval / 1000) : qsTr("Off")
        title: qsTr("Device Discovery")

        SettingRow {
            searchKey: "Enable Polling"
            searchKeywords: ["Enable Polling"]
            label: qsTr("Scan for devices")

            SettingsSwitch {
                checked: Configs.kdeConnect.pollingEnabled
                onCheckedChanged: Configs.kdeConnect.pollingEnabled = checked
            }
        }

        SettingRow {
            searchKey: "Poll Interval (s)"
            searchKeywords: ["Poll Interval (s)"]
            label: qsTr("Scan interval (seconds)")

            MaterialTextField {
                compact: true
                Layout.preferredWidth: 120
                text: (Configs.kdeConnect.pollInterval / 1000).toString()
                onTextChanged: {
                    var parsed = parseInt(text);
                    if (!isNaN(parsed) && parsed > 0)
                        Configs.kdeConnect.pollInterval = parsed * 1000;
                }
            }
        }
    }

    SettingsCard {
        collapsible: true
        summary: KdeConnectService.myDeviceId || qsTr("Not detected")
        title: qsTr("Local Device")

        SettingRow {
            description: qsTr("Unique identifier of this device.")
            label: qsTr("Device ID")

            StyledText {
                Layout.maximumWidth: 300
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                elide: Text.ElideMiddle
                font.pixelSize: Appearance.fonts.size.normal
                text: KdeConnectService.myDeviceId || qsTr("Not detected")
            }
        }
    }

    FileDialog {
        id: transferFileDialog

        selectFolder: false
        onFileSelected: path => {
            if (page.deviceIdToTransfer)
                KdeConnectService.shareFile(page.deviceIdToTransfer, path.replace("file://", ""));
        }
    }
}
