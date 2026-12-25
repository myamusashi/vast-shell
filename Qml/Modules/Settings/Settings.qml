pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Button
import qs.Core.Configs
import qs.Core.States
import qs.Components.Navigation
import qs.Services.Theme

import "./Components"
import "./Pages"
import "./Pages/Hyprland"

LazyLoader {
    id: settingsLoader

    readonly property int contentWidth: 760

    property int          currentPage: 0
    property real         railScrollPosition: 0

    activeAsync: GlobalStates.isSettingsOpen
    onActiveChanged: {
        if (!active)
            GlobalStates.requestGc();
    }
    component: FloatingWindow {
        id: settingsWindow

        readonly property var navigationSections: [
            {
                label: qsTr("General"),
                sourceLabel: "General",
                items: [
                    {
                        icon: "settings",
                        label: qsTr("General"),
                        sourceLabel: "General",
                        qmlFile: "Pages/GeneralPage.qml"
                    },
                    {
                        icon: "language",
                        label: qsTr("Language"),
                        sourceLabel: "Language",
                        qmlFile: "Pages/LanguagePage.qml"
                    }
                ]
            },
            {
                label: qsTr("Appearance"),
                sourceLabel: "Appearance",
                items: [
                    {
                        icon: "palette",
                        label: qsTr("Appearance"),
                        sourceLabel: "Appearance",
                        qmlFile: "Pages/AppearancePage.qml"
                    },
                    {
                        icon: "wall_art",
                        label: qsTr("Wallpaper"),
                        sourceLabel: "Wallpaper",
                        qmlFile: "Pages/WallpaperPage.qml"
                    }
                ]
            },
            {
                label: qsTr("Modules"),
                sourceLabel: "Modules",
                items: [
                    {
                        icon: "table_rows",
                        label: qsTr("Top Bar"),
                        sourceLabel: "Top Bar",
                        qmlFile: "Pages/BarPage.qml"
                    },
                    {
                        icon: "genres",
                        label: qsTr("Media Player"),
                        sourceLabel: "Media Player",
                        qmlFile: "Pages/MediaPlayerPage.qml"
                    },
                    {
                        icon: "cloud",
                        label: qsTr("Weather"),
                        sourceLabel: "Weather",
                        qmlFile: "Pages/WeatherPage.qml"
                    },
                    {
                        icon: "notifications",
                        label: qsTr("Notification"),
                        sourceLabel: "Notification",
                        qmlFile: "Pages/NotificationPage.qml"
                    },
                    {
                        icon: "assignment",
                        label: qsTr("Clipboard"),
                        sourceLabel: "Clipboard",
                        qmlFile: "Pages/ClipboardPage.qml"
                    },
                    {
                        icon: "screen_record",
                        label: qsTr("Capture Video"),
                        sourceLabel: "Capture Video",
                        qmlFile: "Pages/CaptureScreenVideoPage.qml"
                    },
                    {
                        icon: "volume_up",
                        label: qsTr("Audio"),
                        sourceLabel: "Audio",
                        qmlFile: "Pages/VolumePage.qml"
                    },
                    {
                        icon: "privacy",
                        label: qsTr("Privacy Nodes"),
                        sourceLabel: "Privacy Nodes",
                        qmlFile: "Pages/PrivacyNodesPage.qml"
                    },
                    {
                        icon: "dock_to_bottom",
                        label: qsTr("Dock"),
                        sourceLabel: "Dock",
                        qmlFile: "Pages/DockPage.qml"
                    },
                    {
                        icon: "description",
                        label: qsTr("Templates"),
                        sourceLabel: "Templates",
                        qmlFile: "Pages/TemplatesPage.qml"
                    },
                    {
                        icon: "grid_view",
                        label: qsTr("Overview"),
                        sourceLabel: "Overview",
                        qmlFile: "Pages/OverviewPage.qml"
                    }
                ]
            },
            {
                label: qsTr("Connectivity"),
                sourceLabel: "Connectivity",
                items: [
                    {
                        icon: "wifi",
                        label: qsTr("Network & Internet"),
                        sourceLabel: "Network & Internet",
                        qmlFile: "Pages/InternetPage.qml"
                    },
                    {
                        icon: "bluetooth",
                        label: qsTr("Bluetooth"),
                        sourceLabel: "Bluetooth",
                        qmlFile: "Pages/BluetoothPage.qml"
                    },
                    {
                        icon: "smartphone",
                        label: qsTr("KDE Connect"),
                        sourceLabel: "KDE Connect",
                        qmlFile: "Pages/KDEConnectPage.qml"
                    }
                ]
            },
            {
                label: qsTr("Session"),
                sourceLabel: "Session",
                items: [
                    {
                        icon: "lock_person",
                        label: qsTr("Greeter"),
                        sourceLabel: "Greeter",
                        qmlFile: "Pages/GreeterPage.qml"
                    },
                    {
                        icon: "hourglass",
                        label: qsTr("Idle"),
                        sourceLabel: "Idle",
                        qmlFile: "Pages/IdlePage.qml"
                    },
                    {
                        icon: "lock",
                        label: qsTr("Lockscreen"),
                        sourceLabel: "Lockscreen",
                        qmlFile: "Pages/LockscreenPage.qml"
                    }
                ]
            },
            {
                label: qsTr("System"),
                sourceLabel: "System",
                items: [
                    {
                        icon: "info",
                        label: qsTr("About"),
                        sourceLabel: "About",
                        qmlFile: "Pages/AboutPage.qml"
                    }
                ]
            },
            {
                label: qsTr("Hyprland Configurations"),
                sourceLabel: "Hyprland Configurations",
                items: [
                    {
                        icon: "monitor",
                        label: qsTr("Monitors"),
                        sourceLabel: "Monitors",
                        qmlFile: "Pages/Hyprland/MonitorsPage.qml"
                    },
                    {
                        icon: "tune",
                        label: qsTr("General"),
                        sourceLabel: "General",
                        hyprlandCategory: "general"
                    },
                    {
                        icon: "format_color_fill",
                        label: qsTr("Decoration"),
                        sourceLabel: "Decoration",
                        hyprlandCategory: "decoration"
                    },
                    {
                        icon: "sliders",
                        label: qsTr("Input"),
                        sourceLabel: "Input",
                        hyprlandCategory: "input"
                    },
                    {
                        icon: "view_column",
                        label: qsTr("Group"),
                        sourceLabel: "Group",
                        hyprlandCategory: "group"
                    },
                    {
                        icon: "category",
                        label: qsTr("Misc"),
                        sourceLabel: "Misc",
                        hyprlandCategory: "misc"
                    },
                    {
                        icon: "settings",
                        label: qsTr("Binds"),
                        sourceLabel: "Binds",
                        hyprlandCategory: "binds"
                    },
                    {
                        icon: "shutter_speed",
                        label: qsTr("Render"),
                        sourceLabel: "Render",
                        hyprlandCategory: "render"
                    },
                    {
                        icon: "select",
                        label: qsTr("Cursor"),
                        sourceLabel: "Cursor",
                        hyprlandCategory: "cursor"
                    },
                    {
                        icon: "code",
                        label: qsTr("Debug"),
                        sourceLabel: "Debug",
                        hyprlandCategory: "debug"
                    },
                    {
                        icon: "data_object",
                        label: qsTr("Advanced"),
                        sourceLabel: "Advanced",
                        hyprlandCategory: "advanced"
                    },
                    {
                        icon: "rule",
                        label: qsTr("Window Rules"),
                        sourceLabel: "Window Rules",
                        qmlFile: "Pages/Hyprland/WindowRulesPage.qml"
                    },
                    {
                        icon: "layers",
                        label: qsTr("Layer Rules"),
                        sourceLabel: "Layer Rules",
                        qmlFile: "Pages/Hyprland/LayerRulesPage.qml"
                    },
                    {
                        icon: "terminal",
                        label: qsTr("Environment"),
                        sourceLabel: "Environment",
                        qmlFile: "Pages/Hyprland/EnvironmentPage.qml"
                    }
                ]
            }
        ]
        readonly property var pageDescriptors: {
            const list = [];
            let idx    = 0;
            for (const section of navigationSections) {
                for (const item of section.items) {
                    list.push({
                        pageIndex: idx++,
                        pageLabel: item.label,
                        sourcePageLabel: item.sourceLabel,
                        groupLabel: section.label,
                        sourceGroupLabel: section.sourceLabel,
                        pageIcon: item.icon,
                        qmlFile: item.qmlFile ?? "",
                        hyprlandCategory: item.hyprlandCategory ?? ""
                    });
                }
            }
            return list;
        }

        function              applyPendingSettingsPage(): void {
            const target = GlobalStates.pendingSettingsPage;
            if (!target || target.length === 0)
                return;
            const match                      = settingsWindow.pageDescriptors.find(item => item.sourcePageLabel === target);
            GlobalStates.pendingSettingsPage = "";
            if (!match)
                return;
            settingsLoader.currentPage = match.pageIndex;
            // Wait a frame so NavigationRail binds currentIndex before ensuring visibility.
            Qt.callLater(() => navRail.ensureCurrentItemVisible());
        }

        color: GlobalStates.drawerColors
        minimumSize: Qt.size(860, 520)
        title: "settings window"
        Component.onCompleted: settingsWindow.applyPendingSettingsPage()
        onClosed: GlobalStates.isSettingsOpen = false

        Connections {

            function onPendingSettingsPageChanged() {
                settingsWindow.applyPendingSettingsPage();
            }

            target: GlobalStates
        }

        Shortcut {
            sequences: ["Ctrl+K", "Ctrl+F"]
            onActivated: settingsSearchField.focusSearch()
        }

        Rectangle {
            anchors.fill: parent
            clip: true
            color: "transparent"
            radius: Appearance.rounding.large

            Item {
                anchors.fill: parent
                anchors.margins: Appearance.margin.larger

                Rectangle {
                    id: sidebarArea

                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.top: parent.top
                    color: "transparent"
                    width: navRail.implicitWidth

                    NavigationRail {
                        id: navRail

                        actionButtonIcon: ""
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        backgroundColor: "transparent"
                        currentIndex: settingsLoader.currentPage
                        scrollPosition: settingsLoader.railScrollPosition
                        onScrollPositionChanged: settingsLoader.railScrollPosition = scrollPosition
                        model: settingsWindow.navigationSections
                        onActivated: function (index) {
                            settingsLoader.currentPage = index;
                        }
                    }
                }

                Rectangle {
                    id: sidebarDivider

                    anchors.bottom: parent.bottom
                    anchors.left: sidebarArea.right
                    anchors.leftMargin: Appearance.spacing.normal
                    anchors.top: parent.top
                    color: ColorsService.m3Colors.m3OutlineVariant
                    width: 1
                }

                Rectangle {
                    id: contentArea

                    anchors.bottom: parent.bottom
                    anchors.left: sidebarDivider.right
                    anchors.leftMargin: Appearance.spacing.normal
                    anchors.right: parent.right
                    anchors.top: parent.top
                    color: "transparent"

                    ColumnLayout {
                        id: pagesColumn
                        readonly property string currentHyprlandCategory: (hyprlandCategoryOffset >= 0 && hyprlandCategoryOffset < hyprlandCategories.length) ? hyprlandCategories[hyprlandCategoryOffset] : ""
                        readonly property var    hyprlandCategories: ["general", "decoration", "input", "group", "misc", "binds", "render", "cursor", "debug", "advanced"]
                        readonly property int    hyprlandCategoryOffset: settingsLoader.currentPage - 23

                        function                 revealTarget(cardTitle: string, optionLabel: string, cardKey: string, optionKey: string): void {
                            const kids = pagesColumn.children;

                            for (let i = 0; i < kids.length; i++) {
                                if (!(kids[i] instanceof Loader) || !kids[i].visible || !kids[i].item)
                                    continue;

                                if (typeof kids[i].item.revealTarget === "function") {
                                    kids[i].item.revealTarget(cardTitle, optionLabel, cardKey, optionKey);
                                    return;
                                }
                                if (typeof kids[i].item.revealCard === "function") {
                                    kids[i].item.revealCard(cardTitle);
                                    return;
                                }
                            }
                        }

                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        spacing: Appearance.spacing.normal
                        width: Math.min(parent.width, settingsLoader.contentWidth)

                        SettingsPageHeader {
                            id: settingsSearchField

                            Layout.alignment: Qt.AlignVCenter
                            Layout.fillWidth: true
                            pageDescriptors: settingsWindow.pageDescriptors
                            title: settingsLoader.currentPage < 22 ? (settingsWindow.pageDescriptors[settingsLoader.currentPage]?.pageLabel ?? "") : ""
                            viewportHeight: pagesColumn.height
                            z: 2
                            onActivated: (page, cardKey, cardTitle, optionKey, optionLabel) => {
                                settingsLoader.currentPage = page;
                                // Wait a frame for PageLoader / HyprlandOptionsPage to activate the target page before scrolling.
                                Qt.callLater(() => {
                                    navRail.ensureCurrentItemVisible();
                                    pagesColumn.revealTarget(cardTitle, optionLabel, cardKey, optionKey);
                                });
                            }
                        }

                        PageLoader {
                            pageIndex: 0
                            sourceComponent: GeneralPage {}
                        }

                        PageLoader {
                            pageIndex: 1
                            sourceComponent: LanguagePage {}
                        }

                        PageLoader {
                            pageIndex: 2
                            sourceComponent: AppearancePage {}
                        }

                        PageLoader {
                            pageIndex: 3
                            sourceComponent: WallpaperPage {}
                        }

                        PageLoader {
                            pageIndex: 4
                            sourceComponent: BarPage {}
                        }

                        PageLoader {
                            pageIndex: 5
                            sourceComponent: MediaPlayerPage {}
                        }

                        PageLoader {
                            pageIndex: 6
                            sourceComponent: WeatherPage {}
                        }

                        PageLoader {
                            pageIndex: 7
                            sourceComponent: NotificationPage {}
                        }

                        PageLoader {
                            pageIndex: 8
                            sourceComponent: ClipboardPage {}
                        }

                        PageLoader {
                            pageIndex: 9
                            sourceComponent: CaptureScreenVideoPage {}
                        }

                        PageLoader {
                            pageIndex: 10
                            sourceComponent: VolumePage {}
                        }

                        PageLoader {
                            pageIndex: 11
                            sourceComponent: PrivacyNodesPage {}
                        }

                        PageLoader {
                            pageIndex: 12
                            sourceComponent: DockPage {}
                        }

                        PageLoader {
                            pageIndex: 13
                            sourceComponent: TemplatesPage {}
                        }

                        PageLoader {
                            pageIndex: 14
                            sourceComponent: OverviewPage {}
                        }

                        PageLoader {
                            pageIndex: 15
                            sourceComponent: InternetPage {}
                        }

                        PageLoader {
                            pageIndex: 16
                            sourceComponent: BluetoothPage {}
                        }

                        PageLoader {
                            pageIndex: 17
                            sourceComponent: KDEConnectPage {}
                        }

                        PageLoader {
                            pageIndex: 18
                            sourceComponent: GreeterPage {}
                        }

                        PageLoader {
                            pageIndex: 19
                            sourceComponent: IdlePage {}
                        }

                        PageLoader {
                            pageIndex: 20
                            sourceComponent: LockscreenPage {}
                        }

                        PageLoader {
                            pageIndex: 21
                            sourceComponent: AboutPage {}
                        }

                        PageLoader {
                            pageIndex: 22
                            sourceComponent: MonitorsPage {}
                        }

                        Loader {
                            id: hyprlandOptionsLoader

                            readonly property bool isCurrentPage: settingsLoader.currentPage >= 23 && settingsLoader.currentPage <= 32

                            property string        activeCategory: "general"

                            Layout.fillHeight: true
                            Layout.fillWidth: true
                            active: isCurrentPage
                            visible: isCurrentPage
                            onIsCurrentPageChanged: {
                                if (isCurrentPage)
                                    activeCategory = pagesColumn.currentHyprlandCategory;
                            }

                            Connections {

                                function onCurrentPageChanged() {
                                    if (hyprlandOptionsLoader.isCurrentPage)
                                        hyprlandOptionsLoader.activeCategory = pagesColumn.currentHyprlandCategory;
                                }

                                target: settingsLoader
                            }

                            sourceComponent: HyprlandOptionsPage {
                                category: hyprlandOptionsLoader.activeCategory
                            }
                        }

                        PageLoader {
                            pageIndex: 33
                            sourceComponent: WindowRulesPage {}
                        }

                        PageLoader {
                            pageIndex: 34
                            sourceComponent: LayerRulesPage {}
                        }

                        PageLoader {
                            pageIndex: 35
                            sourceComponent: EnvironmentPage {}
                        }
                    }
                }
            }
        }
    }
    component PageLoader: Loader {
        id: pageLoader

        required property int  pageIndex

        readonly property bool isCurrentPage: settingsLoader.currentPage === pageIndex

        Layout.fillHeight: true
        Layout.fillWidth: true
        active: isCurrentPage
        visible: isCurrentPage
    }
}
