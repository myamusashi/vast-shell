pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Button
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

import "../../Components"

SettingsCard {
    id: root

    signal editRequested(var targetNetwork)

    searchKeywords: ["Ethernet", "IPv4", "IPv6", "DNS", "Static IP"]
    title: qsTr("Wired")

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.normal
        text: qsTr("No wired network devices found.")
        visible: wiredDeviceRepeater.count === 0
        wrapMode: Text.WordWrap
    }

    Repeater {
        id: wiredDeviceRepeater

        model: ScriptModel {
            objectProp: "name"
            values: Networking.devices.values.filter(device => device.type === DeviceType.Wired)
        }
        delegate: ColumnLayout {
            id: deviceDelegate

            required property WiredDevice modelData

            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            SettingRow {
                description: {
                    const addressPart = deviceDelegate.modelData.address ? `${deviceDelegate.modelData.address} · ` : "";
                    let linkPart      = qsTr("No carrier");
                    if (deviceDelegate.modelData.hasLink)
                        linkPart = qsTr("Link %1 Mbps").arg(deviceDelegate.modelData.linkSpeed);
                    return addressPart + linkPart;
                }
                label: deviceDelegate.modelData.name

                StyledSwitch {
                    Layout.preferredHeight: 32
                    Layout.preferredWidth: 52
                    checked: deviceDelegate.modelData.autoconnect
                    onToggled: Qt.callLater(() => {
                        // Defer device D-Bus write past the switch animation frame to keep toggle interaction responsive.
                        deviceDelegate.modelData.autoconnect = checked;
                    })
                }
            }

            Repeater {
                model: ScriptModel {
                    objectProp: "name"
                    values: [...deviceDelegate.modelData.networks.values]
                }
                delegate: WrapperRectangle {
                    id: wiredNetworkDelegate

                    required property Network modelData

                    readonly property color   primaryTextColor: modelData.connected ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3OnSurface
                    readonly property color   rowBackgroundColor: {
                        if (modelData.connected)
                            return ColorsService.m3Colors.m3Primary;
                        if (wiredTap.pressed)
                            return ColorsService.m3Colors.m3SurfaceContainerHigh;
                        return "transparent";
                    }
                    readonly property color   secondaryTextColor: modelData.connected ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3OnSurfaceVariant

                    Layout.alignment: Qt.AlignVCenter
                    Layout.fillWidth: true
                    color: rowBackgroundColor
                    margin: Appearance.margin.small
                    radius: Appearance.rounding.large

                    TapHandler {
                        id: wiredTap

                        onTapped: {
                            if (!wiredNetworkDelegate.modelData.connected)
                                wiredNetworkDelegate.modelData.connect();
                        }
                    }

                    RowLayout {
                        spacing: Appearance.spacing.small

                        Icon {
                            color: wiredNetworkDelegate.primaryTextColor
                            font.pixelSize: Appearance.fonts.size.large * 1.5
                            themedIcon: IconMap.settingsEthernet
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Appearance.spacing.small * 0.5

                            StyledText {
                                id: wiredNameText

                                Layout.fillWidth: true
                                color: wiredNetworkDelegate.primaryTextColor
                                elide: Text.ElideRight
                                font.pixelSize: Appearance.fonts.size.normal
                                text: wiredNetworkDelegate.modelData.name

                                Tooltip {
                                    anchorItem: wiredNameText
                                    enabled: wiredNameText.truncated
                                    text: wiredNameText.text
                                }
                            }

                            StyledText {
                                color: wiredNetworkDelegate.secondaryTextColor
                                font.pixelSize: Appearance.fonts.size.small
                                text: ConnectionState.toString(wiredNetworkDelegate.modelData.state)
                            }
                        }

                        FloatingButton {
                            backgroundRadius: Appearance.rounding.normal
                            color: "transparent"
                            icon.color: wiredNetworkDelegate.secondaryTextColor
                            icon.name: wiredNetworkDelegate.modelData.connected ? "link_off" : "link"
                            icon.size: Appearance.fonts.size.large * 1.5
                            implicitHeight: 28
                            implicitWidth: 28
                            tooltipText: wiredNetworkDelegate.modelData.connected ? qsTr("Disconnect") : qsTr("Connect")
                            onClicked: {
                                if (wiredNetworkDelegate.modelData.connected)
                                    wiredNetworkDelegate.modelData.disconnect();
                                else
                                    wiredNetworkDelegate.modelData.connect();
                            }
                        }

                        FloatingButton {
                            backgroundRadius: Appearance.rounding.normal
                            color: "transparent"
                            icon.color: wiredNetworkDelegate.secondaryTextColor
                            icon.name: "edit"
                            icon.size: Appearance.fonts.size.large * 1.5
                            implicitHeight: 28
                            implicitWidth: 28
                            tooltipText: qsTr("Edit connection")
                            visible: NetworkSettingsUtils.canEdit(wiredNetworkDelegate.modelData)
                            onClicked: root.editRequested(wiredNetworkDelegate.modelData)
                        }

                        FloatingButton {
                            backgroundRadius: Appearance.rounding.normal
                            color: "transparent"
                            icon.color: wiredNetworkDelegate.secondaryTextColor
                            icon.name: "delete"
                            icon.size: Appearance.fonts.size.large * 1.5
                            implicitHeight: 28
                            implicitWidth: 28
                            tooltipText: qsTr("Forget connection")
                            visible: wiredNetworkDelegate.modelData.known
                            onClicked: wiredNetworkDelegate.modelData.forget()
                        }
                    }
                }
            }
        }
    }
}
