pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base
import qs.Components.Button
import qs.Components.Navigation
import qs.Core.Configs
import qs.Core.States
import qs.Services
import qs.Services.SystemMonitor
import qs.Services.Theme
import qs.Core.Utils

import "./Tabs"

LazyLoader {
    id: monitorLoader

    property int  computeGraphMode: 0
    property int  currentTab: 0
    property real railScrollPosition: 0

    activeAsync: GlobalStates.isSystemMonitorOpen
    onActiveChanged: {
        if (!active)
            GlobalStates.requestGc();
    }
    component: FloatingWindow {
        id: monitorWindow

        property int refreshCounter: 0

        color: GlobalStates.drawerColors
        minimumSize: Qt.size(1020, 560)
        title: qsTr("System Monitor")
        onClosed: GlobalStates.isSystemMonitorOpen = false

        Shortcut {
            sequences: ["Ctrl+R"]
            onActivated: {
                SystemUsageService.sampleNow();
                monitorWindow.refreshCounter++;
            }
        }

        Connections {

            function onCurrentTabChanged(): void {
                contentFlickable.contentY = 0;
            }

            target: monitorLoader
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: Appearance.margin.large
            spacing: Appearance.spacing.large

            NavigationRail {
                id: navigationRail

                Layout.fillHeight: true
                Layout.preferredWidth: implicitWidth
                actionButtonIcon: ""
                backgroundColor: "transparent"
                currentIndex: monitorLoader.currentTab
                model: SystemMonitorMetrics.navigationSections
                scrollPosition: monitorLoader.railScrollPosition
                onActivated: index => monitorLoader.currentTab = index
                onScrollPositionChanged: monitorLoader.railScrollPosition = scrollPosition
            }

            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                color: ColorsService.m3Colors.m3OutlineVariant
            }

            ColumnLayout {
                Layout.fillHeight: true
                Layout.fillWidth: true
                spacing: Appearance.spacing.large

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.spacing.small

                    Icon {
                        color: ColorsService.m3Colors.m3Primary
                        font.pixelSize: Appearance.fonts.size.larger + 4
                        themedIcon: IconMap.speed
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
                            text: SystemMonitorMetrics.headerSubtitle
                        }
                    }

                    FloatingButton {
                        icon.name: "refresh"
                        size: "compact"
                        tooltipText: qsTr("Refresh now")
                        onClicked: {
                            SystemUsageService.sampleNow();
                            monitorWindow.refreshCounter++;
                        }
                    }
                }

                Flickable {
                    id: contentFlickable

                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    clip: true
                    contentHeight: contentLayout.implicitHeight
                    interactive: contentHeight > height
                    visible: monitorLoader.currentTab !== SystemMonitorMetrics.appsTabIndex

                    ColumnLayout {
                        id: contentLayout

                        spacing: Appearance.spacing.large
                        width: parent.width

                        ComputeTab {
                            graphMode: monitorLoader.computeGraphMode
                            refreshTrigger: monitorWindow.refreshCounter
                            visible: monitorLoader.currentTab === 0
                            onGraphModeSelected: mode => monitorLoader.computeGraphMode = mode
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
                    }
                }

                TabLoader {
                    Layout.fillHeight: true
                    tabIndex: SystemMonitorMetrics.appsTabIndex
                    sourceComponent: AppsTab {
                        refreshTrigger: monitorWindow.refreshCounter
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
