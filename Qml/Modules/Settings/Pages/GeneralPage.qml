pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Button
import qs.Core.Configs
import qs.Components.Input
import qs.Core.States

import "../Components"

SettingsPageBase {
    id: pageRoot

    readonly property var allApps: {
        const apps   = [...DesktopEntries.applications.values];
        const mapped = apps.map(e => ({
                    categories: e.categories,
                    display: pageRoot.cleanExec(e.execString)
                }));
        return [...new Map(mapped.map(item => [item.display, item])).values()];
    }

    function              appsForCategories(cats: var): var {
        return allApps.filter(app => cats.every(c => app.categories.includes(c)));
    }

    function              cleanExec(exec) {
        return exec.replace(/%[uUfFdDnNickvm]/g, "").replace(/--\S+/g, "").replace(/--/g, "").trim();
    }

    SettingsCard {
        title: qsTr("Window & Focus")

        SettingRow {
            description: FocusedMonitorState.hasPrimaryMonitor ? qsTr("Overridden while %1 is set as the primary monitor in Hyprland Monitors.").arg(FocusedMonitorState.primaryMonitorName) : qsTr("Move drawers to the display under the pointer.")
            searchKey: "Follow Focus Monitor"
            searchKeywords: ["Follow Focus Monitor"]
            label: qsTr("Follow the pointer")

            SettingsSwitch {
                checked: Configs.generals.followFocusMonitor
                onCheckedChanged: Configs.generals.followFocusMonitor = checked
            }
        }

        SettingRow {
            description: qsTr("Availability depends on your country.")
            searchKey: "Show Holidays in Calendar"
            searchKeywords: ["Show Holidays in Calendar"]
            label: qsTr("Show calendar holidays")

            SettingsSwitch {
                checked: Configs.generals.showHolidays
                onCheckedChanged: Configs.generals.showHolidays = checked
            }
        }

        SettingRow {
            label: qsTr("OSD Timer")
            description: qsTr("How long on-screen indicators stay visible, in milliseconds.")

            MaterialTextField {
                compact: true
                Layout.preferredWidth: 100
                text: Configs.generals.osdTimer
                Keys.onEscapePressed: focus = false
                onAccepted: Configs.generals.osdTimer = parseInt(text)
                onTextEdited: Configs.generals.osdTimer = parseInt(text)
            }
        }
    }

    SettingsCard {
        title: qsTr("Window effects")

        SettingRow {
            searchKey: "Enable Outer Border"
            searchKeywords: ["Enable Outer Border"]
            label: qsTr("Window border")

            SettingsSwitch {
                checked: Configs.generals.enableOuterBorder
                onCheckedChanged: Configs.generals.enableOuterBorder = checked
            }
        }

        SettingRow {
            description: qsTr("Make the shell translucent.")
            label: qsTr("Enable Transparent Mode")

            SettingsSwitch {
                checked: Configs.generals.transparent
                onCheckedChanged: Configs.generals.transparent = checked
            }
        }

        SettingRow {
            searchKey: "Transparency Alpha"
            searchKeywords: ["Transparency Alpha"]
            label: qsTr("Opacity")

            SettingsValueSlider {
                displayScale: 100
                suffix: "%"
                enabled: Configs.generals.transparent
                from: 0.1
                stepSize: 0.1
                to: 1.0
                value: Configs.generals.alpha
                onMoved: Configs.generals.alpha = value
            }
        }

        SettingRow {
            searchKey: "How much radius blur for album cover"
            searchKeywords: ["How much radius blur for album cover"]
            label: qsTr("Album cover blur")

            SettingsValueSlider {
                suffix: " px"
                from: 1
                to: 64
                value: Configs.generals.coverBlurRadius
                onMoved: Configs.generals.coverBlurRadius = value
            }
        }

        SettingRow {
            description: qsTr("How system tray icons are tinted to stay readable in dark and light mode. Prefers symbolic icons when available.")
            label: qsTr("Tray icon style")
            searchKey: "Tray Icon Style"
            searchKeywords: ["Tray Icon Style", "System Tray", "Duotone", "Harmonized", "Original"]

            ConnectedButtonGroup {
                readonly property int selectedIndex: model.findIndex(entry => entry.id === Configs.generals.trayIconStyle)

                compact: true
                currentIndex: selectedIndex
                model: [
                    {
                        id: "duotone",
                        label: qsTr("Duotone")
                    },
                    {
                        id: "harmonized",
                        label: qsTr("Harmonized")
                    },
                    {
                        id: "original",
                        label: qsTr("Original")
                    }
                ]
                onClicked: index => Configs.generals.trayIconStyle = model[index]?.id ?? Configs.generals.trayIconStyle
            }
        }
    }

    SettingsCard {
        collapsible: true
        summary: Configs.generals.screenBorderShadow.enabled ? qsTr("On · %1 px").arg(Configs.generals.screenBorderShadow.blur) : qsTr("Off")
        title: qsTr("Screen Border Shadow")

        SettingRow {
            searchKey: "Enable Shadow"
            searchKeywords: ["Enable Shadow"]
            label: qsTr("Show shadows")

            SettingsSwitch {
                checked: Configs.generals.screenBorderShadow.enabled
                onCheckedChanged: Configs.generals.screenBorderShadow.enabled = checked
            }
        }

        SettingRow {
            label: qsTr("Shadow Blur")

            SettingsValueSlider {
                suffix: " px"
                enabled: Configs.generals.screenBorderShadow.enabled
                from: 0
                stepSize: 1
                to: 32
                value: Configs.generals.screenBorderShadow.blur
                onMoved: Configs.generals.screenBorderShadow.blur = Math.round(value)
            }
        }

        SettingRow {
            label: qsTr("Shadow Opacity")

            SettingsValueSlider {
                displayScale: 100
                suffix: "%"
                enabled: Configs.generals.screenBorderShadow.enabled
                from: 0.0
                stepSize: 0.05
                to: 1.0
                value: Configs.generals.screenBorderShadow.opacity
                onMoved: Configs.generals.screenBorderShadow.opacity = Math.round(value * 100) / 100
            }
        }

        SettingRow {
            description: qsTr("Higher values give shadows a sharper edge.")
            label: qsTr("Shadow Solidity")

            SettingsValueSlider {
                displayScale: 100
                suffix: "%"
                enabled: Configs.generals.screenBorderShadow.enabled
                from: 0.0
                stepSize: 0.05
                to: 1.0
                value: Configs.generals.screenBorderShadow.solidity
                onMoved: Configs.generals.screenBorderShadow.solidity = Math.round(value * 100) / 100
            }
        }
    }

    SettingsCard {
        collapsible: true
        summary: Configs.generals.apps.terminal + " · " + Configs.generals.apps.fileExplorer
        title: qsTr("Default Applications")

        AppSettingRow {
            categories: ["TerminalEmulator"]
            configValue: Configs.generals.apps.terminal
            label: qsTr("Terminal")
            onConfigChanged: value => Configs.generals.apps.terminal = value
        }

        AppSettingRow {
            categories: ["FileManager"]
            configValue: Configs.generals.apps.fileExplorer
            label: qsTr("File Explorer")
            onConfigChanged: value => Configs.generals.apps.fileExplorer = value
        }

        AppSettingRow {
            categories: ["Viewer"]
            configValue: Configs.generals.apps.imageViewer
            label: qsTr("Image Viewer")
            onConfigChanged: value => Configs.generals.apps.imageViewer = value
        }

        AppSettingRow {
            categories: ["Video"]
            configValue: Configs.generals.apps.videoViewer
            label: qsTr("Video Viewer")
            onConfigChanged: value => Configs.generals.apps.videoViewer = value
        }
    }

    SettingsCard {
        collapsible: true
        summary: qsTr("Warn at %1%").arg(Configs.generals.battery.criticalLevel)
        title: qsTr("Battery")

        SettingRow {
            description: qsTr("Notify me when the battery reaches this level.")
            searchKey: "Critical Battery Level (%)"
            searchKeywords: ["Critical Battery Level (%)"]
            label: qsTr("Low battery warning")

            SettingsValueSlider {
                suffix: "%"
                from: 1
                snapEnabled: true
                stepSize: 1
                to: 30
                value: Configs.generals.battery.criticalLevel
                onMoved: Configs.generals.battery.criticalLevel = value
            }
        }
    }

    component AppSettingRow: SettingRow {
        id: appSettingRow

        readonly property var appChoices: pageRoot.appsForCategories(appSettingRow.categories)
        readonly property int selectedIndex: appChoices.findIndex(item => item.display === appSettingRow.configValue)

        property var          categories: []
        property string       configValue

        signal                configChanged(string value)

        SplitButton {
            id: appCombo

            compact: true
            currentIndex: appSettingRow.selectedIndex
            icon.name: appSettingRow.categories.reduce((acc, item) => {
                switch (item) {
                case "TerminalEmulator":
                    return "terminal";
                case "FileManager":
                    return "folder_open";
                case "Viewer":
                    return "imagesmode";
                case "Video":
                    return "video_file";
                default:
                    return acc;
                }
            }, "apps")
            model: appSettingRow.appChoices
            text: appSettingRow.appChoices[appSettingRow.selectedIndex]?.display ?? appSettingRow.configValue
            textRole: "display"
            onMenuItemActivated: index => appSettingRow.configChanged(appSettingRow.appChoices[index].display)
        }
    }
}
