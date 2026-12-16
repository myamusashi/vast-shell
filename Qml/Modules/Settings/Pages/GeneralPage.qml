pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Button
import qs.Core.Configs
import qs.Core.Utils
import qs.Services
import qs.Components.Base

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

    pageTitle: qsTr("General Settings")

    SettingsCard {
        title: qsTr("Window & Focus")

        SettingRow {
            description: FocusedMonitor.hasPrimaryMonitor ? qsTr("Overridden while %1 is set as the primary monitor in Hyprland Monitors.").arg(FocusedMonitor.primaryMonitorName) : qsTr("Automatically switch the active drawers to the monitor where cursor in.")
            label: qsTr("Follow Focus Monitor:")

            StyledSwitch {
                checked: Configs.generals.followFocusMonitor
                onCheckedChanged: Configs.generals.followFocusMonitor = checked
            }
        }

        SettingRow {
            description: qsTr("Display public holidays inside the calendar widget (NOTE: not every country).")
            label: qsTr("Show Holidays in Calendar:")

            StyledSwitch {
                checked: Configs.generals.showHolidays
                onCheckedChanged: Configs.generals.showHolidays = checked
            }
        }

        SettingRow {
            label: qsTr("OSD Timer:")
            description: qsTr("How long does the OSD stay on screen")

            MaterialTextField {
                text: Configs.generals.osdTimer
                Component.onCompleted: forceActiveFocus()
                Keys.onEscapePressed: focus = false
                onAccepted: Configs.generals.osdTimer = parseInt(text)
                onTextEdited: Configs.generals.osdTimer = parseInt(text)
            }
        }

        SettingRow {
            description: qsTr("Draw an outer border around shell.")
            label: qsTr("Enable Outer Border:")

            StyledSwitch {
                checked: Configs.generals.enableOuterBorder
                onCheckedChanged: Configs.generals.enableOuterBorder = checked
            }
        }

        GridLayout {
            columns: 2

            SettingRow {
                description: qsTr("Enable translucent shell.")
                label: qsTr("Enable Transparent Mode:")

                StyledSwitch {
                    checked: Configs.generals.transparent
                    onCheckedChanged: Configs.generals.transparent = checked
                }
            }

            SettingRow {
                description: qsTr("Lower is more transparent.")
                label: qsTr("Transparency Alpha:")

                StyledSlide {
                    Layout.preferredWidth: 200
                    emptyRectColor: {
                        if (!enabled)
                            Colours.m3Colors.m3OnSurface;
                        else
                            Colours.m3Colors.m3SurfaceContainerHighest;
                    }
                    emptyRectOpacity: {
                        if (!enabled)
                            return 0.12;
                        else
                            return 1.0;
                    }
                    enabled: Configs.generals.transparent
                    filledRectColor: {
                        if (!enabled)
                            Colours.m3Colors.m3OnSurface;
                        else
                            Colours.m3Colors.m3Primary;
                    }
                    filledRectOpacity: {
                        if (!enabled)
                            return 0.38;
                        else
                            return 1.0;
                    }
                    from: 0.1
                    handleColor: {
                        if (!enabled)
                            Colours.m3Colors.m3InverseOnSurface;
                        else
                            Colours.m3Colors.m3Primary;
                    }
                    handleOpacity: {
                        if (!enabled)
                            return 0.38;
                        else
                            return 1.0;
                    }
                    popupDecimals: 1
                    stepSize: 0.1
                    to: 1.0
                    value: Configs.generals.alpha
                    onMoved: Configs.generals.alpha = value
                }
            }

            SettingRow {
                label: qsTr("How much radius blur for album cover:")

                StyledSlide {
                    Layout.preferredWidth: 200
                    from: 1
                    to: 64
                    value: Configs.generals.coverBlurRadius
                    onMoved: Configs.generals.coverBlurRadius = value
                }
            }

            SettingRow {
                description: qsTr("Thickness of the glowing edge indicator when charging detected.")
                label: qsTr("Charging indicator spreads on the screen edge:")

                StyledSlide {
                    Layout.preferredWidth: 200
                    from: 1
                    to: 64
                    value: Configs.generals.chargingGlowSpread
                    onMoved: Configs.generals.chargingGlowSpread = value
                }
            }
        }
    }

    SettingsCard {
        title: qsTr("Screen Border Shadow")

        SettingRow {
            description: qsTr("Draw soft inner shadows along the screen border and attached drawers.")
            label: qsTr("Enable Shadow:")

            StyledSwitch {
                checked: Configs.generals.screenBorderShadow.enabled
                onCheckedChanged: Configs.generals.screenBorderShadow.enabled = checked
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2

            SettingRow {
                description: qsTr("Blur radius of the screen border and drawer shadow in pixels.")
                label: qsTr("Shadow Blur:")

                StyledSlide {
                    Layout.preferredWidth: 200
                    emptyRectColor: enabled ? Colours.m3Colors.m3SurfaceContainerHighest : Colours.m3Colors.m3OnSurface
                    emptyRectOpacity: enabled ? 1.0 : 0.12
                    enabled: Configs.generals.screenBorderShadow.enabled
                    filledRectColor: enabled ? Colours.m3Colors.m3Primary : Colours.m3Colors.m3OnSurface
                    filledRectOpacity: enabled ? 1.0 : 0.38
                    from: 0
                    handleColor: enabled ? Colours.m3Colors.m3Primary : Colours.m3Colors.m3InverseOnSurface
                    handleOpacity: enabled ? 1.0 : 0.38
                    stepSize: 1
                    to: 32
                    value: Configs.generals.screenBorderShadow.blur
                    onMoved: Configs.generals.screenBorderShadow.blur = Math.round(value)
                }
            }

            SettingRow {
                description: qsTr("Opacity of the screen border and drawer shadow.")
                label: qsTr("Shadow Opacity:")

                StyledSlide {
                    Layout.preferredWidth: 200
                    emptyRectColor: enabled ? Colours.m3Colors.m3SurfaceContainerHighest : Colours.m3Colors.m3OnSurface
                    emptyRectOpacity: enabled ? 1.0 : 0.12
                    enabled: Configs.generals.screenBorderShadow.enabled
                    filledRectColor: enabled ? Colours.m3Colors.m3Primary : Colours.m3Colors.m3OnSurface
                    filledRectOpacity: enabled ? 1.0 : 0.38
                    from: 0.0
                    handleColor: enabled ? Colours.m3Colors.m3Primary : Colours.m3Colors.m3InverseOnSurface
                    handleOpacity: enabled ? 1.0 : 0.38
                    popupDecimals: 2
                    stepSize: 0.05
                    to: 1.0
                    value: Configs.generals.screenBorderShadow.opacity
                    onMoved: Configs.generals.screenBorderShadow.opacity = Math.round(value * 100) / 100
                }
            }

            SettingRow {
                description: qsTr("Controls how solid the shadow falloff stays before fading out (0 = soft, 1 = solid).")
                label: qsTr("Shadow Solidity:")

                StyledSlide {
                    Layout.preferredWidth: 200
                    emptyRectColor: enabled ? Colours.m3Colors.m3SurfaceContainerHighest : Colours.m3Colors.m3OnSurface
                    emptyRectOpacity: enabled ? 1.0 : 0.12
                    enabled: Configs.generals.screenBorderShadow.enabled
                    filledRectColor: enabled ? Colours.m3Colors.m3Primary : Colours.m3Colors.m3OnSurface
                    filledRectOpacity: enabled ? 1.0 : 0.38
                    from: 0.0
                    handleColor: enabled ? Colours.m3Colors.m3Primary : Colours.m3Colors.m3InverseOnSurface
                    handleOpacity: enabled ? 1.0 : 0.38
                    popupDecimals: 2
                    stepSize: 0.05
                    to: 1.0
                    value: Configs.generals.screenBorderShadow.solidity
                    onMoved: Configs.generals.screenBorderShadow.solidity = Math.round(value * 100) / 100
                }
            }
        }
    }

    SettingsCard {
        title: qsTr("Default Applications")

        GridLayout {
            columns: 2

            AppSettingRow {
                categories: ["TerminalEmulator"]
                configValue: Configs.generals.apps.terminal
                description: qsTr("Default terminal emulator for opening shell commands.")
                label: qsTr("Terminal:")
                onConfigChanged: value => Configs.generals.apps.terminal = value
            }

            AppSettingRow {
                categories: ["FileManager"]
                configValue: Configs.generals.apps.fileExplorer
                description: qsTr("Default file manager for opening folders.")
                label: qsTr("File Explorer:")
                onConfigChanged: value => Configs.generals.apps.fileExplorer = value
            }

            AppSettingRow {
                categories: ["Viewer"]
                configValue: Configs.generals.apps.imageViewer
                description: qsTr("Default app for viewing images.")
                label: qsTr("Image Viewer:")
                onConfigChanged: value => Configs.generals.apps.imageViewer = value
            }

            AppSettingRow {
                categories: ["Video"]
                configValue: Configs.generals.apps.videoViewer
                description: qsTr("Default app for playing videos.")
                label: qsTr("Video Viewer:")
                onConfigChanged: value => Configs.generals.apps.videoViewer = value
            }
        }
    }

    SettingsCard {
        title: qsTr("Battery")

        SettingRow {
            description: qsTr("Send a critical notification when battery drops to or below this percentage.")
            label: qsTr("Critical Battery Level (%):")

            StyledSlide {
                Layout.preferredWidth: 200
                from: 1
                showValuePopup: true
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
