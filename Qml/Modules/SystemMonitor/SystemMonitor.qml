pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Core.States
import qs.Services
import qs.Services.Theme

import "./Tabs"

LazyLoader {
    id: monitorLoader

    property int currentTab: 0

    activeAsync: GlobalStates.isSystemMonitorOpen
    onActiveChanged: {
        if (!active)
            GlobalStates.requestGc();
    }
    component: FloatingWindow {
        id: monitorWindow

        readonly property string headerSubtitle: {
            const parts = [qsTr("CPU %1%").arg(SystemUsageService.cpuPerc), qsTr("RAM %1%").arg(memoryPercent)];
            if (SystemUsageService.uptimeFormatted !== "")
                parts.push(qsTr("Up %1").arg(SystemUsageService.uptimeFormatted));
            return parts.join(" · ");
        }
        readonly property int    memoryPercent: SystemUsageService.memTotal > 0 ? Math.round((SystemUsageService.memUsed / SystemUsageService.memTotal) * 100) : 0
        readonly property var    navigationTabs: [
            {
                icon: "memory",
                label: qsTr("Compute")
            },
            {
                icon: "storage",
                label: qsTr("Storage")
            },
            {
                icon: "lan",
                label: qsTr("Network")
            },
            {
                icon: "battery_full",
                label: qsTr("Battery")
            },
            {
                icon: "monitor",
                label: qsTr("Graphics")
            },
            {
                icon: "apps",
                label: qsTr("Apps")
            }
        ]

        color: GlobalStates.drawerColors
        minimumSize: Qt.size(860, 520)
        title: qsTr("System Monitor")
        onClosed: GlobalStates.isSystemMonitorOpen = false

        Shortcut {
            sequences: ["Ctrl+R"]
            onActivated: SystemUsageService.sampleNow()
        }

        Connections {

            function onCurrentTabChanged(): void {
                contentFlickable.contentY = 0;
            }

            target: monitorLoader
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Appearance.margin.large
            spacing: Appearance.spacing.large

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.small

                Icon {
                    color: ColorsService.m3Colors.m3Primary
                    font.pixelSize: Appearance.fonts.size.larger + 4
                    icon: "speed"
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    StyledText {
                        color: ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.large
                        font.weight: Font.Bold
                        text: qsTr("System Monitor")
                    }

                    StyledText {
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.fonts.size.small
                        text: monitorWindow.headerSubtitle
                    }
                }

                FloatingButton {
                    icon.name: "refresh"
                    size: "compact"
                    tooltipText: qsTr("Refresh now")
                    onClicked: SystemUsageService.sampleNow()
                }
            }

            ConnectedButtonGroup {
                id: tabBar

                Layout.fillWidth: true
                currentIndex: monitorLoader.currentTab
                fillWidth: true
                model: monitorWindow.navigationTabs
                onClicked: index => monitorLoader.currentTab = index
            }

            Flickable {
                id: contentFlickable

                Layout.fillHeight: true
                Layout.fillWidth: true
                clip: true
                contentHeight: contentLayout.implicitHeight
                interactive: contentHeight > height

                ColumnLayout {
                    id: contentLayout

                    spacing: Appearance.spacing.large
                    width: parent.width

                    ComputeTab {
                        visible: monitorLoader.currentTab === 0
                    }

                    TabLoader {
                        tabIndex: 1
                        sourceComponent: StorageTab {}
                    }

                    TabLoader {
                        tabIndex: 2
                        sourceComponent: NetworkTab {}
                    }

                    TabLoader {
                        tabIndex: 3
                        sourceComponent: BatteryTab {}
                    }

                    TabLoader {
                        tabIndex: 4
                        sourceComponent: GraphicsTab {}
                    }

                    TabLoader {
                        tabIndex: 5
                        sourceComponent: AppsTab {}
                    }
                }
            }
        }
    }
    component TabLoader: Loader {
        id: tabLoader

        required property int  tabIndex

        readonly property bool isCurrentTab: monitorLoader.currentTab === tabIndex

        Layout.fillWidth: true
        active: isCurrentTab
        visible: isCurrentTab
    }
}
