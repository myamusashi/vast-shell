pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import Quickshell.Widgets

import qs.Components.Feedback
import qs.Components.Base
import qs.Components.Button
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Core.States
import qs.Services
import qs.Components.Input
import qs.Widgets.Shared
import qs.Services.Theme

import "../Components"
import "./Internet"

Item {
    id: root

    readonly property bool isEditing: editingNetwork !== null

    property Network       editingNetwork: null

    function               revealCard(cardTitle: string): bool {
        if (root.isEditing)
            root.editingNetwork = null;
        return cardRevealer.reveal(cardTitle);
    }

    function               revealTarget(cardTitle: string, optionLabel: string, cardKey: string, optionKey: string): bool {
        if (root.isEditing)
            root.editingNetwork = null;
        return cardRevealer.revealTarget(cardTitle, optionLabel, cardKey, optionKey);
    }

    Layout.fillHeight: true
    Layout.fillWidth: true

    WifiPskDialog {
        id: wifiPskDialog
    }

    CardRevealer {
        id: cardRevealer

        container: contentColumn
        target: pageFlickable
    }

    Loader {
        id: connectionEditorLoader

        active: root.isEditing
        visible: root.isEditing

        anchors {
            fill: parent
            margins: Appearance.margin.large
        }

        sourceComponent: ConnectionEditorView {
            network: root.editingNetwork
            onBackRequested: root.editingNetwork = null
        }
    }

    ColumnLayout {
        spacing: Appearance.spacing.normal
        visible: !root.isEditing

        anchors {
            fill: parent
            margins: Appearance.margin.large
        }

        StyledText {
            Layout.bottomMargin: Appearance.margin.normal
            color: ColorsService.m3Colors.m3OnSurface
            font.bold: true
            font.pixelSize: Appearance.fonts.size.extraLarge
            text: qsTr("Network & Internet")
        }

        Flickable {
            id: pageFlickable

            Layout.fillHeight: true
            Layout.fillWidth: true
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            contentHeight: contentColumn.implicitHeight

            ColumnLayout {
                id: contentColumn

                spacing: Appearance.spacing.normal
                width: parent.width

                SettingsCard {
                    title: qsTr("Hotspot")

                    Progress {
                        Layout.alignment: Qt.AlignTop
                        Layout.fillWidth: true
                        condition: HotspotService.status === HotspotService.Status.Starting || HotspotService.status === HotspotService.Status.Stopping
                    }

                    StyledText {
                        color: ColorsService.m3Colors.m3Error
                        text: HotspotService.errorMessage
                        visible: HotspotService.errorMessage !== ""
                    }

                    SettingRow {
                        description: qsTr("Toggle Wi-Fi hotspot and internet sharing.")
                        label: qsTr("Enable hotspot & sharing internet:")

                        StyledSwitch {
                            Layout.alignment: Qt.AlignRight
                            checked: HotspotService.isActive
                            enabled: HotspotService.status !== HotspotService.Status.Starting && HotspotService.status !== HotspotService.Status.Stopping
                            onToggled: HotspotService.toggle()
                        }
                    }

                    GridLayout {
                        columns: 2

                        SettingRow {
                            description: qsTr("SSID broadcast name for the hotspot.")
                            label: qsTr("User hotspot:")

                            MaterialTextField {
                                enabled: !HotspotService.isActive
                                opacity: enabled ? 1.0 : 0.5
                                placeholderText: qsTr("Default: MyHotspot")
                                text: HotspotService.ssid
                                onTextChanged: HotspotService.ssid = text
                            }
                        }

                        SettingRow {
                            description: qsTr("Password required.")
                            label: qsTr("Password hotspot:")

                            StyledTextInput {
                                enabled: !HotspotService.isActive
                                opacity: enabled ? 1.0 : 0.5
                                passwordMode: true
                                placeholderText: qsTr("Default: password123")
                                text: HotspotService.password
                                toggleButtonVisible: true
                                onTextChanged: HotspotService.password = text
                            }
                        }

                        SettingRow {
                            description: qsTr("Network interface used for hotspot sharing.")
                            label: qsTr("Hotspot interface:")

                            MaterialTextField {
                                enabled: false
                                opacity: 0.7
                                placeholderText: qsTr("Default: %1").arg(HotspotService.hotspotInterface || qsTr("none detected"))
                                text: HotspotService.hotspotInterface
                            }
                        }

                        SettingRow {
                            description: qsTr("Wi-Fi band for the hotspot.")
                            label: qsTr("Bandwidth:")

                            SplitButton {
                                readonly property int selectedIndex: HotspotService.band === "a" ? 1 : 0

                                currentIndex: selectedIndex
                                icon.name: "graphic_eq"
                                model: [
                                    {
                                        display: "bg (2.4 GHz)"
                                    },
                                    {
                                        display: "a (5 GHz)"
                                    }
                                ]
                                text: model[selectedIndex]?.display ?? "bg (2.4 GHz)"
                                textRole: "display"
                                onMenuItemActivated: index => HotspotService.band = index === 0 ? "bg" : "a"
                            }
                        }
                    }

                    ExtendedFloatingButton {
                        Layout.alignment: Qt.AlignRight
                        color: ColorsService.m3Colors.m3Primary
                        text: qsTr("Apply && Restart")
                        textColor: ColorsService.m3Colors.m3OnPrimary
                        onClicked: {
                            if (HotspotService.isActive) {
                                HotspotService.stop();
                                Qt.callLater(function () {
                                    Qt.callLater(HotspotService.start);
                                });
                            } else {
                                HotspotService.start();
                            }
                        }
                    }
                }

                WiredDeviceCard {
                    onEditRequested: targetNetwork => root.editingNetwork = targetNetwork
                }

                SettingsCard {
                    searchKeywords: ["IPv4", "IPv6", "DNS", "Static IP"]
                    title: qsTr("Wi-Fi")

                    SettingRow {
                        description: qsTr("Turn Wi-Fi scanning and connections.")
                        label: qsTr("Enable Wi-Fi:")

                        StyledSwitch {
                            Layout.preferredHeight: 32
                            Layout.preferredWidth: 52
                            checked: Networking.wifiEnabled
                            onToggled: Qt.callLater(() => {
                                Networking.wifiEnabled = checked;
                            })
                        }
                    }

                    Progress {
                        Layout.fillWidth: true
                        condition: GlobalStates.isWifiScannerOpen
                    }

                    Repeater {
                        model: ScriptModel {
                            objectProp: "name"
                            values: {
                                const dev = Networking.devices.values.find(d => d.type === DeviceType.Wifi);
                                return dev ? WifiUtils.sorted([...dev.networks.values]) : [];
                            }
                        }
                        delegate: WrapperRectangle {
                            id: networkDelegate

                            required property var   modelData

                            readonly property color actionIconColor: modelData.connected ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3OnSurfaceVariant

                            function                tryConnect() {
                                WifiUtils.tryConnect(networkDelegate.modelData, net => wifiPskDialog.show(net));
                            }

                            Layout.alignment: Qt.AlignVCenter
                            Layout.fillWidth: true
                            color: modelData.connected ? ColorsService.m3Colors.m3Primary : networkTap.pressed ? ColorsService.m3Colors.m3SurfaceContainerHigh : "transparent"
                            margin: Appearance.margin.small
                            radius: Appearance.rounding.large

                            TapHandler {
                                id: networkTap

                                onTapped: networkDelegate.tryConnect()
                            }

                            Connections {

                                function onConnectionFailed(reason) {
                                    WifiUtils.handleConnectionFailed(networkDelegate.modelData, reason, net => wifiPskDialog.show(net));
                                }

                                target: networkDelegate.modelData
                            }

                            RowLayout {
                                spacing: Appearance.spacing.small

                                Item {
                                    implicitHeight: 28
                                    implicitWidth: 28

                                    Icon {
                                        anchors.fill: parent
                                        color: networkDelegate.modelData.connected ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3OnSurface
                                        font.pixelSize: Appearance.fonts.size.large * 1.5
                                        themedIcon: IconMap.signalWifi0Bar
                                    }

                                    Icon {
                                        anchors.fill: parent
                                        color: networkDelegate.modelData.connected ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3OnSurface
                                        font.pixelSize: Appearance.fonts.size.large * 1.5
                                        icon: WifiUtils.iconFor(networkDelegate.modelData?.signalStrength ?? 0, networkDelegate.modelData ? !networkDelegate.modelData.known : false)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Appearance.spacing.small * 0.5

                                    StyledText {
                                        id: wifiSsidText

                                        Layout.fillWidth: true
                                        color: networkDelegate.modelData.connected ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3OnSurface
                                        elide: Text.ElideRight
                                        font.pixelSize: Appearance.fonts.size.normal
                                        text: networkDelegate.modelData?.name ?? ""

                                        Tooltip {
                                            anchorItem: wifiSsidText
                                            enabled: wifiSsidText.truncated
                                            text: wifiSsidText.text
                                        }
                                    }

                                    StyledText {
                                        color: networkDelegate.modelData.connected ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3OnSurfaceVariant
                                        font.pixelSize: Appearance.fonts.size.small
                                        text: ConnectionState.toString(networkDelegate.modelData.state)
                                    }
                                }

                                FloatingButton {
                                    backgroundRadius: Appearance.rounding.normal
                                    color: "transparent"
                                    icon.color: networkDelegate.actionIconColor
                                    icon.name: networkDelegate.modelData?.connected ? "link_off" : "wifi_add"
                                    icon.size: Appearance.fonts.size.large * 1.5
                                    implicitHeight: 28
                                    implicitWidth: 28
                                    tooltipText: networkDelegate.modelData?.connected ? qsTr("Disconnect") : qsTr("Connect")
                                    onClicked: {
                                        if (networkDelegate.modelData?.connected)
                                            networkDelegate.modelData.disconnect();
                                        else
                                            networkDelegate.tryConnect();
                                    }
                                }

                                FloatingButton {
                                    backgroundRadius: Appearance.rounding.normal
                                    color: "transparent"
                                    icon.color: networkDelegate.actionIconColor
                                    icon.name: "edit"
                                    icon.size: Appearance.fonts.size.large * 1.5
                                    implicitHeight: 28
                                    implicitWidth: 28
                                    tooltipText: qsTr("Edit connection")
                                    visible: NetworkSettingsUtils.canEdit(networkDelegate.modelData)
                                    onClicked: root.editingNetwork = networkDelegate.modelData
                                }

                                FloatingButton {
                                    backgroundRadius: Appearance.rounding.normal
                                    color: "transparent"
                                    icon.color: networkDelegate.actionIconColor
                                    icon.name: "delete"
                                    icon.size: Appearance.fonts.size.large * 1.5
                                    implicitHeight: 28
                                    implicitWidth: 28
                                    tooltipText: qsTr("Forget network")
                                    visible: networkDelegate.modelData?.known ?? false
                                    onClicked: networkDelegate.modelData?.forget()
                                }
                            }
                        }
                    }
                }

                Item {
                    Layout.fillHeight: true
                }
            }
        }
    }
}
